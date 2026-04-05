//
//  ContentView.swift
//  app
//
//  Created by Work on 04/02/2025.
//

import SwiftUI
import AVFoundation
import os
import QuartzCore

struct ContentView: View {
    @EnvironmentObject var viewModel: ChatViewModel
    @StateObject private var relationshipManager = RelationshipManager.shared
    @StateObject private var designSystem = DesignSystemV2.shared
    @StateObject private var moodManager = MoodManager.shared
    @ObservedObject private var avatarOrchestrator = AvatarOrchestrator.shared
    @State private var inputText: String = ""
    @State private var editingMessage: ChatMessage? = nil
    @FocusState private var isInputFocused: Bool
    @State private var isCallActive = false
    @State private var scrollToBottom = false
    @Environment(\.colorScheme) var colorScheme
    @State private var didRunAppSetup = false
    @State private var isAutoScrollEnabled = true
    @State private var showJumpToLatest = false
    @State private var previousMessageCount = 0
    @State private var rowPresentations: [UUID: ChatRowPresentation] = [:]
    @State private var viewportHeight: CGFloat = 0
    @State private var bottomMarkerY: CGFloat = .greatestFiniteMagnitude
    @State private var isNearBottom = true
    @State private var isUserScrolling = false
    @State private var isSceneOnlyMode = PreferenceStore.shared.primaryLanguage == nil
    @State private var headerHeight: CGFloat = 72
    @State private var paywallTransitionToken: PerformanceTraceToken?
    @State private var isKeyboardVisible = false
    private let logger = Logger(subsystem: "liora.app", category: "ContentView")
    // Fixed height of the input area (now non-expanding)
    @State private var inputHeight: CGFloat = 70 // Fixed height for sleek input
    @State private var isVoicePlaybackEnabled = PreferenceStore.shared.prefersVoiceOnly
    
    // Fan profile related state
    @State private var showProfileForm = false
    @State private var showingEditProfileSheet = false
    @State private var fanProfile = PreferenceStore.shared.loadFanProfile() ?? FanProfile.empty
    @State private var showPrimaryLanguagePicker = PreferenceStore.shared.primaryLanguage == nil
    private var appLanguage: AppPrimaryLanguage { .currentResolved }
    
    // Overlay waiting spinner for psych profile
    @State private var psychProfileLoading = false
    // Voice playback toggle state

    // Helper function to build a chat bubble view.
    private func chatBubble(for message: ChatMessage) -> some View {
        // Keep item transitions minimal to avoid layout thrash during fast updates
        let presentation = rowPresentations[message.id] ?? ChatRowPresentation(
            id: message.id,
            showsTimestamp: false,
            formattedTimestamp: "",
            shouldAnimateInsertion: false
        )

        return ModernChatBubble(message: message, presentation: presentation)
            .id(message.id)
            .environmentObject(viewModel)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                AvatarStageRootView()
                    .zIndex(0)

                if isSceneOnlyMode {
                    headerView
                        .zIndex(1)
                        .responsiveInsets()
                        .toolbar(.hidden, for: .navigationBar)
                } else {
                    VStack(spacing: 0) {
                        // App header with title and buttons
                        headerView
                        
                        // Chat history
                        chatHistoryView
                            .scrollDismissesKeyboard(.interactively)
                            .gesture(
                                DragGesture().onEnded { value in
                                    if self.isInputFocused && value.translation.height > 50 {
                                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                    }
                                }
                            )
                            .simultaneousGesture(DragGesture().onChanged { _ in
                                isUserScrolling = true
                                if !isNearBottom {
                                    isAutoScrollEnabled = false
                                }
                            }.onEnded { _ in
                                isUserScrolling = false
                            })
                        
                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(DesignSystemV2.Typography.font(.caption))
                                .foregroundColor(.red)
                                .padding(.horizontal, DesignSystemV2.Spacing.sm)
                                .padding(.vertical, DesignSystemV2.Spacing.xs)
                                .background(
                                    RoundedRectangle(cornerRadius: DesignSystemV2.Dimensions.CornerRadius.sm)
                                        .fill(Color.white.opacity(0.7))
                                        .modernShadow(DesignSystemV2.Dimensions.Shadow.sm)
                                )
                                .padding(.horizontal, DesignSystemV2.Spacing.md)
                                .padding(.top, DesignSystemV2.Spacing.xs)
                        }
                    }
                    .zIndex(1)
                    .responsiveInsets()
                    .toolbar(.hidden, for: .navigationBar)
                    .overlay(alignment: .bottom) {
                        if showJumpToLatest {
                            Button {
                                withAnimation(DesignSystemV2.Animation.springGentle) {
                                    scrollToBottom = true
                                    isAutoScrollEnabled = true
                                    showJumpToLatest = false
                                }
                            } label: {
                                Label("New messages", systemImage: "arrow.down.circle.fill")
                                    .font(DesignSystemV2.Typography.font(.callout))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(.ultraThinMaterial, in: Capsule())
                            }
                            .buttonStyle(HeaderButtonStyle())
                            .padding(.bottom, 80)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                }
            }
        }
        .background(Color.clear)
        .onChange(of: viewModel.messages.count) { newCount in
            if newCount > 0 {
                Haptics.messageReceived()
            }
        }
        // Respect voice playback toggle for TTS
        // Pin the input area to the bottom safe area (separate from the scrollable history)
        .safeAreaInset(edge: .bottom) {
            if !isSceneOnlyMode {
                ModernInputArea(
                    text: $inputText,
                    isEditing: .constant(false),
                    onSend: {
                        onSendOrEditTapped()
                    },
                    onPhoneTap: {
                        beginCallFlow()
                    }
                )
                .background(Color.clear)
            }
        }
        // Show profile form sheet for first launch
        .sheet(isPresented: $showProfileForm) {
            FanProfileView(profile: $fanProfile, isPresented: $showProfileForm)
                .onDisappear {
                    // Update the system prompt when the profile form is dismissed
                    viewModel.updateSystemPromptWithFanProfile(fanProfile)
                }
        }
        // Overlay waiting spinner for psych profile
        .overlay(alignment: .center) {
            if psychProfileLoading {
                ProgressView(appLanguage.personalizingLabel)
                    .padding(24)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.9)))
                    .standardShadow()
            }
        }
        .overlay {
            if showPrimaryLanguagePicker {
                ZStack {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()

                    PrimaryLanguageSelectionView { language in
                        PreferenceStore.shared.primaryLanguage = language
                        viewModel.refreshSystemPrompt()
                        isSceneOnlyMode = true
                        viewModel.playInitialGreetingIfNeeded(
                            fanName: fanProfile.name.isEmpty ? nil : fanProfile.name,
                            preferredLanguage: language
                        )
                        showPrimaryLanguagePicker = false
                    }
                    .padding(.horizontal, 20)
                }
                .transition(.opacity)
                .zIndex(20)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .psychProfileStarted)) { _ in
            psychProfileLoading = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                psychProfileLoading = false  // auto-hide after 20s
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .psychProfileFinished)) { _ in
            psychProfileLoading = false
        }
        // Show edit profile sheet
        .sheet(isPresented: $showingEditProfileSheet) {
            // Use the newly created EditFanProfileView
            EditFanProfileView(profile: fanProfile, isPresented: $showingEditProfileSheet)
                .environmentObject(viewModel)
                .onDisappear {
                    fanProfile = viewModel.getCurrentFanProfile()
                }
        }
        // Show paywall when message threshold is reached
        .sheet(isPresented: $viewModel.showPaywall) {
            PaywallView(isDismissible: viewModel.isPaywallDismissible)
                .id(viewModel.paywallPresentationCount) // Force SwiftUI to recreate view each time it's presented
                .presentationDetents([.large])                 // Full height presentation
                .presentationDragIndicator(.hidden)            // Hide drag indicator for cleaner look
                .interactiveDismissDisabled(!viewModel.isPaywallDismissible) // Only allow swipe when dismissible
                .onAppear {
                    if let token = paywallTransitionToken {
                        PerformanceMonitor.shared.end(token)
                        paywallTransitionToken = nil
                    }
                }
                .onDisappear {
                    // Reset showPaywall state when dismissed
                    viewModel.showPaywall = false
                    // Reset dismissibility to default
                    viewModel.isPaywallDismissible = true
                }
        }
        .onChange(of: viewModel.showPaywall) { shouldShow in
            if shouldShow {
                paywallTransitionToken = PerformanceMonitor.shared.begin(.transitionToPaywall)
            }
        }
        .onAppear {
            isVoicePlaybackEnabled = PreferenceStore.shared.prefersVoiceOnly
            let launchStart = UserDefaults.standard.double(forKey: "perf.launch.start")
            if launchStart > 0 {
                let elapsedMs = (CACurrentMediaTime() - launchStart) * 1000
                PerformanceMonitor.shared.recordLatency(.launchToInteractive, elapsedMs)
                UserDefaults.standard.removeObject(forKey: "perf.launch.start")
            }

            // Don't initialize previousMessageCount here - keep it at 0
            // This ensures the onChange handler treats the first load specially
            
            // Run once per app run to avoid stacking timers/tasks.
            guard !didRunAppSetup else { return }
            didRunAppSetup = true
            // Prewarm haptics & TTS for responsiveness
            Haptics.prewarm()
            TextToSpeechService.shared.prewarm()

            // Check if this is the first launch and show profile form if needed
            if PreferenceStore.shared.isFirstLaunch && fanProfile.name.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    // showProfileForm = true // Prevent automatic popup
                }
            }

            // Check if we should show paywall immediately for existing users
            // This handles the case where admin switches to immediate paywall mode
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                viewModel.checkImmediatePaywallForExistingUsers()
            }

            // Play initial greeting after view appears (and potentially after profile creation)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                guard let preferredLanguage = PreferenceStore.shared.primaryLanguage else {
                    isSceneOnlyMode = true
                    return
                }

                viewModel.playInitialGreetingIfNeeded(
                    fanName: fanProfile.name.isEmpty ? nil : fanProfile.name,
                    preferredLanguage: preferredLanguage
                )
            }

            // Update mood based on last message timestamp when view appears
            moodManager.updateMoodBasedOnLastMessage()
        }
        // Add profile button to header
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: {
                    showProfileForm = true
                }) {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: DesignSystemV2.Dimensions.Icon.md))
                        .foregroundColor(DesignSystemV2.Colors.accent(scheme: colorScheme))
                }
            }
        }
        // Listen for configuration updates and refresh system prompt
        .onReceive(NotificationCenter.default.publisher(for: ConfigurationService.configurationUpdatedNotification)) { _ in
            viewModel.refreshSystemPrompt()
            // Also check if we need to show paywall based on new configuration
            viewModel.checkImmediatePaywallForExistingUsers()
            // Reschedule follow-ups with updated configuration (e.g., test mode)
            viewModel.rescheduleFollowUps()
        }
        // Listen for scheduled content
        .onReceive(NotificationCenter.default.publisher(for: .scheduledContentReceived)) { _ in
            // The ScheduledContentService handles adding messages directly to the chat
            // This notification is for future use if we need to show UI updates
        }
        .onReceive(NotificationCenter.default.publisher(for: .voiceCallUnavailable)) { note in
            let reason = (note.userInfo?["reason"] as? String) ?? ""
            print("ContentView: Voice call unavailable fallback triggered. Reason: \(reason)")
            viewModel.errorMessage = appLanguage.voiceCallsUnavailableLabel
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                if viewModel.errorMessage == appLanguage.voiceCallsUnavailableLabel {
                    viewModel.errorMessage = nil
                }
            }
        }
        // Listen for notification taps
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("OpenChatFromNotification"))) { _ in
            // When opened from notification, generate the follow-up message if not already shown
            if !viewModel.hasPendingFollowUp && !SubscriptionManager.shared.isSubscriber {
                // Generate a follow-up message when opened from notification
                viewModel.generateFollowUpFromNotification()
            }
        }
        // Ensure we keep the newest message visible when the keyboard appears
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardVisible = true
            withAnimation(DesignSystemV2.Animation.springGentle) {
                isAutoScrollEnabled = true
                scrollToBottom = true
            }
        }
        // Also re-align after keyboard hides (layout often jumps here)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardVisible = false
            if isAutoScrollEnabled {
                withAnimation(DesignSystemV2.Animation.springGentle) {
                    scrollToBottom = true
                }
            }
        }
        // Input height no longer changes - removed onChange handler
        .onAppear {
            // Request notification permissions strategically
            Task {
                if NotificationManager.shared.notificationPermissionStatus == .notDetermined {
                    // Only request after a few messages to avoid being pushy
                    if viewModel.messages.count > 5 {
                        _ = await NotificationManager.shared.requestNotificationPermissions()
                    }
                }
            }
        }

    }
    
    // MARK: - Header View
    
    private var headerView: some View {
        HStack(spacing: DesignSystemV2.Spacing.xs) {
            // Relationship progress bar in upper left
            RelationshipProgressBar(
                currentProgress: $relationshipManager.progressToNextLevel,
                isLevelingUp: $relationshipManager.isLevelingUp,
                currentLevel: relationshipManager.currentLevel.rawValue
            )
            
            Spacer(minLength: DesignSystemV2.Spacing.xs)
            
            relationshipHeaderMenu

            // Phone call button
            Button(action: {
                logger.info("Call button pressed")
                Haptics.buttonTap()
                beginCallFlow()
            }) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color.white.opacity(isSceneOnlyMode ? 0.74 : 0.92),
                                    Color(hex: "E9EEF9").opacity(isSceneOnlyMode ? 0.66 : 0.86)
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 36, height: 36)
                    
                    Image(systemName: "phone.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(hex: "6D82BA"),
                                    Color(hex: "91A3D4")
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .buttonStyle(HeaderButtonStyle())
            
            speakerToggleButton
            sceneModeToggleButton
            
            // Menu button with call and profile options
            Menu {
                Button(action: {
                    logger.info("Call button (menu) pressed")
                    Haptics.buttonTap()
                    beginCallFlow()
                }) {
                    Label(appLanguage.callLioraLabel, systemImage: "phone.fill")
                }
                
                Button(action: {
                    fanProfile = viewModel.getCurrentFanProfile()
                    showingEditProfileSheet = true
                }) {
                    Label(appLanguage.editProfileLabel, systemImage: "person.fill")
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color.white.opacity(isSceneOnlyMode ? 0.74 : 0.92),
                                    Color(hex: "E9EEF9").opacity(isSceneOnlyMode ? 0.66 : 0.86)
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 36, height: 36)
                    
                    Image(systemName: "ellipsis.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(hex: "6D82BA"),
                                    Color(hex: "91A3D4")
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .accessibilityIdentifier("chat.menu")
        }
        .padding(.horizontal, DesignSystemV2.Spacing.md)
        .padding(.vertical, DesignSystemV2.Spacing.sm)
        .background(
            Group {
                if isSceneOnlyMode {
                    Color.clear
                } else {
                    Color.white.opacity(0.08)
                        .background(.ultraThinMaterial)
                        .opacity(0.82)
                }
            }
            .ignoresSafeArea(edges: isSceneOnlyMode ? .top : [])
        )
        .readHeight { newHeight in
            if abs(newHeight - headerHeight) > 0.5 {
                headerHeight = newHeight
            }
        }
    }

    private var speakerToggleButton: some View {
        Button {
            Haptics.buttonTap()
            isVoicePlaybackEnabled.toggle()
            PreferenceStore.shared.prefersVoiceOnly = isVoicePlaybackEnabled
            if !isVoicePlaybackEnabled {
                TextToSpeechService.shared.stopSpeaking()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: isVoicePlaybackEnabled ? [
                                Color.white.opacity(isSceneOnlyMode ? 0.74 : 0.92),
                                Color(hex: "E9EEF9").opacity(isSceneOnlyMode ? 0.66 : 0.86)
                            ] : [
                                Color.white.opacity(0.68),
                                Color(hex: "EEF1F7").opacity(0.6)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 36, height: 36)
                Image(systemName: isVoicePlaybackEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(
                        isVoicePlaybackEnabled ? LinearGradient(
                            gradient: Gradient(colors: [
                                Color(hex: "6D82BA"),
                                Color(hex: "91A3D4")
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ) : LinearGradient(
                            gradient: Gradient(colors: [Color(hex: "7F869C"), Color(hex: "9FA5B8")]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        }
        .buttonStyle(HeaderButtonStyle())
        .accessibilityLabel(isVoicePlaybackEnabled ? appLanguage.turnOffVoicePlaybackLabel : appLanguage.turnOnVoicePlaybackLabel)
    }

    private var relationshipHeaderMenu: some View {
        Menu {
            ForEach(FanRelationshipType.allCases) { relationship in
                Button {
                    handleHeaderRelationshipSelection(relationship)
                } label: {
                    HStack {
                        Text(appLanguage.relationshipOptionLabel(relationship))
                        Spacer()
                        if relationship.requiresSubscription && !SubscriptionManager.shared.isSubscriber {
                            Image(systemName: "lock.fill")
                        } else if fanProfile.relationship == relationship {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(appLanguage.relationshipSectionTitle)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(hex: "4A4A68"))
                    .lineLimit(1)

                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color(hex: "7C87A3"))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(Color.white.opacity(isSceneOnlyMode ? 0.8 : 0.9))
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.55), lineWidth: 0.8)
                    )
                    .shadow(color: Color(hex: "90A3D4").opacity(0.12), radius: 4, y: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(appLanguage.relationshipSectionTitle)
    }

    private func handleHeaderRelationshipSelection(_ relationship: FanRelationshipType) {
        if relationship.requiresSubscription && !SubscriptionManager.shared.isSubscriber {
            viewModel.showPaywall = true
            return
        }

        guard fanProfile.relationship != relationship else {
            return
        }

        fanProfile.relationship = relationship
        viewModel.saveFanProfile(fanProfile)
    }

    private var sceneModeToggleButton: some View {
        Button {
            Haptics.buttonTap()
            withAnimation(DesignSystemV2.Animation.springGentle) {
                isSceneOnlyMode.toggle()
                if isSceneOnlyMode {
                    showJumpToLatest = false
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        } label: {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: isSceneOnlyMode ? [
                                Color.white.opacity(0.78),
                                Color(hex: "EEF2FB").opacity(0.72)
                            ] : [
                                Color.white.opacity(0.92),
                                Color(hex: "E9EEF9").opacity(0.86)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 36, height: 36)

                Image(systemName: isSceneOnlyMode ? "text.bubble.fill" : "viewfinder.circle.fill")
                    .font(.system(size: 16, weight: .medium))
                .foregroundStyle(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color(hex: "6D82BA"),
                            Color(hex: "91A3D4")
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
        }
        .buttonStyle(HeaderButtonStyle())
        .accessibilityLabel(isSceneOnlyMode ? appLanguage.showChatMessagesAccessibilityLabel : appLanguage.hideChatShowSceneAccessibilityLabel)
    }

    // MARK: - Call Flow Helper
    
    private func beginCallFlow() {
        // Check if user can make a phone call (non-subscribers have a limit)
        guard viewModel.canMakePhoneCall() else {
            // Paywall will be shown by viewModel
            return
        }
        
        AVAudioSession.sharedInstance().requestRecordPermission { granted in
            DispatchQueue.main.async {
                if granted {
                    // Increment call counter before starting call
                    viewModel.incrementPhoneCallCount()
                    avatarOrchestrator.presentCallOverlay()
                } else {
                    // show an error message
                    viewModel.errorMessage = appLanguage.microphoneAccessRequiredForCallsLabel
                    // Auto-dismiss error after 5 seconds
                    DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                        viewModel.errorMessage = nil
                    }
                }
            }
        }
    }
    
    // MARK: - Chat History View

    private var chatFaceRevealInset: CGFloat {
        if viewportHeight <= 0 {
            return 228
        }

        return min(max(viewportHeight * 0.42, 192), 320)
    }

    private var chatHistoryMask: some View {
        GeometryReader { proxy in
            let height = max(proxy.size.height, 1)
            let fullRevealStop = min(max(chatFaceRevealInset / height, 0.36), 0.48)
            let clearShelfStop = max(0.18, fullRevealStop * 0.72)
            let fadeStart = max(clearShelfStop + 0.02, fullRevealStop - 0.08)

            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.0), location: 0),
                    .init(color: .black.opacity(0.0), location: clearShelfStop),
                    .init(color: .black.opacity(0.06), location: fadeStart),
                    .init(color: .black.opacity(0.55), location: min(fullRevealStop - 0.02, 0.54)),
                    .init(color: .black, location: fullRevealStop),
                    .init(color: .black, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var chatBottomSpacerHeight: CGFloat {
        isKeyboardVisible ? 16 : 90
    }

    private var chatScrollBottomPadding: CGFloat {
        isKeyboardVisible ? 8 : 70
    }
    
    private var chatHistoryView: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                LazyVStack(spacing: DesignSystemV2.Spacing.sm) {
                    // Keep the avatar face area visually open while chatting.
                    Color.clear.frame(height: chatFaceRevealInset)
                    
                    ForEach(viewModel.messages) { msg in
                        chatBubble(for: msg)
                            .transition(
                                (rowPresentations[msg.id]?.shouldAnimateInsertion ?? false)
                                ? .scale.combined(with: .opacity)
                                : .identity
                            )
                    }
                    
                    if viewModel.isLoading || viewModel.isStreaming {
                        ModernTypingIndicator()
                            .padding(.leading, DesignSystemV2.Spacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .transition(.opacity)
                    }
                    
                    // Add spacer for fixed input height
                    Color.clear
                        .frame(height: chatBottomSpacerHeight)
                        .id("bottom")
                        .background(
                            GeometryReader { proxy in
                                Color.clear.preference(
                                    key: BottomMarkerPreferenceKey.self,
                                    value: proxy.frame(in: .named("chat-scroll")).minY
                                )
                            }
                        )
                }
                .padding(.vertical, DesignSystemV2.Spacing.md)
            }
            .coordinateSpace(name: "chat-scroll")
            .mask(chatHistoryMask)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: ScrollViewportHeightPreferenceKey.self,
                        value: proxy.size.height
                    )
                }
            )
            .padding(.bottom, chatScrollBottomPadding)
            .onPreferenceChange(ScrollViewportHeightPreferenceKey.self) { height in
                viewportHeight = height
                updateNearBottomState()
            }
            .onPreferenceChange(BottomMarkerPreferenceKey.self) { markerY in
                bottomMarkerY = markerY
                updateNearBottomState()
            }
            .onAppear {
                rowPresentations = ChatRowPresentation.makeMap(
                    for: viewModel.messages,
                    previousCount: previousMessageCount
                )
                previousMessageCount = viewModel.messages.count
                // Always scroll to bottom spacer on appear to ensure messages are visible
                DispatchQueue.main.async {
                    scrollProxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: viewModel.messages.count) { newCount in
                rowPresentations = ChatRowPresentation.makeMap(
                    for: viewModel.messages,
                    previousCount: previousMessageCount
                )
                // Detect if this is a NEW message (not just scrolling through existing ones)
                let isNewMessage = newCount > previousMessageCount
                let isInitialLoad = previousMessageCount == 0 && newCount > 0
                previousMessageCount = viewModel.messages.count
                
                let shouldSnapToBottom = isInitialLoad || (isNewMessage && (isAutoScrollEnabled || isNearBottom))
                if shouldSnapToBottom {
                    withAnimation(DesignSystemV2.Animation.springGentle) {
                        scrollProxy.scrollTo("bottom", anchor: .bottom)
                    }
                    isAutoScrollEnabled = true
                    showJumpToLatest = false
                } else if isNewMessage {
                    // User is browsing old messages; keep their place and offer jump affordance.
                    isAutoScrollEnabled = false
                    showJumpToLatest = true
                }
            }
            .onChange(of: viewModel.isStreaming) { streaming in
                guard streaming, (isAutoScrollEnabled || isNearBottom) else { return }
                withAnimation(DesignSystemV2.Animation.springGentle) {
                    scrollProxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: scrollToBottom) { go in
                guard go else { return }
                withAnimation(DesignSystemV2.Animation.springGentle) {
                    // Always scroll to bottom spacer to ensure visibility
                    scrollProxy.scrollTo("bottom", anchor: .bottom)
                }
                scrollToBottom = false
            }
        }
    }

    private func updateNearBottomState() {
        guard viewportHeight > 0 else { return }
        let distanceFromBottom = bottomMarkerY - viewportHeight
        isNearBottom = distanceFromBottom < 180
        if isNearBottom {
            showJumpToLatest = false
        }
    }
    
    // MARK: - (ModernInputArea used instead of the older custom input view)
    
    // MARK: - Button Styles

struct HeaderButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

    // MARK: - Send / Edit Action
    
    private func onSendOrEditTapped() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        inputText = ""
        
        // Haptic feedback
        Haptics.messageSent()
        
        if let msg = editingMessage {
            if msg.role == .user {
                viewModel.editUserMessage(id: msg.id, newText: text)
            } else if msg.role == .assistant {
                viewModel.editAssistantMessage(id: msg.id, newText: text)
            }
            editingMessage = nil
        } else {
            isAutoScrollEnabled = true
            showJumpToLatest = false
            viewModel.sendMessage(text)
            // Add relationship points for user messages
            relationshipManager.addPoints(for: viewModel.currentUserMessageCount)
            // Record user message for mood tracking
            moodManager.recordUserMessage()
        }
        
        // Trigger scroll to bottom
        scrollToBottom = true
    }

}

// MARK: - Height Reader Utility
private struct HeightPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct ScrollViewportHeightPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct BottomMarkerPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private extension View {
    /// Reads this view's rendered height and calls `onChange` whenever it changes.
    func readHeight(_ onChange: @escaping (CGFloat) -> Void) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear
                    .preference(key: HeightPreferenceKey.self, value: proxy.size.height)
            }
        )
        .onPreferenceChange(HeightPreferenceKey.self, perform: onChange)
    }

    /// Adds bottom padding that respects the safe area when available (iOS 17+),
    /// and gracefully falls back to plain padding on older OS versions.
    @ViewBuilder
    func bottomInsetPadding(_ height: CGFloat) -> some View {
        if #available(iOS 17.0, *) {
            self.safeAreaPadding(.bottom, height)
        } else {
            self.padding(.bottom, height)
        }
    }
}
