//
//  DashboardTheme.swift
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

// MARK: - Paleta del dashboard

extension Color {
    static let dashBackground = Color(red: 0.015, green: 0.025, blue: 0.07)
    static let dashIndigo = Color(red: 0.06, green: 0.10, blue: 0.26)
    static let dashTeal = Color(red: 0.03, green: 0.30, blue: 0.38)
    static let dashCyan = Color(red: 0.30, green: 0.88, blue: 1.00)
    static let dashViolet = Color(red: 0.61, green: 0.42, blue: 1.00)
    static let dashMagenta = Color(red: 1.00, green: 0.42, blue: 0.84)
    static let dashMint = Color(red: 0.36, green: 1.00, blue: 0.75)
    static let dashGreen = Color(red: 0.24, green: 0.86, blue: 0.59)
    static let dashRed = Color(red: 1.00, green: 0.36, blue: 0.48)
    static let dashAmber = Color(red: 1.00, green: 0.78, blue: 0.34)
}

enum DashGradient {
    static let accent = LinearGradient(
        colors: [.dashCyan, .dashViolet],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let accentHorizontal = LinearGradient(
        colors: [.dashCyan, .dashViolet, .dashMagenta],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let rttRing = AngularGradient(
        colors: [.dashCyan, .dashViolet, .dashMagenta, .dashCyan],
        center: .center,
        startAngle: .degrees(-90),
        endAngle: .degrees(270)
    )

    static let area = LinearGradient(
        colors: [.dashCyan.opacity(0.45), .dashViolet.opacity(0.10), .clear],
        startPoint: .top,
        endPoint: .bottom
    )
}

// MARK: - Tarjeta de cristal

struct GlassCard: ViewModifier {
    var cornerRadius: CGFloat = 24
    var padding: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .glassEffect(
                .regular,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.24), .white.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.35), radius: 18, y: 10)
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 24, padding: CGFloat = 20) -> some View {
        modifier(GlassCard(cornerRadius: cornerRadius, padding: padding))
    }
}

// MARK: - Píldora de estado

struct StatusPill: View {
    let text: String
    let color: Color
    var icon: String = "circle.fill"
    var isActive: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
                .symbolEffect(
                    .pulse,
                    options: .repeating,
                    isActive: isActive && !reduceMotion
                )
            Text(text)
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(color.opacity(0.14)))
        .overlay(Capsule().strokeBorder(color.opacity(0.35), lineWidth: 1))
    }
}

// MARK: - Cabecera de tarjeta

struct CardTitle: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(DashGradient.accent)
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Formato

extension Double {
    /// Valor en unidades de RTT (microsegundos) → texto en milisegundos.
    func rttMilliseconds(digits: Int = 1) -> String {
        (self / 1000).fractionDigitsRounded(to: digits)
    }
}
