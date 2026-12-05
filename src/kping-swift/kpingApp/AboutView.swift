//
//  AboutView.swift
//  qping-gui
//
//  Created by Alejandro Garcia on 28/1/24.
//
//
// Copyright © 2023-2024 Alejandro Garcia <iacobus75@gmail.com>  <alejandro@kayros.uno>
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//    http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.


import SwiftUI

struct AboutView: View {
    @Environment(UIState.self) private var kpingAppData

    private let websiteURL = URL(string: "https://kayros.uno")!

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    aboutText
                    featureList
                    websiteLink
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()

            Button("OK") {
                kpingAppData.showAboutView = false
            }
            .keyboardShortcut(.defaultAction)
            .tint(.accentColor)
            .padding(16)
        }
        #if os(macOS)
            .frame(
                minWidth: 460,
                idealWidth: 520,
                maxWidth: 560,
                minHeight: 420,
                idealHeight: 520
            )
        #endif
    }

    // MARK: - Cabecera

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            Image("kping")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 88, height: 88)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(KPingState.Program)
                    .font(.largeTitle.weight(.bold))

                Text("Version \(KPingState.Version)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text("Alejandro Garcia · 2024–2026")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Descripción

    private var aboutText: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("A cross-platform ping utility for measuring network round-trip time over modern protocols.")
                .font(.headline)

            Text("""
                KPing measures latency and connection quality using QUIC, TCP, UDP and ICMP. \
                It can run as a client that sends pings to a host, or as a server that listens \
                for incoming probes, making it useful for testing connectivity end to end.
                """)

            Text("""
                The dashboard shows live round-trip time, a rolling RTT chart and an activity log, \
                so you can quickly spot latency spikes, packet loss or unstable links. Hosts, \
                ports, protocols and intervals are configurable and remembered between sessions.
                """)

            Text("""
                The same core is available in Go and Swift. The Swift app targets macOS and iOS, \
                which makes it convenient for validating low-latency 5G networks from a phone as \
                well as from a desktop.
                """)
        }
        .font(.body)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Características

    private var featureList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Client and server modes", systemImage: "arrow.left.arrow.right")
            Label("QUIC, TCP, UDP and ICMP protocols", systemImage: "network")
            Label("Round-trip time, live chart and logs", systemImage: "chart.xyaxis.line")
            Label("Available on macOS and iOS, including 5G testing", systemImage: "iphone.and.arrow.forward")
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    // MARK: - Enlace

    private var websiteLink: some View {
        Link(destination: websiteURL) {
            Label("More information at kayros.uno", systemImage: "arrow.up.right")
                .font(.callout.weight(.semibold))
        }
    }
}

#Preview {
     AboutView()
        .environment(UIState.shared)
}
