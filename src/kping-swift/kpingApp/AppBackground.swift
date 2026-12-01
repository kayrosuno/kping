//
//  AppBackground.swift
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

/// Fondo animado con un MeshGradient oscuro cyan/violeta.
struct AppBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            MeshGradient(
                width: 3,
                height: 3,
                points: meshPoints(time: reduceMotion ? 0 : time),
                colors: meshColors,
                background: .dashBackground,
                smoothsColors: true
            )
            .overlay {
                // Brillos de acento.
                ZStack {
                    RadialGradient(
                        colors: [.dashCyan.opacity(0.22), .clear],
                        center: .topLeading,
                        startRadius: 20,
                        endRadius: 520
                    )
                    RadialGradient(
                        colors: [.dashViolet.opacity(0.26), .clear],
                        center: .bottomTrailing,
                        startRadius: 20,
                        endRadius: 620
                    )
                }
                .blendMode(.screen)
            }
            .overlay {
                // Viñeta para dar profundidad y legibilidad.
                RadialGradient(
                    colors: [.clear, .black.opacity(0.55)],
                    center: .center,
                    startRadius: 120,
                    endRadius: 780
                )
            }
            .ignoresSafeArea()
        }
    }

    private var meshColors: [Color] {
        [
            Color(red: 0.02, green: 0.02, blue: 0.09),
            Color(red: 0.05, green: 0.10, blue: 0.34),
            Color(red: 0.17, green: 0.04, blue: 0.36),
            Color(red: 0.02, green: 0.20, blue: 0.33),
            Color(red: 0.10, green: 0.06, blue: 0.42),
            Color(red: 0.36, green: 0.05, blue: 0.44),
            Color(red: 0.01, green: 0.04, blue: 0.15),
            Color(red: 0.03, green: 0.27, blue: 0.38),
            Color(red: 0.21, green: 0.03, blue: 0.32),
        ]
    }

    private func meshPoints(time: TimeInterval) -> [SIMD2<Float>] {
        // Puntos en orden fila a fila: 3x3.
        var points: [SIMD2<Float>] = [
            [0.00, 0.00], [0.50, 0.00], [1.00, 0.00],
            [0.00, 0.50], [0.50, 0.50], [1.00, 0.50],
            [0.00, 1.00], [0.50, 1.00], [1.00, 1.00],
        ]

        let t = Float(time)
        let dx = sin(t * 0.22) * 0.09
        let dy = cos(t * 0.17) * 0.08

        points[1] = [0.50 - dx * 0.6, 0.03]
        points[3] = [0.03, 0.50 - dy * 0.6]
        points[4] = [0.50 + dx, 0.50 + dy]
        points[5] = [0.97, 0.50 + dy * 0.5]
        points[7] = [0.50 + dx * 0.5, 0.97]

        return points
    }
}

//#Preview {
//    AppBackground()
//}
