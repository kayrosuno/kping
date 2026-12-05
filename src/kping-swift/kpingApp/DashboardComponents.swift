//
//  DashboardComponents.swift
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

import Charts
import SwiftUI

// MARK: - Tile de métrica

struct StatTile: View {
    let icon: String
    let title: String
    let value: String
    var unit: String? = nil
    var tint: Color = .dashCyan

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                Text(title.uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.dashTextSecondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(.title2, design: .rounded, weight: .semibold))
                    .foregroundStyle(.dashTextPrimary)
                    .contentTransition(.numericText())
                if let unit {
                    Text(unit)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.dashTextTertiary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.dashTileFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.dashHairline, lineWidth: 1)
        )
    }
}

// MARK: - Medidor RTT circular

struct RTTGaugeView: View {
    let valueMs: Double
    let maxMs: Double
    /// Muestra el valor también con el cliente detenido si hay datos.
    let showsValue: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let fraction = maxMs > 0 ? min(max(valueMs / maxMs, 0), 1) : 0

        ZStack {
            Circle()
                .stroke(.dashTrack, lineWidth: 14)

            Circle()
                .trim(from: 0, to: showsValue ? max(fraction, 0.004) : 0)
                .stroke(
                    DashGradient.rttRing,
                    style: StrokeStyle(lineWidth: 14, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: .dashCyan.opacity(0.45), radius: 12)
                .animation(reduceMotion ? nil : .smooth(duration: 0.15), value: valueMs)

            VStack(spacing: 2) {
                Text(showsValue && valueMs > 0 ? valueMs.fractionDigitsRounded(to: 1) : "—")
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                    .foregroundStyle(.dashTextPrimary)
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)

                Text("ms")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.dashTextTertiary)

                if showsValue {
                    Text("AVG")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(DashGradient.accent)
                }
            }
            .padding(.horizontal, 24)
        }
        .frame(width: 176, height: 176)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Average RTT")
        .accessibilityValue(
            showsValue && valueMs > 0
                ? "\(valueMs.fractionDigitsRounded(to: 1)) milliseconds"
                : "idle"
        )
    }
}

// MARK: - Gráfica de RTT

struct RTTChartView: View {
    let points: [RTTData]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let windowSize = 80

    private var visible: [RTTData] {
        // Más reciente primero: la última muestra queda a la izquierda.
        Array(points.suffix(Self.windowSize).reversed())
    }

    private var visibleRTTMs: [Double] {
        visible.map { $0.rtt / 1000 }
    }

    private var visibleMeanMs: Double {
        let values = visibleRTTMs
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    private var yDomain: ClosedRange<Double> {
        let values = visibleRTTMs
        guard let minValue = values.min(), let maxValue = values.max() else {
            return 0...1
        }

        let span = max(maxValue - minValue, 0.1)
        let padding = max(span * 0.15, 0.05)
        let lower = max(0, minValue - padding)
        let upper = max(maxValue + padding, lower + 0.1)
        return lower...upper
    }

    var body: some View {
        Chart {
            ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                AreaMark(
                    x: .value("Ping", index),
                    yStart: .value("ms", yDomain.lowerBound),
                    yEnd: .value("ms", item.rtt / 1000)
                )
                .foregroundStyle(DashGradient.area)
                .interpolationMethod(.catmullRom)

                LineMark(
                    x: .value("Ping", index),
                    y: .value("ms", item.rtt / 1000)
                )
                .foregroundStyle(DashGradient.accentHorizontal)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .interpolationMethod(.catmullRom)
            }

            if visibleMeanMs > 0 {
                RuleMark(y: .value("Mean", visibleMeanMs))
                    .foregroundStyle(.dashChartMean)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .chartXScale(domain: 0...(Self.windowSize - 1))
        .chartYScale(domain: yDomain)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                    .foregroundStyle(.dashChartGrid)
                AxisValueLabel()
                    .foregroundStyle(.dashTextTertiary)
                    .font(.caption2)
            }
        }
        .frame(height: 190)
        .clipped()
        .animation(reduceMotion ? nil : .smooth(duration: 0.15), value: visible.count)
        .accessibilityLabel("RTT chart")
    }
}

// MARK: - Registro de actividad

struct ActivityLogView: View {
    let entries: [RTTData]
    var emptyText: String = "No activity yet"
    var tint: Color = .dashCyan

    private var visible: [RTTData] {
        Array(entries.suffix(120))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if visible.isEmpty {
                    Text(emptyText)
                        .font(.callout)
                        .foregroundStyle(.dashTextTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 30)
                } else {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(visible) { entry in
                            HStack(alignment: .top, spacing: 10) {
                                Text(timeString(entry.timeReceived))
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(tint.opacity(0.75))
                                    .frame(width: 74, alignment: .leading)

                                Text(entry.string)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(.dashTextPrimary)
                                    .textSelection(.enabled)

                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 5)
                            .padding(.horizontal, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(entry.id % 2 == 0 ? Color.dashRowFill : Color.clear)
                            )
                            .id(entry.id)
                        }
                    }
                }
            }
            .frame(minHeight: 170, maxHeight: 250)
            .onChange(of: visible.count) { _, _ in
                guard let last = visible.last else { return }
                withAnimation(.smooth(duration: 0.12)) {
                    proxy.scrollTo(last.id, anchor: .bottom)
                }
            }
        }
    }

    private static let timeStyle = Date.FormatStyle(
        date: .omitted,
        time: .standard
    )

    private func timeString(_ microseconds: Double) -> String {
        let date = Date(timeIntervalSince1970: microseconds / 1_000_000)
        return date.formatted(Self.timeStyle)
    }
}

// MARK: - Hosts recientes

struct RecentHostsView: View {
    @Environment(UIState.self) private var uiState
    var onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Recent hosts").font(.headline)
            if uiState.recentHosts.isEmpty {
                Text("No recent hosts")
                    .foregroundColor(.secondary)
            } else {
                List {
                    ForEach(uiState.recentHosts, id: \.self) { host in
                        HStack {
                            Button(host) {
                                onSelect(host)
                            }
                            .buttonStyle(.plain)
                            Spacer()
                            Button {
                                uiState.removeRecentHost(host)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .onDelete { offsets in
                        uiState.removeRecentHosts(at: offsets)
                    }
                }
                .frame(minHeight: 160)
            }
        }
        .padding()
        .frame(minWidth: 240, minHeight: 200)
    }
}

// MARK: - Nota explicativa de protocolo

struct ProtocolNote: View {
    let text: String
    var tint: Color = .dashCyan

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "info.circle.fill")
                .font(.caption2)
                .foregroundStyle(tint)

            Text(text)
                .font(.caption2)
                .foregroundStyle(.dashTextTertiary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .accessibilityLabel(text)
    }
}

// MARK: - Radar de escucha del servidor

struct RadarPulseView: View {
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(
            .animation(
                minimumInterval: 1.0 / 30.0,
                paused: !active || reduceMotion
            )
        ) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate

            ZStack {
                ForEach(0..<3, id: \.self) { index in
                    let phase = (time + Double(index) / 3)
                        .truncatingRemainder(dividingBy: 1)

                    Circle()
                        .stroke(DashGradient.accent, lineWidth: 1.5)
                        .scaleEffect(0.55 + phase * 0.8)
                        .opacity(active ? (1 - phase) * 0.45 : 0.10)
                }

                Circle()
                    .fill(.dashTileFill)
                    .frame(width: 100, height: 100)

                Circle()
                    .stroke(.dashHairline, lineWidth: 1)
                    .frame(width: 100, height: 100)

                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(DashGradient.accent)
                    .symbolEffect(
                        .variableColor.iterative,
                        isActive: active && !reduceMotion
                    )
            }
            .frame(width: 180, height: 180)
        }
        .accessibilityHidden(true)
    }
}
