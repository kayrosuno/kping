//
//  ServerPanelView.swift
//  kping-gui
//
//  Created by Alejandro Garcia on 1/12/26.
//
//  Copyright © 2023-2026 Alejandro Garcia <iacobus75@gmail.com>  <alejandro@kayros.uno>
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

import SwiftUI

/// Panel completo del modo servidor: listener, estado y actividad.
struct ServerPanelView: View {
    @Environment(UIState.self) private var uiState

    private var isListening: Bool { uiState.serverRunning }
    private var hasServer: Bool { uiState.server != nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                header
                controlCard(uiState: uiState)
                heroCard
                logCard
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .background(Color.clear)
        }
        .scrollIndicators(.hidden)
        .scrollContentBackground(.hidden)
        .background(Color.clear)
    }

    // MARK: - Cabecera

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Server")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(DashGradient.accentHorizontal)

                Text("Listen for pings over QUIC, TCP or UDP")
                    .font(.subheadline)
                    .foregroundStyle(.dashTextSecondary)
            }

            Spacer()

            StatusPill(
                text: statusText,
                color: statusColor,
                icon: "circle.fill",
                isActive: isListening
            )
        }
    }

    // MARK: - Tarjeta de control

    private func controlCard(uiState state: UIState) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            CardTitle(icon: "slider.horizontal.3", title: "Listener")

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    portField(uiState: state)
                    protocolPicker(uiState: state)
                    listeningHint
                    Spacer(minLength: 8)
                    actionButtons
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        portField(uiState: state)
                        protocolPicker(uiState: state)
                        listeningHint
                    }
                    actionButtons
                }
            }

            ProtocolNote(
                text: uiState.serverProtocol.serverExplanation,
                tint: .dashViolet
            )
        }
        .glassCard()
    }

    private func portField(uiState state: UIState) -> some View {
        @Bindable var uiState = state

        return HStack(spacing: 6) {
            Text("Port")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.dashTextSecondary)

            TextField("Port", value: $uiState.serverPort, format: .number)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .frame(width: 56)
                .padding(.vertical, 7)
                .padding(.horizontal, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(.dashFieldFill)
                )
#if os(iOS)
                .keyboardType(.numberPad)
#endif
                .onChange(of: uiState.serverPort) { _, _ in
                    uiState.saveConnectionSettings()
                }
        }
    }

    private var listeningHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "network")
                .font(.caption)
                .foregroundStyle(Color.dashCyan)
            Text("All interfaces · \(uiState.serverProtocol.shortLabel) · 0.0.0.0 / ::")
                .font(.caption)
                .foregroundStyle(.dashTextTertiary)
        }
    }

    private func protocolPicker(uiState state: UIState) -> some View {
        Menu {
            ForEach(QProtocol.allCases) { proto in
                Button {
                    state.serverProtocol = proto
                    state.saveConnectionSettings()
                } label: {
                    Label(proto.label, systemImage: proto.icon)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: state.serverProtocol.icon)
                Text(state.serverProtocol.label)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .bold))
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(Color.dashViolet)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.dashViolet.opacity(0.12)))
            .overlay(Capsule().strokeBorder(Color.dashViolet.opacity(0.25), lineWidth: 1))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(hasServer)
    }

    private var actionButtons: some View {
        HStack(spacing: 10) {
            Button {
                toggleServer()
            } label: {
                Label(
                    hasServer ? "Stop" : "Start",
                    systemImage: hasServer ? "stop.fill" : "play.fill"
                )
                .font(.callout.weight(.semibold))
                .frame(minWidth: 76)
            }
            .buttonStyle(.glassProminent)
            .tint(hasServer ? Color.dashRed : Color.dashGreen)
            .sensoryFeedback(hasServer ? .stop : .start, trigger: hasServer)

            Button {
                uiState.clearServer()
            } label: {
                Label("Clear", systemImage: "trash")
                    .font(.callout.weight(.semibold))
            }
            .buttonStyle(.glass)
        }
    }

    // MARK: - Héroe

    private var heroCard: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 28) {
                RadarPulseView(active: isListening)
                VStack(alignment: .leading, spacing: 10) {
                    heroText
                    statGrid
                }
            }

            VStack(spacing: 18) {
                RadarPulseView(active: isListening)
                VStack(alignment: .leading, spacing: 10) {
                    heroText
                    statGrid
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var heroText: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(isListening ? "Listening" : "Server stopped")
                .font(.headline)
                .foregroundStyle(.dashTextPrimary)

            Text(
                isListening
                    ? "Port \(uiState.serverPort) · all interfaces"
                    : "Choose a port and press Start"
            )
            .font(.subheadline)
            .foregroundStyle(.dashTextSecondary)
        }
    }

    private var statGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 118), spacing: 10)],
            spacing: 10
        ) {
            StatTile(
                icon: "person.2.fill",
                title: "Clients",
                value: "\(uiState.serverClients)",
                tint: .dashCyan
            )
            StatTile(
                icon: "waveform.path.ecg",
                title: "Pings",
                value: "\(uiState.serverPingCount)",
                tint: .dashMint
            )
            StatTile(
                icon: "dot.radiowaves.left.and.right",
                title: "State",
                value: shortState,
                tint: stateTint
            )
        }
    }

    // MARK: - Registro

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CardTitle(icon: "text.alignleft", title: "Activity")
                Spacer()
                Text("\(uiState.serverLog.count) entries")
                    .font(.caption2)
                    .foregroundStyle(.dashTextTertiary)
            }

            ActivityLogView(
                entries: uiState.serverLog,
                emptyText: "Server stopped. Choose a port and press Start.",
                tint: .dashViolet
            )
        }
        .glassCard()
    }

    // MARK: - Acciones

    private func toggleServer() {
        if hasServer {
            Task { await uiState.stopServer() }
        } else {
            Task { await uiState.startServer() }
        }
    }

    // MARK: - Estado

    private var statusText: String {
        if isListening { return "Listening" }
        if uiState.serverState.hasPrefix("Failed") { return "Failed" }
        switch uiState.serverState {
        case "Starting", "Setup", "Waiting":
            return "Starting"
        default:
            return "Stopped"
        }
    }

    private var statusColor: Color {
        if isListening { return .dashGreen }
        if uiState.serverState.hasPrefix("Failed") { return .dashRed }
        switch uiState.serverState {
        case "Starting", "Setup", "Waiting":
            return .dashAmber
        default:
            return .dashTextSecondary
        }
    }

    private var shortState: String {
        if isListening { return "Ready" }
        if uiState.serverState.hasPrefix("Failed") { return "Failed" }
        return uiState.serverState
    }

    private var stateTint: Color {
        if isListening { return .dashGreen }
        if uiState.serverState.hasPrefix("Failed") { return .dashRed }
        if shortState == "Starting" { return .dashAmber }
        return .dashTextSecondary
    }
}

private extension QProtocol {
    /// Explicación breve de lo que hace este listener.
    var serverExplanation: String {
        switch self {
        case .quic:
            return "QUIC over UDP: encrypted listener for kping clients; presents the bundled TLS identity."
        case .tcp:
            return "TCP: reliable stream listener for kping clients on the selected port."
        case .udp:
            return "Plain UDP: datagram listener for kping clients on the selected port."
        }
    }
}
