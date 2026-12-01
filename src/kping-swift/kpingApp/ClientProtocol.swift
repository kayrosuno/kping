//
//  ClientProtocol.swift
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

import Foundation

/// Protocolo/modo del cliente: transportes kping + ICMP directo.
nonisolated enum ClientProtocol: String, CaseIterable, Identifiable, Sendable {
    case quic
    case tcp
    case udp
    case icmp

    var id: String { rawValue }

    var label: String {
        switch self {
        case .quic: return "QUIC · UDP"
        case .tcp: return "TCP"
        case .udp: return "UDP"
        case .icmp: return "ICMP"
        }
    }

    var shortLabel: String {
        switch self {
        case .quic: return "QUIC"
        case .tcp: return "TCP"
        case .udp: return "UDP"
        case .icmp: return "ICMP"
        }
    }

    var icon: String {
        switch self {
        case .quic: return "bolt.horizontal.circle"
        case .tcp: return "network"
        case .udp: return "dot.radiowaves.left.and.right"
        case .icmp: return "waveform.path.ecg"
        }
    }

    /// Transporte kping asociado; `nil` para ICMP (no usa servidor kping).
    var transport: QProtocol? {
        switch self {
        case .quic: return .quic
        case .tcp: return .tcp
        case .udp: return .udp
        case .icmp: return nil
        }
    }

    /// ICMP no usa puerto (es ping directo al host).
    var usesPort: Bool { self != .icmp }

    /// Explicación breve de lo que hace este modo.
    var explanation: String {
        switch self {
        case .quic:
            return "QUIC over UDP: encrypted, low-latency pings to a kping server on the selected port."
        case .tcp:
            return "TCP: reliable stream pings to a kping server. Use it when UDP or QUIC is filtered."
        case .udp:
            return "Plain UDP: datagram pings to a kping server. The Go server listens on port + 1 (e.g. 25451)."
        case .icmp:
            return "ICMP echo: pings any host directly; no port or kping server needed."
        }
    }
}
