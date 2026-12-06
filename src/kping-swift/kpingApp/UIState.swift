//
//  AppData.swift
//  kping-gui
//
//  Created by Alejandro Garcia on 18/2/24.
//
//  Copyright © 2023-2024 Alejandro Garcia <iacobus75@gmail.com>  <alejandro@kayros.uno>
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
import SwiftUI
import Combine
import SwiftData

/// Modo de funcionamiento de la app.
enum AppMode: String, CaseIterable, Identifiable {
    case client
    case server

    var id: String { rawValue }

    var label: String {
        switch self {
        case .client: return "Client"
        case .server: return "Server"
        }
    }
}

/// Apariencia visual de la app: solo claro u oscuro.
enum AppAppearance: String, CaseIterable, Identifiable {
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    /// Icono del modo al que se cambiará al pulsar el control.
    var symbolName: String {
        switch self {
        case .light: return "moon.fill"
        case .dark: return "sun.max.fill"
        }
    }

    /// Siguiente apariencia al pulsar el control de la barra de título.
    var next: AppAppearance {
        switch self {
        case .light: return .dark
        case .dark: return .light
        }
    }

    var preferredColorScheme: ColorScheme {
        switch self {
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Evento del motor de cliente para la UI (muestra medida o línea de log).
nonisolated enum ClientEvent: Sendable {
    case sample(ClientSample)
    case log(String, Double)
}

/// Buffer thread-safe entre el motor de medición y la UI.
nonisolated final class ClientEventBuffer: @unchecked Sendable {
    private var events: [ClientEvent] = []
    private let lock = NSLock()

    func append(_ event: ClientEvent) {
        lock.lock()
        events.append(event)
        lock.unlock()
    }

    func drain() -> [ClientEvent] {
        lock.lock()
        defer { lock.unlock() }
        let out = events
        events.removeAll(keepingCapacity: true)
        return out
    }

    func clear() {
        lock.lock()
        events.removeAll(keepingCapacity: true)
        lock.unlock()
    }
}

///
///Datos de la aplicación GUI, observable.
///
@Observable
@MainActor
class UIState{
    //Singleton
    static let shared = UIState()
    var showAboutView = false

    /// Ejecutar qping. Enlazado a los botones stop y start en NodeView
    var runPing = false
    var path = NavigationPath()
    var vistaActiva = TipoVistaActiva.root

    /// Modo actual: cliente o servidor.
    var mode: AppMode = .client

    /// Apariencia visual: clara u oscura.
    var appearance: AppAppearance = .dark

    /// IP o hostname del equipo al que conectar. Editable en el panel cliente.
    var host: String = ""
    /// Puerto de destino del cliente. Editable, por defecto 25450.
    var clientPort: UInt16 = 25450
    /// Puerto de escucha del servidor. Editable, por defecto 25450.
    var serverPort: UInt16 = 25450
    /// Intervalo de envío del cliente en nanosegundos (1 s por defecto).
    var clientIntervalns: Int = 1000 * 1000 * 1000
    /// Protocolo del cliente.
    var clientProtocol: ClientProtocol = .quic
    /// Protocolo del servidor.
    var serverProtocol: QProtocol = .quic
    /// Últimos hosts usados (máximo 10), persistidos entre ejecuciones.
    var recentHosts: [String] = []

    /// Cluster que se está editando
    var editCluster = ClusterK8S()

    /// Cluster que esta ejecutándose (running)
    var clusterRunning = ClusterK8S()
    /// Pinger ICMP activo, si el protocolo del cliente es ICMP.
    var icmpPinger: ICMPPinger?
    /// Buffer de eventos del motor de cliente (medición independiente de la UI).
    nonisolated private let clientEvents = ClientEventBuffer()
    /// Tarea de publicación de snapshots a ~10 Hz.
    private var publishTask: Task<Void, Never>?

    // MARK: - Estado del servidor
    /// Servidor en ejecución
    var server: QServer?
    var serverRunning = false
    var serverState = "Stopped"
    var serverClients = 0
    var serverPingCount = 0
    /// Registro de actividad del servidor
    var serverLog: [RTTData] = []
    
    var QUIC_UDP = true
    //var estadoCluster = "Stop"
    //var qpingOutputNode = ""
   
    var sidebarbackground: (any View)?
    // var selectionProtocol = "QUIC+UDP"
    // var nodeSelected = ""
       
    /// Time de actualizacon datos del GUI
    var timestamp: String = TimeNow()
    
    /// Send interval between pings in ns
    //var sendIntervalns = 1000 * 1000 * 1000//ns, default 1000ms=1seg
    
    /// qclient
    //var qclient: QClient?

    // MARK: - Persistencia
    private static let lastHostKey = "lastHost"
    private static let lastPortKey = "lastPort"          // legado
    private static let clientPortKey = "clientPort"
    private static let serverPortKey = "serverPort"
    private static let clientIntervalKey = "clientIntervalns"
    /// Intervalo mínimo ofrecido por la UI (100 ms).
    private static let minimumClientIntervalNs = 100_000_000
    private static let clientProtocolKey = "clientProtocol"
    private static let serverProtocolKey = "serverProtocol"
    private static let recentHostsKey = "recentHosts"
    private static let modeKey = "appMode"
    private static let appearanceKey = "appAppearance"
    private static let maxRecentHosts = 10

    private init() {
        let defaults = UserDefaults.standard
        host = defaults.string(forKey: Self.lastHostKey) ?? ""

        // Migración desde el antiguo puerto único.
        let legacyPort = defaults.integer(forKey: Self.lastPortKey)
        let fallbackPort = legacyPort > 0 ? UInt16(clamping: legacyPort) : 25450

        let savedClientPort = defaults.integer(forKey: Self.clientPortKey)
        clientPort = savedClientPort > 0 ? UInt16(clamping: savedClientPort) : fallbackPort

        let savedServerPort = defaults.integer(forKey: Self.serverPortKey)
        serverPort = savedServerPort > 0 ? UInt16(clamping: savedServerPort) : fallbackPort

        let savedInterval = defaults.integer(forKey: Self.clientIntervalKey)
        let restoredInterval = savedInterval > 0 ? savedInterval : 1000 * 1000 * 1000
        clientIntervalns = max(restoredInterval, Self.minimumClientIntervalNs)

        if let raw = defaults.string(forKey: Self.clientProtocolKey),
           let savedProtocol = ClientProtocol(rawValue: raw) {
            clientProtocol = savedProtocol
        }
        if let raw = defaults.string(forKey: Self.serverProtocolKey),
           let savedProtocol = QProtocol(rawValue: raw) {
            serverProtocol = savedProtocol
        }

        recentHosts = defaults.stringArray(forKey: Self.recentHostsKey) ?? []
        if let rawMode = defaults.string(forKey: Self.modeKey),
           let savedMode = AppMode(rawValue: rawMode) {
            mode = savedMode
        }
        if let rawAppearance = defaults.string(forKey: Self.appearanceKey),
           let savedAppearance = AppAppearance(rawValue: rawAppearance) {
            appearance = savedAppearance
        }
    }

    /// Cambia la apariencia y la persiste.
    func setAppearance(_ appearance: AppAppearance) {
        guard self.appearance != appearance else { return }
        self.appearance = appearance
        UserDefaults.standard.set(appearance.rawValue, forKey: Self.appearanceKey)
    }

    /// Guarda host, puertos, intervalo, modo, apariencia y hosts recientes.
    func saveConnectionSettings() {
        let defaults = UserDefaults.standard
        defaults.set(host, forKey: Self.lastHostKey)
        defaults.set(Int(clientPort), forKey: Self.clientPortKey)
        defaults.set(Int(serverPort), forKey: Self.serverPortKey)
        defaults.set(clientIntervalns, forKey: Self.clientIntervalKey)
        defaults.set(clientProtocol.rawValue, forKey: Self.clientProtocolKey)
        defaults.set(serverProtocol.rawValue, forKey: Self.serverProtocolKey)
        defaults.set(recentHosts, forKey: Self.recentHostsKey)
        defaults.set(mode.rawValue, forKey: Self.modeKey)
        defaults.set(appearance.rawValue, forKey: Self.appearanceKey)
    }

    /// Añade un host a la lista de recientes (sin duplicados, máximo 10).
    func addRecentHost(_ host: String) {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        recentHosts.removeAll { $0 == trimmed }
        recentHosts.insert(trimmed, at: 0)
        if recentHosts.count > Self.maxRecentHosts {
            recentHosts = Array(recentHosts.prefix(Self.maxRecentHosts))
        }
        saveConnectionSettings()
    }

    /// Elimina un host concreto de la lista de recientes.
    func removeRecentHost(_ host: String) {
        recentHosts.removeAll { $0 == host }
        saveConnectionSettings()
    }

    /// Elimina hosts de la lista de recientes por índices.
    func removeRecentHosts(at offsets: IndexSet) {
        recentHosts.remove(atOffsets: offsets)
        saveConnectionSettings()
    }

    // MARK: - Ciclo de vida cliente / servidor

    /// Limpia los datos del cliente (registros, contadores y gauge).
    func clearClient() {
        clientEvents.clear()
        if clusterRunning.id != ClusterK8S.idINVALID {
            clusterRunning.resetCounter()
        }
    }

    /// Limpia el registro y contadores del servidor.
    func clearServer() {
        serverLog.removeAll()
        serverPingCount = 0
    }

    /// Arranca el cliente contra `host` usando el protocolo seleccionado.
    func startClient() async {
        host = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty else { return }

        addRecentHost(host)
        let targetHost = host
        let targetPort = clientPort
        let selectedProtocol = clientProtocol

        // Parar conexión/pinger anteriores y la publicación.
        stopPublishing(flush: false)
        clientEvents.clear()
        icmpPinger?.stop()
        icmpPinger = nil
        if clusterRunning.id != ClusterK8S.idINVALID,
           let previous = clusterRunning.qclient {
            await previous.stopConnection()
        }

        runPing = true
        clusterRunning = ClusterK8S(
            host: targetHost,
            port: selectedProtocol.usesPort ? targetPort : 0
        )
        clusterRunning.sendIntervalns = clientIntervalns
        clusterRunning.kpingProtocol = selectedProtocol.shortLabel
        clusterRunning.estadoCluster = "Connecting"
        startPublishing()

        if selectedProtocol == .icmp {
            appendClientLog("Pinging \(targetHost) with ICMP...")

            let pinger = ICMPPinger(
                host: targetHost,
                intervalNs: clientIntervalns
            )
            pinger.onSample = { [weak self] rtt, message in
                self?.clientEvents.append(
                    .sample(
                        ClientSample(
                            id: 0,
                            rttMicros: rtt,
                            delayMicros: 0,
                            timestampMicros: TimeNowDouble(),
                            message: message
                        )
                    )
                )
            }
            pinger.onLog = { [weak self] message in
                self?.clientEvents.append(.log(message, TimeNowDouble()))
            }
            pinger.onError = { [weak self] message in
                Task { @MainActor in
                    self?.icmpFailed(message)
                }
            }
            pinger.onPacketSent = { [weak self] _ in
                Task { @MainActor in
                    self?.clusterRunning.incrementSent()
                }
            }
            pinger.onPacketLost = { [weak self] seq in
                Task { @MainActor in
                    self?.clusterRunning.incrementLost()
                    self?.appendClientLog("ICMP timeout: seq=\(seq)")
                }
            }
            icmpPinger = pinger
            pinger.start()
            return
        }

        Task(name: "runQClientGUI2") {
            do {
                appendClientLog("Connecting to: \(targetHost)")

                let qclient = QClient(
                    host: targetHost,
                    port: targetPort,
                    protocol: selectedProtocol.transport ?? .quic
                )

                await qclient.setFlagGUI(isGUI: true)
                await qclient.setInterval(clientIntervalns)
                await qclient.setOnSample { [weak self] sample in
                    self?.clientEvents.append(.sample(sample))
                }
                await qclient.setOnPacketSent { [weak self] _ in
                    Task { @MainActor in
                        self?.clusterRunning.incrementSent()
                    }
                }
                await qclient.setOnPacketLost { [weak self] _ in
                    Task { @MainActor in
                        self?.clusterRunning.incrementLost()
                        self?.appendClientLog("\(self?.clientProtocol.shortLabel ?? "") timeout: id lost")
                    }
                }
                await qclient.SetClientHandleConnectionStateChanged(
                    handleClientConnectionStateChanged: { state in
                        Task { @MainActor in
                            UIState.shared.handleClientConnectionState(
                                state, from: qclient
                            )
                        }
                    })

                clusterRunning.qclient = qclient
                try await qclient.start()
            } catch {
                runPing = false
                clusterRunning.estadoCluster = "Error"
            }
        }
    }

    /// Para el cliente (QClient o pinger ICMP).
    func stopClient() {
        runPing = false
        clusterRunning.estadoCluster = "Stopped"
        stopPublishing(flush: true)
        icmpPinger?.stop()
        icmpPinger = nil
        if clusterRunning.id != ClusterK8S.idINVALID,
           let qclient = clusterRunning.qclient {
            Task { await qclient.stopConnection() }
        }
    }

    /// Actualiza el intervalo del cliente y lo aplica al motor en marcha.
    func updateClientInterval(_ ns: Int) {
        clientIntervalns = ns
        clusterRunning.sendIntervalns = ns
        icmpPinger?.setInterval(ns)
        if let qclient = clusterRunning.qclient {
            Task { await qclient.setInterval(ns) }
        }
        saveConnectionSettings()
    }

    /// Cambios de estado de la conexión QClient (GUI).
    func handleClientConnectionState(
        _ state: NWConnection.State,
        from client: QClient
    ) {
        guard let current = clusterRunning.qclient, current === client else {
            return
        }

        switch state {
        case .ready:
            if clusterRunning.estadoCluster != "Online" {
                clusterRunning.estadoCluster = "Online"
            }
        case .preparing:
            if clusterRunning.estadoCluster != "Connecting" {
                clusterRunning.estadoCluster = "Connecting"
            }
        case .waiting:
            if clusterRunning.estadoCluster != "Waiting" {
                clusterRunning.estadoCluster = "Waiting"
            }
        case .setup:
            if clusterRunning.estadoCluster != "Setup" {
                clusterRunning.estadoCluster = "Setup"
            }
        case .failed:
            runPing = false
            clusterRunning.estadoCluster = "Error"
            appendClientLog("Connection failed")
            stopPublishing(flush: true)
        case .cancelled:
            runPing = false
            clusterRunning.estadoCluster = "Stopped"
            stopPublishing(flush: true)
        @unknown default:
            break
        }
    }

    /// Añade una línea al registro del cliente.
    func appendClientLog(
        _ message: String,
        at timestamp: Double = TimeNowDouble()
    ) {
        clusterRunning.kpingDataString.append(
            RTTData(
                string: message,
                timeReceived: timestamp,
                delay: 0.0,
                rtt: 0.0
            )
        )
        if clusterRunning.kpingDataString.count > KPingState.MAX_LINES_GUI {
            clusterRunning.kpingDataString.removeFirst(
                clusterRunning.kpingDataString.count - KPingState.MAX_LINES_GUI
            )
        }
    }

    /// El pinger ICMP falló (resolución, socket, etc.).
    func icmpFailed(_ message: String) {
        runPing = false
        clusterRunning.estadoCluster = "Error"
        appendClientLog("ICMP error: \(message)")
        icmpPinger?.stop()
        icmpPinger = nil
        stopPublishing(flush: true)
    }

    // MARK: - Publicación de muestras a ~10 Hz

    /// Arranca la tarea que vuelca el buffer de eventos a la UI cada 100 ms.
    private func startPublishing() {
        publishTask?.cancel()
        publishTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 100_000_000)
                self?.flushClientEvents()
            }
        }
    }

    /// Para la publicación y, opcionalmente, vuelca lo pendiente.
    private func stopPublishing(flush: Bool) {
        publishTask?.cancel()
        publishTask = nil
        if flush {
            flushClientEvents()
        }
    }

    /// Vuelca eventos pendientes en una sola actualización observable.
    private func flushClientEvents() {
        let events = clientEvents.drain()
        guard !events.isEmpty else { return }

        var samples: [ClientSample] = []
        for event in events {
            switch event {
            case .sample(let sample):
                samples.append(sample)
            case .log(let message, let timestamp):
                appendClientLog(message, at: timestamp)
            }
        }

        if !samples.isEmpty {
            clusterRunning.apply(samples: samples)
            if clusterRunning.estadoCluster != "Online" {
                clusterRunning.estadoCluster = "Online"
            }
        }
    }

    /// Arranca el servidor QUIC escuchando en todas las interfaces.
    func startServer() async {
        // Reiniciar solo el servidor si ya estaba activo.
        await stopServer()

        serverClients = 0
        serverPingCount = 0
        serverState = "Starting"
        serverLog.append(
            RTTData(
                string: "\(TimeNow()) Starting \(serverProtocol.label) server on port \(serverPort) (all interfaces)",
                timeReceived: TimeNowDouble(),
                delay: 0.0,
                rtt: 0.0
            )
        )
        trimServerLog()

        let newServer = QServer(port: serverPort, protocol: serverProtocol)

        await newServer.setHandlers(
            stateChanged: { state in
                Task { @MainActor in
                    let ui = UIState.shared
                    switch state {
                    case .setup:
                        ui.serverState = "Setup"
                    case .waiting(let error):
                        ui.serverState = "Waiting: \(error.localizedDescription)"
                    case .ready:
                        ui.serverRunning = true
                        ui.serverState = "Ready"
                    case .failed(let error):
                        ui.serverRunning = false
                        ui.serverState = "Failed: \(error.localizedDescription)"
                    case .cancelled:
                        ui.serverRunning = false
                        ui.serverState = "Cancelled"
                    default:
                        ui.serverState = "\(state)"
                    }
                }
            },
            log: { message in
                Task { @MainActor in
                    UIState.shared.appendServerLog(message)
                }
            },
            clientCountChanged: { count in
                Task { @MainActor in
                    UIState.shared.serverClients = count
                }
            },
            pingReceived: { clientID, endpoint, rtt in
                Task { @MainActor in
                    let ui = UIState.shared
                    ui.serverPingCount += 1
                    let shortID = clientID.uuidString.prefix(8)
                    ui.appendServerLog(
                        "\(TimeNow()) ping from \(shortID) (\(endpoint)): \(rtt.LenPayloadReaded) bytes"
                    )
                }
            }
        )

        self.server = newServer

        do {
            try await newServer.startListening()
            serverRunning = true
            serverState = "Ready"
        } catch {
            serverRunning = false
            serverState = "Failed"
            appendServerLog("\(TimeNow()) Server error: \(error.localizedDescription)")
            await newServer.clearHandlers()
            self.server = nil
        }
    }

    /// Para el servidor QUIC.
    func stopServer() async {
        guard let server else {
            serverRunning = false
            serverState = "Stopped"
            return
        }
        await server.stop()
        await server.clearHandlers()
        self.server = nil
        serverRunning = false
        serverState = "Stopped"
    }

    /// Añade una línea al registro del servidor.
    func appendServerLog(_ message: String) {
        serverLog.append(
            RTTData(
                string: message,
                timeReceived: TimeNowDouble(),
                delay: 0.0,
                rtt: 0.0
            )
        )
        trimServerLog()
    }

    private func trimServerLog() {
        if serverLog.count > KPingState.MAX_LINES_GUI {
            serverLog.removeFirst(serverLog.count - KPingState.MAX_LINES_GUI)
        }
    }

    func setTimeStamp(timestamp: String) {
        self.timestamp = timestamp
    }
}

extension Formatter {
    static let number = NumberFormatter()
}

extension FloatingPoint {
    func fractionDigitsRounded(to digits: Int, roundingMode:  NumberFormatter.RoundingMode = .halfEven) -> String {
        Formatter.number.roundingMode = roundingMode
        Formatter.number.minimumFractionDigits = digits
        Formatter.number.maximumFractionDigits = digits
        return Formatter.number.string(for:  self) ?? ""
    }
}

