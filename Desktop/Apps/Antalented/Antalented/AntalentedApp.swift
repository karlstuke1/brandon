//
//  AntalentedApp.swift
//  Antalented
//
//  Created by Work on 02/12/2025.
//

import SwiftUI

@main
struct AntalentedApp: App {
    @StateObject private var appState = AppState()
    private let bundledOpenRouterKey = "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"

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

                    _ = KeychainManager.setString(
                        value: bundledOpenRouterKey,
                        forKey: "OPENROUTER_API_KEY"
                    )
                }
        }
    }
}
