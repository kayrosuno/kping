//
//  QProtocol.swift
//  kping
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

/// Protocolos de transporte soportados por kping.
nonisolated enum QProtocol: String, CaseIterable, Identifiable, Sendable {
    /// QUIC sobre UDP (stream bidireccional, ALPN "kayros.uno").
    case quic
    /// TCP plano.
    case tcp
    /// UDP plano (datagramas).
    case udp

    var id: String { rawValue }

    var label: String {
        switch self {
        case .quic: return "QUIC · UDP"
        case .tcp: return "TCP"
        case .udp: return "UDP"
        }
    }

    var shortLabel: String {
        switch self {
        case .quic: return "QUIC"
        case .tcp: return "TCP"
        case .udp: return "UDP"
        }
    }

    var icon: String {
        switch self {
        case .quic: return "bolt.horizontal.circle"
        case .tcp: return "network"
        case .udp: return "dot.radiowaves.left.and.right"
        }
    }

    /// UDP plano conserva los límites de datagrama; QUIC y TCP son streams.
    var isDatagram: Bool { self == .udp }
}
