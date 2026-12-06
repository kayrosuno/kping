//
//  RootView.swift
//  kping-gui
//
//  Created by Alejandro Garcia on 28/1/24.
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

struct RootView: View {
    @Environment(UIState.self) private var UISTATE

    var body: some View {
        @Bindable var uiState: UIState = UISTATE

        #if os(iOS)
            NavigationStack(path: $uiState.path) {
                SideBarView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .sheet(isPresented: $uiState.showAboutView) { AboutView() }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    ModeTabBar()
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    AppearanceButton()
                    Button(
                        action: {
                            uiState.showAboutView = true
                        },
                        label: { Image(systemName: "info.circle") }
                    )
                    .accessibilityLabel("About")
                }
            }
        #else
            NavigationSplitView {
                SideBarView()
            } detail: {
                NavigationStack(path: $uiState.path) {
                    NodeView()
                }
            }
            .sheet(isPresented: $uiState.showAboutView) { AboutView() }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    ModeTabBar()
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    AppearanceButton()
                    Button(
                        action: {
                            uiState.showAboutView = true
                        },
                        label: { Image(systemName: "info.circle") }
                    )
                    .accessibilityLabel("About")
                    .help("About")
                }
            }
            .navigationTitle(KPingState.Program + " " + KPingState.Version)
        #endif
    }
}

//#Preview {
//    RootView().environment(UIState.shared)
//}
