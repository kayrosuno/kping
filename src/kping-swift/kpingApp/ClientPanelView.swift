//
//  ClientPanelView.swift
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

/// Panel completo del modo cliente: conexión, métricas, gráfica y registro.
struct ClientPanelView: View {
    @Environment(UIState.self) private var uiState
    @State private var showRecentHosts = false
    @State private var hostError = false

    private var isRunning: Bool { uiState.runPing }

    private var minMs: Double { uiState.clusterRunning.minRTTns / 1000 }
    private var medMs: Double { uiState.clusterRunning.medRTTns / 1000 }
    private var maxMs: Double { uiState.clusterRunning.maxRTTns / 1000 }
    private var pointCount: Int { uiState.clusterRunning.kpingDataChart.count }
    /// Hay datos de la última sesión aunque el cliente esté detenido.
    private var hasData: Bool { uiState.clusterRunning.totalSamples > 0 }
    /// Total de mensajes/paquetes enviados en la sesión actual.
    private var totalSent: Int64 { uiState.clusterRunning.totalSent }
    /// Total de mensajes/paquetes perdidos por timeout en la sesión actual.
    private var totalLost: Int64 { uiState.clusterRunning.totalLost }
    /// Porcentaje de pérdida sobre los mensajes enviados.
    private var lossPercent: Double { uiState.clusterRunning.packetLossPercent }
    /// ¿Hay datos de envío para mostrar?
    private var hasLossData: Bool { totalSent > 0 }

    private var lossColor: Color {
        if !hasLossData { return .dashTextSecondary }
        if lossPercent == 0 { return .dashGreen }
        if lossPercent < 10 { return .dashAmber }
        return .dashRed
    }

    private var lastMs: Double { uiState.clusterRunning.actualRTTns / 1000 }
    private var hasLast: Bool {
        uiState.clusterRunning.totalSamples > 0
            && uiState.clusterRunning.actualRTTns > 0
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                header
                connectionCard(uiState: uiState)
                heroCard
                chartCard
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
                Text("Client")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(DashGradient.accentHorizontal)

                Text("Measure round-trip time over QUIC, TCP, UDP or ICMP")
                    .font(.subheadline)
                    .foregroundStyle(.dashTextSecondary)
            }

            Spacer()

            StatusPill(
                text: statusText,
                color: statusColor,
                icon: "circle.fill",
                isActive: isRunning
            )
        }
    }

    // MARK: - Tarjeta de conexión

    private func connectionCard(uiState state: UIState) -> some View {
        @Bindable var uiState = state
        return VStack(alignment: .leading, spacing: 14) {
            CardTitle(icon: "point.3.connected.trianglepath.dotted", title: "Connection")

            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .foregroundStyle(.dashTextTertiary)

                    TextField("IP or hostname", text: $uiState.host)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
#if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
#endif
                        .onChange(of: uiState.host) { _, _ in
                            hostError = false
                        }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(.dashFieldFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(
                            hostError ? Color.dashRed.opacity(0.8) : .dashHairline,
                            lineWidth: 1
                        )
                )

                Button {
                    showRecentHosts = true
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.callout.weight(.semibold))
                }
                .buttonStyle(.glass)
                .popover(isPresented: $showRecentHosts) {
                    RecentHostsView { host in
                        uiState.host = host
                        showRecentHosts = false
                    }
                }
                .accessibilityLabel("Recent hosts")
            }

            if hostError {
                Text("Enter an IP or hostname to start")
                    .font(.caption)
                    .foregroundStyle(Color.dashRed)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    if uiState.clientProtocol.usesPort {
                        portField(uiState: uiState)
                    }
                    intervalPicker(uiState: uiState)
                    protocolPicker(uiState: uiState)
                    Spacer(minLength: 8)
                    actionButtons
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        if uiState.clientProtocol.usesPort {
                            portField(uiState: uiState)
                        }
                        intervalPicker(uiState: uiState)
                        protocolPicker(uiState: uiState)
                    }
                    actionButtons
                }
            }

            ProtocolNote(
                text: uiState.clientProtocol.explanation,
                tint: .dashCyan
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

            TextField("Port", value: $uiState.clientPort, format: .number)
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
                .onChange(of: uiState.clientPort) { _, _ in
                    uiState.saveConnectionSettings()
                }
        }
    }

    private func intervalPicker(uiState state: UIState) -> some View {
        @Bindable var uiState = state
        return HStack(spacing: 6) {
            Text("Interval")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.dashTextSecondary)

            Picker("Interval", selection: $uiState.clientIntervalns) {
                Text("5 s").tag(5_000_000_000)
                Text("2 s").tag(2_000_000_000)
                Text("1 s").tag(1_000_000_000)
                Text("500 ms").tag(500_000_000)
                Text("250 ms").tag(250_000_000)
                Text("100 ms").tag(100_000_000)
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            .onChange(of: uiState.clientIntervalns) { _, newValue in
                uiState.updateClientInterval(newValue)
            }
        }
    }

    private func protocolPicker(uiState state: UIState) -> some View {
        Menu {
            ForEach(ClientProtocol.allCases) { proto in
                Button {
                    state.clientProtocol = proto
                    state.clusterRunning.kpingProtocol = proto.shortLabel
                    state.saveConnectionSettings()
                } label: {
                    Label(proto.label, systemImage: proto.icon)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: state.clientProtocol.icon)
                Text(state.clientProtocol.label)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8, weight: .bold))
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(Color.dashCyan)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.dashCyan.opacity(0.12)))
            .overlay(Capsule().strokeBorder(Color.dashCyan.opacity(0.25), lineWidth: 1))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(isRunning)
    }

    private var actionButtons: some View {
        HStack(spacing: 10) {
            Button {
                toggleClient()
            } label: {
                Label(
                    isRunning ? "Stop" : "Start",
                    systemImage: isRunning ? "stop.fill" : "play.fill"
                )
                .font(.callout.weight(.semibold))
                .frame(minWidth: 76)
            }
            .buttonStyle(.glassProminent)
            .tint(isRunning ? Color.dashRed : Color.dashGreen)
            .sensoryFeedback(isRunning ? .stop : .start, trigger: isRunning)

            Button {
                uiState.clearClient()
            } label: {
                Label("Clear", systemImage: "trash")
                    .font(.callout.weight(.semibold))
            }
            .buttonStyle(.glass)
        }
    }

    // MARK: - Héroe RTT

    private var heroCard: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 28) {
                RTTGaugeView(
                    valueMs: medMs,
                    maxMs: maxMs,
                    showsValue: hasData
                )

                VStack(alignment: .leading, spacing: 10) {
                    heroText
                    statGrid
                }
            }

            VStack(spacing: 18) {
                RTTGaugeView(
                    valueMs: medMs,
                    maxMs: maxMs,
                    showsValue: hasData
                )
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
            Text(heroTitle)
                .font(.headline)
                .foregroundStyle(.dashTextPrimary)

            Text(heroSubtitle)
                .font(.subheadline)
                .foregroundStyle(.dashTextSecondary)
        }
    }

    private var heroTitle: String {
        if isRunning { return "Average round-trip" }
        if hasData { return "Last session average" }
        return "Ready to ping"
    }

    private var heroSubtitle: String {
        if isRunning || hasData {
            return "\(uiState.clientProtocol.shortLabel) · \(uiState.clusterRunning.estadoCluster) · \(endpointText)"
        }
        return "Enter a host and press Start"
    }

    private var statGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 118), spacing: 10)],
            spacing: 10
        ) {
            StatTile(
                icon: "arrow.down.right",
                title: "Min",
                value: hasData ? minMs.fractionDigitsRounded(to: 1) : "—",
                unit: "ms",
                tint: .dashCyan
            )
            StatTile(
                icon: "equal",
                title: "Med",
                value: hasData ? medMs.fractionDigitsRounded(to: 1) : "—",
                unit: "ms",
                tint: .dashViolet
            )
            StatTile(
                icon: "arrow.up.right",
                title: "Max",
                value: hasData ? maxMs.fractionDigitsRounded(to: 1) : "—",
                unit: "ms",
                tint: .dashMagenta
            )
            StatTile(
                icon: "clock.arrow.circlepath",
                title: "Last",
                value: hasData && hasLast
                    ? lastMs.fractionDigitsRounded(to: 1)
                    : "—",
                unit: "ms",
                tint: .dashAmber
            )
            StatTile(
                icon: "paperplane.fill",
                title: "Sent",
                value: "\(totalSent)",
                tint: .dashMint
            )
            StatTile(
                icon: "exclamationmark.triangle",
                title: "Lost",
                value: "\(totalLost)",
                tint: .dashRed
            )
            StatTile(
                icon: "percent",
                title: "Loss",
                value: hasLossData ? lossPercent.fractionDigitsRounded(to: 1) : "—",
                unit: "%",
                tint: lossColor
            )
        }
    }

    // MARK: - Gráfica

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CardTitle(icon: "chart.xyaxis.line", title: "RTT trend")
                Spacer()
                Text("last 80")
                    .font(.caption2)
                    .foregroundStyle(.dashTextTertiary)
            }

            if pointCount == 0 {
                VStack(spacing: 8) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.dashTextTertiary.opacity(0.7))
                    Text("No data yet")
                        .font(.callout)
                        .foregroundStyle(.dashTextTertiary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 190)
            } else {
                RTTChartView(
                    points: uiState.clusterRunning.kpingDataChart
                )
                .clipShape(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
            }
        }
        .glassCard()
    }

    // MARK: - Registro

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CardTitle(icon: "text.alignleft", title: "Activity")
                Spacer()
                Text("\(uiState.clusterRunning.kpingDataString.count) entries")
                    .font(.caption2)
                    .foregroundStyle(.dashTextTertiary)
            }

            ActivityLogView(
                entries: uiState.clusterRunning.kpingDataString,
                emptyText: "No pings yet. Enter a host and press Start.",
                tint: .dashCyan
            )
        }
        .glassCard()
    }

    // MARK: - Acciones

    private func toggleClient() {
        if isRunning {
            uiState.stopClient()
            return
        }

        let trimmed = uiState.host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            withAnimation(.snappy) { hostError = true }
            return
        }

        hostError = false
        Task { await uiState.startClient() }
    }

    // MARK: - Estado

    private var endpointText: String {
        uiState.clientProtocol.usesPort
            ? "\(uiState.host):\(uiState.clientPort)"
            : uiState.host
    }

    private var statusText: String {
        if isRunning {
            switch uiState.clusterRunning.estadoCluster {
            case "Online": return "Online"
            case "Waiting": return "Waiting"
            case "Error": return "Error"
            default: return "Connecting"
            }
        }
        if uiState.clusterRunning.estadoCluster == "Error" { return "Error" }
        return uiState.host.isEmpty ? "Idle" : "Ready"
    }

    private var statusColor: Color {
        if isRunning {
            switch uiState.clusterRunning.estadoCluster {
            case "Online": return .dashGreen
            case "Error": return .dashRed
            case "Waiting": return .dashAmber
            default: return .dashCyan
            }
        }
        if uiState.clusterRunning.estadoCluster == "Error" { return .dashRed }
        return uiState.host.isEmpty ? .dashTextSecondary : .dashCyan
    }
}
