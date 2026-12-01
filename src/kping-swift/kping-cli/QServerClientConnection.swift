//
//  ClientConnection.swift
//  qserver
//
//  Created by Alejandro Garcia on 17/5/23.
//
//  Copyright © 2023-2025 Alejandro Garcia <iacobus75@gmail.com>  <alejandro@kayros.uno>
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.

import Foundation
import Network

/// Conexion al server. Lee los datos enviado por qping en modo cliente. (QClient)
@available(macOS 10.14, *)
actor QServerClientConnection {

    /// QServer padre asociado esta conexión
    nonisolated private let qserver: QServer
    /// id interno de conexión
    nonisolated let id: UUID
    /// endpoint remoto del cliente, para mostrar en la GUI
    nonisolated let endpoint: String
    /// NWConnection encapsulada
    nonisolated private let nwConnection: NWConnection
    /// Cola serial donde corre la conexión
    nonisolated private let networkQueue: DispatchQueue
    /// Protocolo del listener (QUIC/TCP/UDP)
    nonisolated private let qProtocol: QProtocol
    /// Framer de mensajes JSON del stream/datagramas
    private let framer = JSONMessageFramer()
    /// JSONDecoder
    private let decoder = JSONDecoder()
    /// JSONEncoder
    private let encoder = JSONEncoder()

    ///Init desde NWListener
    init(
        qserver: QServer,
        id: UUID,
        nwConnection: NWConnection,
        queue: DispatchQueue,
        protocol qProtocol: QProtocol
    ) {
           self.nwConnection = nwConnection
           self.id = id
           self.endpoint = String(describing: nwConnection.endpoint)
           self.networkQueue = queue
           self.qProtocol = qProtocol

           self.qserver = qserver
       }

    ///Iniciar aceptacion de conexiones. Se invoca directamente desde la cola
    ///del listener para que la conexión arranque de inmediato.
    nonisolated func start(queue: DispatchQueue) {
        nwConnection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            Task { await self.handleState(state) }
        }

        //Arrancar la conexión y registrar la recepción
        nwConnection.start(queue: queue)
        registerReceive()
    }

    /// Procesa un cambio de estado de la conexión (actor-isolated).
    private func handleState(_ state: NWConnection.State) {
        switch state {
        case .waiting(let error):
            Task {
                await qserver.logMessage(
                    "\(TimeNow()) client connection \(id) (\(endpoint)) waiting: \(error.localizedDescription)"
                )
                await qserver.removeClientConnection(id: id)
            }
        case .ready:
            Task {
                await qserver.logMessage(
                    "\(TimeNow()) client connection \(id) (\(endpoint)) ready"
                )
            }
        case .failed(let error):
            nwConnection.stateUpdateHandler = nil
            nwConnection.forceCancel()
            Task {
                await qserver.logMessage(
                    "\(TimeNow()) client connection \(id) (\(endpoint)) did fail: \(error)"
                )
                await qserver.removeClientConnection(id: id)
            }
        case .setup:
            Task {
                await qserver.logMessage(
                    "\(TimeNow()) client connection \(id) (\(endpoint)) setup"
                )
            }
        case .preparing:
            Task {
                await qserver.logMessage(
                    "\(TimeNow()) client connection \(id) (\(endpoint)) preparing"
                )
            }
        case .cancelled:
            Task {
                await qserver.logMessage(
                    "\(TimeNow()) client connection \(id) (\(endpoint)) cancelled"
                )
            }
        default:
            break
        }
    }

    /// Registra el handler de recepción. Se re-registra tras cada mensaje.
    nonisolated private func registerReceive() {
        nwConnection.receive(
            minimumIncompleteLength: qProtocol.isDatagram ? 0 : 1,
            maximumLength: KPingState.MTU
        ) { [weak self] content, contentContext, isComplete, error in
            guard let self else { return }
            Task {
                await self.handleReceiveData(
                    content, contentContext, isComplete, error
                )
            }
        }
    }

    /// Parar y cancelar la conexión.
    func stop() {
        nwConnection.stateUpdateHandler = nil
        nwConnection.forceCancel()
    }

    ///Send data
    func send(data: Data) {
        self.nwConnection.send(content: data, completion: .contentProcessed( { [id, qserver, endpoint] error in
            if let error = error {
                Task {
                    await qserver.logMessage(
                        "\(TimeNow()) Send error to \(id) (\(endpoint)): \(error)"
                    )
                }
            }
        }))
    }


    //Handle receive data
    func handleReceiveData(_ content: Data?, _ contentContext: NWConnection.ContentContext?, _ isComplete: Bool, _ error: NWError?)
    {

        //Procesar datos recibidos de la conexión
        if let data = content, !data.isEmpty {
            for message in framer.append(data) {
                do {
                    let date_received = Date()

                    decoder.dateDecodingStrategy = .millisecondsSince1970
                    var rtt_result = try decoder.decode(RTTQUIC.self, from: message)

                    rtt_result.Time_server = Int(
                        date_received.timeIntervalSince1970 * 1000 * 1000
                    )
                    rtt_result.LenPayloadReaded = message.count

                    // Send reply
                    encoder.dateEncodingStrategy = .millisecondsSince1970
                    let reply_data = try encoder.encode(rtt_result)
                    self.send(data: reply_data)

                    // Notificar a la GUI
                    let clientID = self.id
                    let clientEndpoint = self.endpoint
                    let received = rtt_result
                    Task {
                        await qserver.pingReceived(
                            clientID: clientID,
                            endpoint: clientEndpoint,
                            rtt: received
                        )
                    }

                } catch {
                    let clientID = self.id
                    let clientEndpoint = self.endpoint
                    Task {
                        await qserver.logMessage(
                            "\(TimeNow()) client connection \(clientID) (\(clientEndpoint)) decode error: \(error)."
                        )
                    }
                }
            }
        }

        //Conexión completada/finalizada (en UDP cada datagrama es "complete")
        if isComplete && !qProtocol.isDatagram {
            let clientID = self.id
            let clientEndpoint = self.endpoint
            Task {
                await qserver.logMessage(
                    "\(TimeNow()) client connection \(clientID) (\(clientEndpoint)) completed"
                )
                await qserver.removeClientConnection(id: clientID)
            }
            return;
        }

        //Error en la conexion
        if let error = error {
            let clientID = self.id
            let clientEndpoint = self.endpoint
            Task {
                await qserver.logMessage(
                    "\(TimeNow()) client connection \(clientID) (\(clientEndpoint)) did end: \(error.localizedDescription)"
                )
                await qserver.removeClientConnection(id: clientID)
            }
            return; //Salimos
        }

        //Registrar de nuevo el handler de recepcion para nuevos datos
        registerReceive()

    }
}
