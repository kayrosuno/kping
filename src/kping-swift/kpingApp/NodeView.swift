//
//  NodeView.swift
//  kping-gui
//
//  Created by Alejandro Garcia on 31/1/24.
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

/// Dashboard principal con pestañas Client / Server.
struct NodeView: View {
    @Environment(UIState.self) private var uiState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 20) {
                ModeTabBar()

                Group {
                    if uiState.mode == .server {
                        ServerPanelView()
                    } else {
                        ClientPanelView()
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
            .padding(20)
            .frame(maxWidth: 1120)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.35), value: uiState.mode)
    }
}

//#Preview {
//    NodeView().environment(UIState.shared)
//}
