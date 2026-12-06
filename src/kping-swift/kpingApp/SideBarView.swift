//
//  SideBarView.swift
//  kping-gui
//
//  Created by Alejandro Garcia on 28/1/24.
//
//  Copyright © 2023-2024 Alejandro Garcia <iacobus75@gmail.com>  <alejandro@kayros.uno>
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

struct SideBarView: View {
    @Environment(UIState.self) private var uiState

    var body: some View {
        #if os(iOS)
        GeometryReader { proxy in
            let isLandscape = proxy.size.width > proxy.size.height
                && proxy.size.width >= 640
            if isLandscape {
                landscapeLayout
            } else {
                portraitLayout
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #else
        portraitLayout
        #endif
    }

    // MARK: - Cabecera (logo + version)
    private var headerBlock: some View {
        VStack(alignment: .center) {
            Image("kping").padding(
                EdgeInsets(
                    top: 5.0,
                    leading: 5.0,
                    bottom: 5.0,
                    trailing: 5.0
                )
            )
            Text("\(KPingState.Program) \(KPingState.Version)").padding(
                EdgeInsets(
                    top: 0.0,
                    leading: 0.0,
                    bottom: 10.0,
                    trailing: 0.0
                )
            )
        }
    }

    #if os(iOS)
    // MARK: - Botones de accion (iOS)
    @ViewBuilder
    private var actionButtons: some View {
        AppearanceButton()

        Button {
            uiState.showAboutView = true
        } label: {
            Label("About", systemImage: "info.circle")
                .font(.title2.weight(.semibold))
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 24)
        .background(Capsule().fill(.dashFieldFill))
        .overlay(Capsule().strokeBorder(.dashHairline, lineWidth: 1))

        NavigationLink {
            NodeView()
        } label: {
            Label("Server", systemImage: "server.rack")
                .font(.title2.weight(.semibold))
        }
        .simultaneousGesture(TapGesture().onEnded {
            uiState.mode = .server
        })
        .padding(.vertical, 14)
        .padding(.horizontal, 24)
        .background(Capsule().fill(.dashFieldFill))
        .overlay(Capsule().strokeBorder(.dashHairline, lineWidth: 1))

        NavigationLink {
            NodeView()
        } label: {
            Label("Client", systemImage: "antenna.radiowaves.left.and.right")
                .font(.title2.weight(.semibold))
        }
        .simultaneousGesture(TapGesture().onEnded {
            uiState.mode = .client
        })
        .padding(.vertical, 14)
        .padding(.horizontal, 24)
        .background(Capsule().fill(.dashFieldFill))
        .overlay(Capsule().strokeBorder(.dashHairline, lineWidth: 1))
    }
    #endif

    // MARK: - Esfera 3D
    private var metalSphere: some View {
        HStack {
            //3D
            #if canImport(UIKit)
            MetalViewIOS(tipoRender: .Mesh_1)
            #endif

            #if canImport(AppKit)
            MetalViewMac(tipoRender: .Mesh_1)
            #endif
        }
    }

    // Esfera cuadrada (retrato / barra lateral macOS).
    private var sphereView: some View {
        metalSphere.aspectRatio(1, contentMode: .fit)
    }

    // MARK: - Layout vertical (retrato / barra lateral macOS)
    private var portraitLayout: some View {
        VStack {
            headerBlock

            #if os(iOS)
            actionButtons
            #endif

            Spacer()
            sphereView
        }
        #if os(iOS)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #endif
    }

    // MARK: - Layout horizontal (apaisado iPhone/iPad)
    private var landscapeLayout: some View {
        #if os(iOS)
        HStack(spacing: 0) {
            // Panel con la esfera a la izquierda: ocupa todo el espacio y llega hasta el borde de la pantalla.
            metalSphere
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Columna de acciones a la derecha.
            ScrollView {
                VStack(spacing: 16) {
                    headerBlock
                    actionButtons
                }
                .padding(.vertical, 24)
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .frame(width: 360)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        #else
        portraitLayout
        #endif
    }
}

//#Preview {
//    SideBarView()
//        .environment(UIState.shared)
//}
