//
//  ModeTabBar.swift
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

/// Pestañas Client / Server con cristal y píldora animada.
struct ModeTabBar: View {
    @Environment(UIState.self) private var uiState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pillNamespace

    var body: some View {
        GlassEffectContainer(spacing: 0) {
            HStack(spacing: 4) {
                ForEach(AppMode.allCases) { appMode in
                    tabButton(appMode)
                }
            }
            .padding(4)
            .glassEffect(.regular, in: Capsule())
        }
        .sensoryFeedback(.selection, trigger: uiState.mode)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mode tabs")
    }

    private func tabButton(_ appMode: AppMode) -> some View {
        let isSelected = uiState.mode == appMode

        return Button {
            guard uiState.mode != appMode else { return }
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.35)) {
                uiState.mode = appMode
            }
            uiState.saveConnectionSettings()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: symbol(for: appMode))
                    .font(.system(size: 14, weight: .semibold))
                Text(appMode.label)
                    .font(.callout.weight(.semibold))
            }
            .foregroundStyle(isSelected ? Color.white : Color.dashTextSecondary)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background {
                if isSelected {
                    Capsule()
                        .fill(DashGradient.accent)
                        .matchedGeometryEffect(id: "selectedTab", in: pillNamespace)
                        .shadow(color: .dashCyan.opacity(0.45), radius: 12)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(appMode.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func symbol(for appMode: AppMode) -> String {
        switch appMode {
        case .client: return "antenna.radiowaves.left.and.right"
        case .server: return "server.rack"
        }
    }
}
