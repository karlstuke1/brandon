//
//  AntalentedApp.swift
//  Antalented
//
//  Created by Work on 02/12/2025.
//

import SwiftUI

@main
struct AntalentedApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .environmentObject(appState.subscriptionStore)
                .preferredColorScheme(.dark)
                .task {
                    #if DEBUG
                    if let backendURL = ProcessInfo.processInfo.environment["ANTALENTED_BACKEND_URL"],
                       !backendURL.isEmpty {
                        _ = KeychainManager.setString(
                            value: backendURL,
                            forKey: "ANTALENTED_BACKEND_URL"
                        )
                    }

                    if let openRouterKey = ProcessInfo.processInfo.environment["OPENROUTER_API_KEY"],
                       !openRouterKey.isEmpty {
                        _ = KeychainManager.setString(
                            value: openRouterKey,
                            forKey: "OPENROUTER_API_KEY"
                        )
                    }
                    #endif

                    appState.handleScenePhaseChange(scenePhase)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    appState.handleScenePhaseChange(newPhase)
                }
        }
    }
}
