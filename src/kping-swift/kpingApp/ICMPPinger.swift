//
//  ICMPPinger.swift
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

import Darwin
import Foundation

/// Ping ICMP directo a un host usando sockets de datagrama (sin root).
///
/// Usa `SOCK_DGRAM` + `IPPROTO_ICMP`/`IPPROTO_ICMPV6`, el mismo enfoque que el sample
/// SimplePing de Apple. Funciona dentro del App Sandbox con el entitlement de red de cliente.
nonisolated final class ICMPPinger: @unchecked Sendable {
    var onSample: (@Sendable (Double, String) -> Void)?
    var onLog: (@Sendable (String) -> Void)?
    var onError: (@Sendable (String) -> Void)?
    /// Notifica cada paquete ICMP enviado (secuencia).
    var onPacketSent: (@Sendable (UInt16) -> Void)?
    /// Notifica cada paquete ICMP perdido por timeout (secuencia).
    var onPacketLost: (@Sendable (UInt16) -> Void)?

    private enum PingerError: LocalizedError {
        case resolve(String)
        case socket(Int32)

        var errorDescription: String? {
            switch self {
            case .resolve(let message):
                return "Could not resolve host: \(message)"
            case .socket(let code):
                return "Could not open ICMP socket: \(String(cString: strerror(code)))"
            }
        }
    }

    private let host: String
    private let queue = DispatchQueue(label: "uno.kayros.kping.icmp")
    private var intervalNs: Int
    private var fd: Int32 = -1
    private var readSource: DispatchSourceRead?
    private var timer: DispatchSourceTimer?
    private var running = false
    private var family: Int32 = AF_INET
    private var address = sockaddr_storage()
    private var addressLength: socklen_t = 0
    private let identifier: UInt16 = UInt16(truncatingIfNeeded: getpid())
    private var sequence: UInt16 = 0
    private var pending: [UInt16: UInt64] = [:]

    private static let payloadSize = 56
    private static let timeoutNs: UInt64 = 2_000_000_000
    private static let minimumIntervalNs = 10_000_000

    init(host: String, intervalNs: Int) {
        self.host = host
        self.intervalNs = max(intervalNs, Self.minimumIntervalNs)
    }

    // MARK: - Ciclo de vida

    func start() {
        queue.async { [weak self] in
            guard let self, !self.running else { return }
            do {
                try self.openSocket()
                self.running = true
                self.startReadSource()
                self.startTimer()
                self.sendEcho()
            } catch {
                self.running = false
                if self.fd >= 0 {
                    close(self.fd)
                    self.fd = -1
                }
                self.onError?(error.localizedDescription)
            }
        }
    }

    func stop() {
        // Captura fuerte: mantiene el pinger vivo hasta cerrar el socket.
        queue.async {
            self.stopOnQueue()
        }
    }

    private func stopOnQueue() {
        running = false
        timer?.cancel()
        timer = nil

        if let source = readSource {
            readSource = nil
            fd = -1
            source.cancel()  // El cancel handler cierra el descriptor capturado.
        } else if fd >= 0 {
            close(fd)
            fd = -1
        }

        pending.removeAll()
    }

    func setInterval(_ ns: Int) {
        queue.async { [weak self] in
            guard let self else { return }
            let clamped = max(ns, Self.minimumIntervalNs)
            self.intervalNs = clamped
            self.timer?.schedule(
                deadline: .now() + .nanoseconds(clamped),
                repeating: .nanoseconds(clamped)
            )
        }
    }

    // MARK: - Socket

    private func openSocket() throws {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_DGRAM
        hints.ai_protocol = 0

        var result: UnsafeMutablePointer<addrinfo>?
        let status = getaddrinfo(host, nil, &hints, &result)
        guard status == 0, let first = result else {
            throw PingerError.resolve(String(cString: gai_strerror(status)))
        }
        defer { freeaddrinfo(result) }

        var ipv4: UnsafeMutablePointer<addrinfo>?
        var ipv6: UnsafeMutablePointer<addrinfo>?
        var current: UnsafeMutablePointer<addrinfo>? = first
        while let entry = current {
            if entry.pointee.ai_family == AF_INET, ipv4 == nil {
                ipv4 = entry
            } else if entry.pointee.ai_family == AF_INET6, ipv6 == nil {
                ipv6 = entry
            }
            current = entry.pointee.ai_next
        }

        guard let selected = ipv4 ?? ipv6 else {
            throw PingerError.resolve("no IP address")
        }

        family = selected.pointee.ai_family
        addressLength = selected.pointee.ai_addrlen
        memcpy(&address, selected.pointee.ai_addr, Int(selected.pointee.ai_addrlen))

        let proto: Int32 = family == AF_INET ? IPPROTO_ICMP : IPPROTO_ICMPV6
        let descriptor = socket(family, SOCK_DGRAM, proto)
        guard descriptor >= 0 else {
            throw PingerError.socket(errno)
        }
        fd = descriptor

        let flags = fcntl(fd, F_GETFL, 0)
        _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

        var hop: Int32 = 64
        if family == AF_INET {
            setsockopt(
                fd, IPPROTO_IP, IP_TTL, &hop,
                socklen_t(MemoryLayout<Int32>.size)
            )
        } else {
            setsockopt(
                fd, IPPROTO_IPV6, IPV6_UNICAST_HOPS, &hop,
                socklen_t(MemoryLayout<Int32>.size)
            )
        }
    }

    private func startReadSource() {
        let descriptor = fd
        let source = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: queue)
        source.setEventHandler { [weak self] in
            self?.readReplies()
        }
        source.setCancelHandler {
            close(descriptor)
        }
        readSource = source
        source.resume()
    }

    private func startTimer() {
        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(
            deadline: .now() + .nanoseconds(intervalNs),
            repeating: .nanoseconds(intervalNs)
        )
        source.setEventHandler { [weak self] in
            self?.sendEcho()
        }
        timer = source
        source.resume()
    }

    // MARK: - Envío

    private func sendEcho() {
        guard running, fd >= 0 else { return }
        expireTimeouts()

        sequence &+= 1
        let seq = sequence
        let packet = makePacket(sequence: seq)

        let sent: Int = packet.withUnsafeBytes { raw in
            var addr = address
            return withUnsafePointer(to: &addr) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { socketAddress in
                    sendto(
                        fd, raw.baseAddress, raw.count, 0,
                        socketAddress, addressLength
                    )
                }
            }
        }

        guard sent >= 0 else {
            let code = errno
            onLog?("ICMP send error: \(String(cString: strerror(code)))")
            return
        }

        pending[seq] = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        onPacketSent?(seq)
    }

    private func expireTimeouts() {
        let now = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        let expired = pending
            .filter { now &- $0.value > Self.timeoutNs }
            .map(\.key)

        for seq in expired {
            pending.removeValue(forKey: seq)
            onLog?("Request timeout for icmp_seq \(seq)")
            onPacketLost?(seq)
        }
    }

    private func makePacket(sequence: UInt16) -> [UInt8] {
        var packet = [UInt8](repeating: 0, count: 8 + Self.payloadSize)
        packet[0] = family == AF_INET ? 8 : 128  // Echo request / ICMPv6 echo request
        packet[1] = 0

        withUnsafeBytes(of: identifier.bigEndian) {
            packet.replaceSubrange(4..<6, with: $0)
        }
        withUnsafeBytes(of: sequence.bigEndian) {
            packet.replaceSubrange(6..<8, with: $0)
        }

        for index in 0..<Self.payloadSize {
            packet[8 + index] = UInt8(truncatingIfNeeded: index)
        }

        if family == AF_INET {
            let checksum = Self.checksum(packet).bigEndian
            withUnsafeBytes(of: checksum) {
                packet.replaceSubrange(2..<4, with: $0)
            }
        }

        return packet
    }

    private static func checksum(_ bytes: [UInt8]) -> UInt16 {
        var sum: UInt32 = 0
        var index = 0

        while index + 1 < bytes.count {
            sum += (UInt32(bytes[index]) << 8) | UInt32(bytes[index + 1])
            index += 2
        }
        if index < bytes.count {
            sum += UInt32(bytes[index]) << 8
        }
        while (sum >> 16) != 0 {
            sum = (sum & 0xffff) + (sum >> 16)
        }

        return ~UInt16(sum & 0xffff)
    }

    // MARK: - Recepción

    private func readReplies() {
        guard running, fd >= 0 else { return }
        var buffer = [UInt8](repeating: 0, count: 2048)

        while true {
            var addr = sockaddr_storage()
            var addrLength = socklen_t(MemoryLayout<sockaddr_storage>.size)

            let received: Int = buffer.withUnsafeMutableBytes { raw in
                withUnsafeMutablePointer(to: &addr) { pointer in
                    pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                        socketAddress in
                        recvfrom(
                            fd, raw.baseAddress, raw.count, 0,
                            socketAddress, &addrLength
                        )
                    }
                }
            }

            if received < 0 {
                let code = errno
                if code == EAGAIN || code == EWOULDBLOCK {
                    break
                }
                return
            }
            guard received > 0 else { break }

            handleReply(Array(buffer[0..<received]))
        }
    }

    private func handleReply(_ data: [UInt8]) {
        var icmpOffset = 0

        if family == AF_INET {
            // En IPv4 el datagrama incluye la cabecera IP; saltarla.
            guard data.count >= 20,
                  (data[0] >> 4) == 4,
                  data[9] == UInt8(IPPROTO_ICMP)
            else { return }
            icmpOffset = Int(data[0] & 0x0F) * 4
        }

        guard data.count >= icmpOffset + 8 else { return }

        let type = data[icmpOffset]
        let expectedType: UInt8 = family == AF_INET ? 0 : 129
        guard type == expectedType, data[icmpOffset + 1] == 0 else { return }

        let seq = (UInt16(data[icmpOffset + 6]) << 8)
            | UInt16(data[icmpOffset + 7])
        guard let sent = pending.removeValue(forKey: seq) else { return }

        let now = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        let rttMicros = Double(now &- sent) / 1000.0
        let milliseconds = rttMicros / 1000.0
        let message = String(
            format: "ICMP reply: seq=%d time=%.1f ms", Int(seq), milliseconds
        )
        onSample?(rttMicros, message)
    }
}
