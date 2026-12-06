//
//  QClient.swift
//
//
//  Created by Alejandro Garcia on 16/5/23.
//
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

import Darwin
import Foundation
import Network

/// Muestra medida por el motor de ping, independiente de la UI.
nonisolated struct ClientSample: Sendable {
    /// id del mensaje (RTTQUIC.Id)
    let id: Int64
    /// RTT medido con reloj monotónico (microsegundos).
    let rttMicros: Double
    /// Time_server - Time_client (reloj de pared, solo informativo).
    let delayMicros: Double
    /// Marca de tiempo para mostrar (reloj de pared).
    let timestampMicros: Double
    /// Línea de registro.
    let message: String
}

/// Cliente de ping. El motor de medición corre en este actor y no depende de la UI.
/// El envío se dispara al estar lista la conexión; el RTT se calcula en la ruta de
/// recepción con `CLOCK_MONOTONIC_RAW`. La UI consume `onSample` a su ritmo.
@available(macOS 12, *)
@available(iOS 15, *)
actor QClient {

    /// remote host
    private let host: NWEndpoint.Host
    /// remote port
    private let port: NWEndpoint.Port
    /// protocolo de transporte (QUIC, TCP o UDP)
    private let qProtocol: QProtocol

    /// Network connection
    private(set) var nwConnection: NWConnection?
    /// networking queue
    private let networkQueue: DispatchQueue?
    /// Framer de objetos JSON para streams (QUIC/TCP) y datagramas (UDP)
    nonisolated let messageFramer = JSONMessageFramer()

    /// Callback externo de cambio de estado (GUI).
    private var handleClientConnectionStateChanged: (@Sendable (NWConnection.State) -> Void)?
    /// Callback de muestras medidas.
    private var onSample: (@Sendable (ClientSample) -> Void)?
    /// Notifica cada mensaje/paquete enviado (id de mensaje).
    private var onPacketSent: (@Sendable (Int64) -> Void)?
    /// Notifica cada mensaje/paquete perdido por timeout (id de mensaje).
    private var onPacketLost: (@Sendable (Int64) -> Void)?

    /// Id de iteración/mensaje.
    private(set) var iteration: Int64 = 1
    /// Indica si lo usa la GUI (afecta solo al logging por consola).
    private var isGUI = false

    /// Intervalo entre envíos (ns). Se puede actualizar en caliente.
    private var intervalNs = 1_000_000_000
    /// Motor en marcha.
    private var isRunning = false
    /// Bucle de envío activo.
    private var pinging = false
    /// Bucle de envío.
    private var sendTask: Task<Void, Never>?
    /// id de mensaje → instante monotónico de envío.
    private var sentAt: [Int64: UInt64] = [:]
    /// Continuación para mantener `start()` vivo hasta parar/fallar.
    private var finishContinuation: CheckedContinuation<Void, Never>?

    // MARK: - Init

    init(host: String, port: UInt16, protocol qProtocol: QProtocol = .quic) {
        self.host = NWEndpoint.Host(host)
        self.port = NWEndpoint.Port(rawValue: port)!
        self.qProtocol = qProtocol
        self.networkQueue = DispatchQueue(label: "uno.kayros.kping.client")
        self.isGUI = false
    }

    // dummy init
    init() {
        self.host = NWEndpoint.Host("localhost")
        self.port = NWEndpoint.Port(rawValue: 0)!
        self.qProtocol = .quic
        self.networkQueue = DispatchQueue(label: "uno.kayros.kping.client")
        self.isGUI = false
    }

    /// Init desde "hostname:port".
    init(addr: String, protocol qProtocol: QProtocol = .quic) throws {
        let addr_split = addr.split(separator: ":")

        if addr_split.count < 2 {
            throw QError.invalidAddress(error: "invalid address: " + addr)
        }

        let hostname = String(addr_split[0])

        guard let port = UInt16(addr_split[1]) else {
            throw QError.invalidPort(error: "invalid port \(addr_split[1])")
        }

        self.init(host: hostname, port: port, protocol: qProtocol)
    }

    // MARK: - Configuración

    func setFlagGUI(isGUI: Bool) {
        self.isGUI = isGUI
    }

    /// Actualiza el intervalo entre pings (ns). Se aplica en el siguiente ciclo.
    func setInterval(_ ns: Int) {
        intervalNs = max(ns, 1_000_000)
    }

    /// Callback de muestras. Debe ser rápido y no bloquear.
    func setOnSample(_ handler: @escaping @Sendable (ClientSample) -> Void) {
        onSample = handler
    }

    /// Notifica cada mensaje/paquete enviado.
    func setOnPacketSent(_ handler: @escaping @Sendable (Int64) -> Void) {
        onPacketSent = handler
    }

    /// Notifica cada mensaje/paquete perdido por timeout.
    func setOnPacketLost(_ handler: @escaping @Sendable (Int64) -> Void) {
        onPacketLost = handler
    }

    func SetClientHandleConnectionStateChanged(
        handleClientConnectionStateChanged: @escaping @Sendable (NWConnection.State) -> Void
    ) {
        self.handleClientConnectionStateChanged = handleClientConnectionStateChanged
    }

    /// Construye los parámetros de red según el protocolo elegido.
    private func makeParameters() -> NWParameters {
        switch qProtocol {
        case .quic:
            let quicOptions = NWProtocolQUIC.Options(alpn: ["kayros.uno"])
            quicOptions.direction = .bidirectional
            quicOptions.idleTimeout = KPingState.CONNECTION_TIMEOUT
            let securityProtocolOptions: sec_protocol_options_t =
                quicOptions.securityProtocolOptions
            sec_protocol_options_set_verify_block(
                securityProtocolOptions,
                {
                    (
                        _: sec_protocol_metadata_t,
                        _: sec_trust_t,
                        complete: @escaping sec_protocol_verify_complete_t
                    ) in
                    complete(true)
                },
                networkQueue!
            )
            return NWParameters(quic: quicOptions)

        case .tcp:
            let tcpOptions = NWProtocolTCP.Options()
            tcpOptions.noDelay = true
            tcpOptions.connectionTimeout = 5
            return NWParameters(tls: nil, tcp: tcpOptions)

        case .udp:
            return NWParameters(dtls: nil, udp: NWProtocolUDP.Options())
        }
    }

    // MARK: - Arranque / parada

    /// Configura la conexión, arranca el motor y espera hasta parar o fallar.
    func start() async throws {
        guard !isRunning else { return }

        isRunning = true
        pinging = false
        iteration = 1
        sentAt.removeAll()
        messageFramer.reset()

        if !isGUI, onSample == nil {
            onSample = { sample in
                print(
                    "\(TimeNow()) id=\(sample.id) Delay=\(Int(sample.delayMicros))us RTT=\(sample.rttMicros)us"
                )
            }
        }

        print("kping 'start' client loop (\(qProtocol.label))")

        let parameters = makeParameters()
        let connection = NWConnection(host: host, port: port, using: parameters)
        nwConnection = connection

        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            Task { await self.handleState(state) }
        }

        armReceive(for: connection)
        connection.start(queue: networkQueue!)

        // La conexión puede estar lista antes de que llegue el callback.
        if connection.state == .ready {
            beginPinging()
        }

        await withCheckedContinuation { continuation in
            if isRunning {
                finishContinuation = continuation
            } else {
                continuation.resume()
            }
        }
    }

    /// Para el motor y la conexión.
    func stopConnection() {
        isRunning = false
        onSample = nil
        stopPinging()
        nwConnection?.stateUpdateHandler = nil
        nwConnection?.cancel()
        nwConnection = nil
        // Los mensajes enviados sin respuesta al detenerse se cuentan como perdidos.
        for key in sentAt.keys {
            onPacketLost?(key)
        }
        sentAt.removeAll()
        finish()
    }

    /// Estado de la conexión (nil si no hay).
    func getConnectionState() -> NWConnection.State? {
        nwConnection?.state
    }

    // MARK: - Estado de la conexión

    private func handleState(_ state: NWConnection.State) {
        if !isGUI {
            switch state {
            case .setup:
                print("\(TimeNow()) setup connection")
            case .preparing:
                print("\(TimeNow()) preparing connection")
            case .ready:
                print("\(TimeNow()) ready connection")
            case .waiting(let error):
                print(
                    "* Client connection state changed to WAITING state \(error.localizedDescription)"
                )
            case .failed(let error):
                print(
                    "* Client connection state changed to FAILED state \(error.localizedDescription)"
                )
            case .cancelled:
                print("\(TimeNow()) cancelled connection")
            @unknown default:
                break
            }
        }

        handleClientConnectionStateChanged?(state)

        switch state {
        case .ready:
            beginPinging()
        case .failed, .cancelled:
            stopPinging()
            finish()
        default:
            break
        }
    }

    // MARK: - Bucle de envío

    /// Envía el primer ping de inmediato y luego al intervalo configurado.
    private func beginPinging() {
        guard isRunning, !pinging else { return }

        pinging = true
        sendPing()

        sendTask = Task {
            while !Task.isCancelled, isRunning, pinging {
                do {
                    try await Task.sleep(
                        nanoseconds: UInt64(max(intervalNs, 1_000_000))
                    )
                } catch {
                    break
                }

                guard !Task.isCancelled, isRunning, pinging else { break }
                sendPing()
            }
        }
    }

    private func stopPinging() {
        pinging = false
        sendTask?.cancel()
        sendTask = nil
    }

    private func sendPing() {
        guard isRunning, pinging, let connection = nwConnection else { return }

        let message = RTTQUIC(
            Id: iteration,
            Time_client: Int(TimeNowDouble()),
            Time_server: 0,
            Data: KPingState.mensaje_data!
        )

        do {
            // Codificación en el actor, sin MainActor.
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .millisecondsSince1970
            let data = try encoder.encode(message)

            let sendId = message.Id
            let monotonic = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
            sentAt[sendId] = monotonic
            onPacketSent?(sendId)
            iteration += 1
            purgeStaleSent(now: monotonic)

            connection.send(
                content: data,
                completion: .contentProcessed { [weak self] error in
                    guard let error else { return }
                    Task { await self?.handleSendError(error) }
                }
            )
        } catch {
            handleSendError(error)
        }
    }

    private func handleSendError(_ error: Error) {
        print("Send error: \(error.localizedDescription)")
        stopPinging()
        nwConnection?.cancel()
        finish()
    }

    private func purgeStaleSent(now: UInt64) {
        let expired = sentAt
            .filter { now &- $0.value > 2_000_000_000 }
            .map(\.key)
        for key in expired {
            sentAt.removeValue(forKey: key)
            onPacketLost?(key)
        }
    }

    // MARK: - Recepción

    /// Arma la recepción; se re-arma inmediatamente en la cola de red, sin MainActor.
    private func armReceive(for connection: NWConnection) {
        let isDatagram = qProtocol.isDatagram
        let minimum = isDatagram ? 0 : 1

        func arm() {
            connection.receive(
                minimumIncompleteLength: minimum,
                maximumLength: KPingState.MTU
            ) { [weak self] content, _, isComplete, error in
                guard let self else { return }

                if let content, !content.isEmpty {
                    Task { await self.handleReceived(content) }
                }

                if error != nil || (isComplete && !isDatagram) {
                    Task { await self.handleReceiveEnd(error) }
                    return
                }

                arm()
            }
        }

        arm()
    }

    private func handleReceived(_ data: Data) {
        guard isRunning else { return }

        for message in messageFramer.append(data) {
            do {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .millisecondsSince1970
                let rttResult = try decoder.decode(RTTQUIC.self, from: message)

                let nowMonotonic = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
                guard let sent = sentAt.removeValue(forKey: rttResult.Id) else {
                    continue
                }

                let rttMicros = Double(nowMonotonic &- sent) / 1000.0
                let delayMicros = Double(
                    rttResult.Time_server - rttResult.Time_client
                )
                let sample = ClientSample(
                    id: rttResult.Id,
                    rttMicros: rttMicros,
                    delayMicros: delayMicros,
                    timestampMicros: TimeNowDouble(),
                    message:
                        "\(TimeNow()) id=\(rttResult.Id) delay=\(Int(delayMicros))us RTT=\(rttMicros)us"
                )
                onSample?(sample)
            } catch {
                print("Unexpected error: \(error).")
            }
        }
    }

    private func handleReceiveEnd(_ error: NWError?) {
        if let error {
            print("connection ended: \(error.localizedDescription)")
        } else {
            print("connection ended")
        }

        stopPinging()
        finish()
    }

    /// Despierta a `start()` cuando el motor termina.
    private func finish() {
        isRunning = false
        finishContinuation?.resume()
        finishContinuation = nil
    }
}
