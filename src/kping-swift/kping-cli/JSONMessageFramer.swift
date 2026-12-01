//
//  JSONMessageFramer.swift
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

/// Extrae objetos JSON completos de un flujo de bytes.
///
/// El protocolo kping envía un objeto JSON por mensaje, sin prefijo de longitud ni
/// delimitador (compatible con la implementación Go). En streams (QUIC/TCP) un `receive`
/// puede entregar un objeto partido o varios unidos; este framer acumula y devuelve cada
/// objeto completo. En UDP cada datagrama contiene un objeto y también funciona.
nonisolated final class JSONMessageFramer: @unchecked Sendable {
    private var buffer = Data()
    private let lock = NSLock()
    private let maxBufferSize = 1_048_576  // 1 MB de seguridad

    /// Descarta los bytes pendientes.
    func reset() {
        lock.lock()
        buffer.removeAll(keepingCapacity: true)
        lock.unlock()
    }

    /// Añade bytes y devuelve los objetos JSON completos encontrados.
    func append(_ data: Data) -> [Data] {
        lock.lock()
        defer { lock.unlock() }

        buffer.append(data)

        if buffer.count > maxBufferSize {
            buffer.removeAll(keepingCapacity: true)
            return []
        }

        var messages: [Data] = []
        while let range = nextObjectRange() {
            messages.append(buffer.subdata(in: range))
            buffer.removeSubrange(0..<range.upperBound)
        }
        return messages
    }

    /// Busca el siguiente objeto JSON balanceado `{ ... }`, respetando cadenas y escapes.
    private func nextObjectRange() -> Range<Int>? {
        let bytes = [UInt8](buffer)

        guard let start = bytes.firstIndex(of: UInt8(ascii: "{")) else {
            // No hay inicio de objeto: descartar ruido/espacios.
            buffer.removeAll(keepingCapacity: true)
            return nil
        }

        var depth = 0
        var inString = false
        var escaped = false

        for index in start..<bytes.count {
            let byte = bytes[index]

            if inString {
                if escaped {
                    escaped = false
                } else if byte == UInt8(ascii: "\\") {
                    escaped = true
                } else if byte == UInt8(ascii: "\"") {
                    inString = false
                }
                continue
            }

            switch byte {
            case UInt8(ascii: "\""):
                inString = true
            case UInt8(ascii: "{"):
                depth += 1
            case UInt8(ascii: "}"):
                depth -= 1
                if depth == 0 {
                    return start..<(index + 1)
                }
            default:
                break
            }
        }

        // Objeto incompleto: conservar desde el inicio del objeto, descartar lo anterior.
        if start > 0 {
            buffer.removeSubrange(0..<start)
        }
        return nil
    }
}
