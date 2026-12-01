//
//  QServer.swift
//
//
//  Created by Alejandro Garcia on 15/5/23.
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
import Security

///Clase QServer. Escucha por conexiones QUIC.
@available(macOS 12, *)
@available(iOS 15, *)
actor QServer {

    /// port de escucha
    let port: NWEndpoint.Port
    /// protocolo de transporte del listener
    private let qProtocol: QProtocol
    ///Set de seguimiento de conexiones activas
    private(set) var dicClientsConnections: Dictionary<UUID,QServerClientConnection> = [:]
    ///Listener de escucha
    private(set) var listener: NWListener?
    /// Opciones QUIC y parámetros. Se retinen mientras viva el servidor
    /// (el listener no garantiza mantenerlos vivos por sí solo).
    private var quicOptions: NWProtocolQUIC.Options?
    private var parameters: NWParameters?
    /// Identidad TLS. Se retiene para que no se libere durante el handshake.
    private var tlsIdentity: SecIdentity?
    private var tlsSecIdentity: sec_identity_t?
    ///networking queue
    private let networkQueue: DispatchQueue
    ///Estado del listener de escucha (read only var)
    var state: NWListener.State? { get { return listener?.state } }

    // kping
    private let kping: KPingState?

    /// Bandera de parada para el bucle del CLI.
    private var isStopped = false

    // MARK: - Callbacks GUI

    /// Cambio de estado del listener
    private var handleStateChanged: (@Sendable (NWListener.State) -> Void)?
    /// Mensaje de log
    private var handleLog: (@Sendable (String) -> Void)?
    /// Cambio en el número de clientes conectados
    private var handleClientCountChanged: (@Sendable (Int) -> Void)?
    /// Ping recibido de un cliente (id de conexión, endpoint, mensaje)
    private var handlePingReceived: (@Sendable (UUID, String, RTTQUIC) -> Void)?

    /// init
    init(port: UInt16, protocol qProtocol: QProtocol = .quic) {

        //Listening port
        self.port = NWEndpoint.Port(rawValue: port)!
        self.qProtocol = qProtocol

        //NetworkQueue
        networkQueue = DispatchQueue(label: "uno.kayros.kping.server")

        self.kping = KPingState()
        Task{ await self.kping?.setQServer(qserver: self) }
    }

    // MARK: - Configuración de callbacks

    /// Registra los callbacks que usa la GUI para mostrar el estado del servidor.
    func setHandlers(
        stateChanged: @escaping @Sendable (NWListener.State) -> Void,
        log: @escaping @Sendable (String) -> Void,
        clientCountChanged: @escaping @Sendable (Int) -> Void,
        pingReceived: @escaping @Sendable (UUID, String, RTTQUIC) -> Void
    ) {
        self.handleStateChanged = stateChanged
        self.handleLog = log
        self.handleClientCountChanged = clientCountChanged
        self.handlePingReceived = pingReceived
    }

    /// Elimina los callbacks registrados.
    func clearHandlers() {
        handleStateChanged = nil
        handleLog = nil
        handleClientCountChanged = nil
        handlePingReceived = nil
    }

    // MARK: - Conexiones de clientes

    ///Number of  connection
    func clientsConnectionsNumber() -> Int  {
        return dicClientsConnections.count
    }

    ///Remove a clientConnection
    func removeClientConnection(id: UUID)
    {
        dicClientsConnections.removeValue(forKey: id)
        notifyClientCount()
    }

    ///Añade una clientConnection
    func addClientConnection(connection: QServerClientConnection)
    {
        dicClientsConnections[connection.id] = connection
        logMessage("\(TimeNow()) New client connection \(connection.id) from \(connection.endpoint)")
        notifyClientCount()
    }

    // MARK: - Notificaciones internas

    /// Escribe en consola y notifica a la GUI.
    func logMessage(_ message: String) {
        print(message)
        handleLog?(message)
    }

    /// Notifica un ping recibido de un cliente.
    func pingReceived(clientID: UUID, endpoint: String, rtt: RTTQUIC) {
        handlePingReceived?(clientID, endpoint, rtt)
    }

    private func notifyClientCount() {
        handleClientCountChanged?(dicClientsConnections.count)
    }

    private func handleStateUpdate(_ newState: NWListener.State) {
        logMessage("\(TimeNow()) Server status changed to \(newState)")
        handleStateChanged?(newState)

        switch newState {
        case .failed, .cancelled:
            isStopped = true
        default:
            break
        }
    }

    // MARK: - Arranque / parada

    /// Configura y arranca el listener QUIC en todas las interfaces.
    /// Retorna inmediatamente (pensado para la GUI).
    func startListening() async throws {

        logMessage("\(TimeNow()) Starting kping \(qProtocol.label) server on port: \(self.port) (all interfaces)")

        let networkParameters: NWParameters

        switch qProtocol {
        case .quic:
            //Parámetros de QUIC
            let quicOptions = NWProtocolQUIC.Options(alpn: ["kayros.uno"])
            quicOptions.direction = .bidirectional
            quicOptions.idleTimeout = KPingState.CONNECTION_TIMEOUT
            self.quicOptions = quicOptions
            let securityProtocolOptions: sec_protocol_options_t = quicOptions.securityProtocolOptions
            sec_protocol_options_set_verify_block(securityProtocolOptions,
                                                  { (_: sec_protocol_metadata_t,
                                                     _: sec_trust_t,
                                                     complete: @escaping sec_protocol_verify_complete_t) in
                complete(true)
            }, networkQueue)

            //Identidad TLS: llavero "KPING" (macOS) o .p12 empaquetado (iOS y macOS)
            guard let identity = loadServerIdentity() else {
                throw QError.generic(
                    error: "No TLS identity found. Install a keychain certificate 'KPING' or add kping.p12 to the app bundle."
                )
            }
            guard let secIdentity = sec_identity_create(identity) else {
                throw QError.generic(error: "Could not create the TLS identity.")
            }
            self.tlsIdentity = identity
            self.tlsSecIdentity = secIdentity
            sec_protocol_options_set_local_identity(
                quicOptions.securityProtocolOptions, secIdentity)
            sec_protocol_options_set_min_tls_protocol_version(
                quicOptions.securityProtocolOptions, .TLSv12)

            networkParameters = NWParameters(quic: quicOptions)

        case .tcp:
            let tcpOptions = NWProtocolTCP.Options()
            tcpOptions.noDelay = true
            tcpOptions.connectionTimeout = 5
            networkParameters = NWParameters(tls: nil, tcp: tcpOptions)

        case .udp:
            networkParameters = NWParameters(dtls: nil, udp: NWProtocolUDP.Options())
        }

        self.parameters = networkParameters

        //Inicializa el listener con los parametros de options y el port.
        //NWListener(using:on:) escucha en todas las interfaces locales.
        let newListener = try NWListener(using: networkParameters, on: self.port)
        self.listener = newListener
        self.isStopped = false

        //Set handle change of state
        newListener.stateUpdateHandler = { [weak self] newState in
            guard let self else { return }
            Task { await self.handleStateUpdate(newState) }
        }

        //Set handle for new connections of clients
        newListener.newConnectionHandler = { [weak self] connection in
            guard let self else { return }

            let clientConnection = QServerClientConnection(
                qserver: self,
                id: UUID(),
                nwConnection: connection,
                queue: networkQueue,
                protocol: qProtocol
            )

            //Arrancar la conexión de inmediato en la cola del listener.
            clientConnection.start(queue: networkQueue)

            Task {
                //Añade cliente al diccionario
                await self.addClientConnection(connection: clientConnection)
            }
        }

        newListener.start(queue: networkQueue) //Inicia cola
    }

    /// Arranca el servidor y mantiene vivo el proceso (modo CLI).
    func start() async throws {

        try await startListening()

        while !isStopped {  //Server espera hasta la finalización
            switch self.state {
            case .ready?:
                try await Task.sleep(nanoseconds: KPingState.DELAY_LOOP_SERVER_ns)
                logMessage(
                    "\(TimeNow()) Server status: READY ; online clients: \(self.clientsConnectionsNumber())"
                )

            case .cancelled?:
                logMessage(
                    "\(TimeNow()) Server status: CANCELLED ; online clients: \(self.clientsConnectionsNumber())"
                )
                isStopped = true

            case .failed?:
                logMessage(
                    "\(TimeNow()) Server status: FAILED ; online clients: \(self.clientsConnectionsNumber())"
                )
                isStopped = true

            default:
                try await Task.sleep(nanoseconds: KPingState.DELAY_1SEG_ns)  //nanosegundos
            }
        }
    }

    ///Stop qping server, and stop all connections.
    func stop() {
        isStopped = true
        listener?.stateUpdateHandler = nil
        listener?.newConnectionHandler = nil
        listener?.cancel()
        listener = nil
        parameters = nil
        quicOptions = nil
        tlsIdentity = nil
        tlsSecIdentity = nil

        let connections = dicClientsConnections.values
        dicClientsConnections.removeAll()

        for connection in connections {
            Task { await connection.stop() }
        }

        handleClientCountChanged?(0)
        logMessage("\(TimeNow()) Server stopped")
    }

    // MARK: - Identidad TLS

    /// Obtiene una identidad TLS. Se prefiere el .p12 empaquetado en la app (funciona
    /// igual en iOS y macOS); si no existe, se usa el certificado "KPING" del llavero
    /// (solo macOS).
    private func loadServerIdentity() -> SecIdentity? {
        if let identity = bundledIdentity() {
            logMessage("\(TimeNow()) Using bundled kping.p12 TLS identity")
            return identity
        }
#if os(macOS)
        if let identity = keychainIdentity() {
            logMessage("\(TimeNow()) Using keychain TLS identity")
            return identity
        }
#endif
        return nil
    }

#if os(macOS)
    /// Certificado "KPING"/"kping" instalado en el llavero de macOS.
    private func keychainIdentity() -> SecIdentity? {
        // El certificado puede estar guardado con la etiqueta en mayúsculas o minúsculas.
        for label in ["KPING", "kping"] {
            let getquery = [kSecClass: kSecClassCertificate,
                            kSecAttrLabel: label,
                            kSecReturnRef: true] as NSDictionary

            var item: CFTypeRef?
            let status = SecItemCopyMatching(getquery as CFDictionary, &item)
            guard status == errSecSuccess, let item else {
                continue
            }

            guard CFGetTypeID(item) == SecCertificateGetTypeID() else {
                continue
            }

            let certificate = item as! SecCertificate
            var identity: SecIdentity?
            let identityStatus = SecIdentityCreateWithCertificate(nil, certificate, &identity)
            if identityStatus == errSecSuccess, let identity {
                return identity
            }
        }

        return nil
    }
#endif

    /// Identidad autofirmada empaquetada en el bundle (kping.p12).
    private func bundledIdentity() -> SecIdentity? {
        guard let url = Bundle.main.url(forResource: "kping", withExtension: "p12"),
              let data = try? Data(contentsOf: url)
        else {
            return nil
        }

        let options = [kSecImportExportPassphrase as String: "kping"] as CFDictionary
        var items: CFArray?
        let status = SecPKCS12Import(data as CFData, options, &items)

        guard status == errSecSuccess,
              let array = items as? [[String: Any]],
              let first = array.first,
              let identity = first[kSecImportItemIdentity as String]
        else {
            return nil
        }

        return identity as! SecIdentity
    }
}
