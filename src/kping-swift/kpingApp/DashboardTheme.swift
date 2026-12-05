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

#if os(macOS)
    import AppKit
#else
    import UIKit
#endif

// MARK: - Paleta adaptativa

private extension Color {
    /// Crea un color que se resuelve según la apariencia activa.
    static func adaptive(light: Color, dark: Color) -> Color {
        #if os(macOS)
            let lightColor = NSColor(light)
            let darkColor = NSColor(dark)
            return Color(
                nsColor: NSColor(name: nil) { appearance in
                    let match = appearance.bestMatch(from: [.darkAqua, .aqua])
                    return match == .darkAqua ? darkColor : lightColor
                }
            )
        #else
            let lightColor = UIColor(light)
            let darkColor = UIColor(dark)
            return Color(
                uiColor: UIColor { traits in
                    traits.userInterfaceStyle == .dark ? darkColor : lightColor
                }
            )
        #endif
    }
}

extension Color {
    // MARK: Fondos

    static let dashBackground = Color.adaptive(
        light: Color(red: 0.95, green: 0.96, blue: 0.99),
        dark: Color(red: 0.015, green: 0.025, blue: 0.07)
    )
    static let dashIndigo = Color.adaptive(
        light: Color(red: 0.90, green: 0.93, blue: 0.99),
        dark: Color(red: 0.06, green: 0.10, blue: 0.26)
    )
    static let dashTeal = Color.adaptive(
        light: Color(red: 0.85, green: 0.96, blue: 0.98),
        dark: Color(red: 0.03, green: 0.30, blue: 0.38)
    )

    // MARK: Acentos

    static let dashCyan = Color.adaptive(
        light: Color(red: 0.00, green: 0.48, blue: 0.64),
        dark: Color(red: 0.30, green: 0.88, blue: 1.00)
    )
    static let dashViolet = Color.adaptive(
        light: Color(red: 0.42, green: 0.22, blue: 0.82),
        dark: Color(red: 0.61, green: 0.42, blue: 1.00)
    )
    static let dashMagenta = Color.adaptive(
        light: Color(red: 0.78, green: 0.14, blue: 0.56),
        dark: Color(red: 1.00, green: 0.42, blue: 0.84)
    )
    static let dashMint = Color.adaptive(
        light: Color(red: 0.02, green: 0.50, blue: 0.38),
        dark: Color(red: 0.36, green: 1.00, blue: 0.75)
    )
    static let dashGreen = Color.adaptive(
        light: Color(red: 0.02, green: 0.52, blue: 0.32),
        dark: Color(red: 0.24, green: 0.86, blue: 0.59)
    )
    static let dashRed = Color.adaptive(
        light: Color(red: 0.78, green: 0.10, blue: 0.24),
        dark: Color(red: 1.00, green: 0.36, blue: 0.48)
    )
    static let dashAmber = Color.adaptive(
        light: Color(red: 0.68, green: 0.42, blue: 0.00),
        dark: Color(red: 1.00, green: 0.78, blue: 0.34)
    )

    // MARK: Texto

    static let dashTextPrimary = Color.adaptive(
        light: Color(red: 0.07, green: 0.09, blue: 0.15),
        dark: Color.white
    )
    static let dashTextSecondary = Color.adaptive(
        light: Color(red: 0.07, green: 0.09, blue: 0.15).opacity(0.55),
        dark: Color.white.opacity(0.5)
    )
    static let dashTextTertiary = Color.adaptive(
        light: Color(red: 0.07, green: 0.09, blue: 0.15).opacity(0.40),
        dark: Color.white.opacity(0.35)
    )

    // MARK: Superficies

    static let dashFieldFill = Color.adaptive(
        light: Color.black.opacity(0.04),
        dark: Color.white.opacity(0.05)
    )
    static let dashHairline = Color.adaptive(
        light: Color.black.opacity(0.10),
        dark: Color.white.opacity(0.10)
    )
    static let dashTileFill = Color.adaptive(
        light: Color.black.opacity(0.035),
        dark: Color.white.opacity(0.04)
    )
    static let dashRowFill = Color.adaptive(
        light: Color.black.opacity(0.025),
        dark: Color.white.opacity(0.025)
    )
    static let dashTrack = Color.adaptive(
        light: Color.black.opacity(0.08),
        dark: Color.white.opacity(0.08)
    )
    static let dashChartGrid = Color.adaptive(
        light: Color.black.opacity(0.07),
        dark: Color.white.opacity(0.06)
    )
    static let dashChartMean = Color.adaptive(
        light: Color.black.opacity(0.22),
        dark: Color.white.opacity(0.22)
    )
    static let dashCardStrokeTop = Color.adaptive(
        light: Color.white.opacity(0.85),
        dark: Color.white.opacity(0.24)
    )
    static let dashCardStrokeBottom = Color.adaptive(
        light: Color.black.opacity(0.06),
        dark: Color.white.opacity(0.04)
    )
    static let dashShadow = Color.adaptive(
        light: Color.black.opacity(0.12),
        dark: Color.black.opacity(0.35)
    )
    static let dashVignette = Color.adaptive(
        light: Color.black.opacity(0.05),
        dark: Color.black.opacity(0.55)
    )
}

/// Permite usar los colores del tema con la sintaxis abreviada en contextos
/// `ShapeStyle` (`foregroundStyle`, `fill`, `strokeBorder`, etc.).
extension ShapeStyle where Self == Color {
    static var dashBackground: Color { .dashBackground }
    static var dashCyan: Color { .dashCyan }
    static var dashViolet: Color { .dashViolet }
    static var dashMagenta: Color { .dashMagenta }
    static var dashMint: Color { .dashMint }
    static var dashGreen: Color { .dashGreen }
    static var dashRed: Color { .dashRed }
    static var dashAmber: Color { .dashAmber }
    static var dashTextPrimary: Color { .dashTextPrimary }
    static var dashTextSecondary: Color { .dashTextSecondary }
    static var dashTextTertiary: Color { .dashTextTertiary }
    static var dashFieldFill: Color { .dashFieldFill }
    static var dashHairline: Color { .dashHairline }
    static var dashTileFill: Color { .dashTileFill }
    static var dashRowFill: Color { .dashRowFill }
    static var dashTrack: Color { .dashTrack }
    static var dashChartGrid: Color { .dashChartGrid }
    static var dashChartMean: Color { .dashChartMean }
    static var dashCardStrokeTop: Color { .dashCardStrokeTop }
    static var dashCardStrokeBottom: Color { .dashCardStrokeBottom }
    static var dashShadow: Color { .dashShadow }
    static var dashVignette: Color { .dashVignette }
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
                            colors: [.dashCardStrokeTop, .dashCardStrokeBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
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
                .foregroundStyle(.dashTextPrimary)
        }
    }
}

// MARK: - Control de apariencia

/// Botón único con efecto liquid glass que recorre Automatic, Light y Dark.
struct AppearanceButton: View {
    @Environment(UIState.self) private var uiState

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) {
                uiState.setAppearance(uiState.appearance.next)
            }
        } label: {
            Image(systemName: uiState.appearance.symbolName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.dashTextPrimary)
                .frame(width: 30, height: 30)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Circle())
        .help("Appearance: \(uiState.appearance.label) — click for \(uiState.appearance.next.label)")
        .accessibilityLabel("Appearance")
        .accessibilityValue(uiState.appearance.label)
        .sensoryFeedback(.selection, trigger: uiState.appearance)
    }
}

// MARK: - Formato

extension Double {
    /// Valor en unidades de RTT (microsegundos) → texto en milisegundos.
    func rttMilliseconds(digits: Int = 1) -> String {
        (self / 1000).fractionDigitsRounded(to: digits)
    }
}
