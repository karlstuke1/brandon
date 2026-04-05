//
//  VirtualGirlfriendApp.swift
//  app
//
//  Created by Work on 04/02/2025.
//

import SwiftUI
import UIKit
import QuartzCore

@main
struct VirtualGirlfriendApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    @StateObject private var viewModel     = ChatViewModel()
    @StateObject private var subManager    = SubscriptionManager.shared
    @StateObject private var scheduledContentService = ScheduledContentService.shared
    @StateObject private var designSystem = DesignSystemV2.shared
    @StateObject private var notificationManager = NotificationManager.shared
    @StateObject private var featureFlags = FeatureFlags.shared

    init() {
        UserDefaults.standard.set(CACurrentMediaTime(), forKey: "perf.launch.start")
        UserDefaults.standard.set(false, forKey: "performanceHUDEnabled")
        UserDefaults.standard.set(true, forKey: "hasSeenIntroVideo")

        // Load configurations and register user on app startup
        Task {
            do {
                try await ConfigurationService.shared.loadConfigurations()
                
                // Register user for tracking and scheduled content
                await UserTrackingService.shared.registerUser()
                
            } catch {
                print("Failed to load configurations: \(error)")
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                mainExperienceView
            }
            .onAppear {
                // Start polling for scheduled messages
                scheduledContentService.startPolling()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willTerminateNotification)) { _ in
                // Stop polling when app terminates
                scheduledContentService.stopPolling()
            }
            .preferredColorScheme(preferredColorScheme)
        }
    }
    
    private var preferredColorScheme: ColorScheme? {
        switch designSystem.currentTheme {
        case .automatic:
            return nil
        case .light, .sunrise:
            return .light
        case .dark, .sunset:
            return .dark
        }
    }

    private var mainExperienceView: some View {
        AvatarExperienceRootView()
            .environmentObject(viewModel)
            .environmentObject(scheduledContentService)
            .environmentObject(designSystem)
            .environmentObject(featureFlags)
    }
}
