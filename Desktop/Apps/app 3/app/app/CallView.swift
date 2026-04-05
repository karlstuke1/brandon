//
//  CallView.swift
//  app
//
//  Created by Work on 04/02/2025.
//

import SwiftUI
import AVFoundation

struct CallView: View {
    @Binding var isCallActive: Bool
    
    // Call timer properties
    @State private var callStartTime: Date = Date()
    @State private var elapsedTime: String = "00:00"
    
    // ElevenLabs conversation manager
    @ObservedObject private var conversationManager = ElevenLabsSDKManager.shared
    @ObservedObject private var avatarOrchestrator = AvatarOrchestrator.shared
    
    // Animation properties
    @State private var pulseAnimation = false
    @State private var audioLevels: [CGFloat] = Array(repeating: 0.2, count: 20)
    
    // Calling state
    @State private var isDialing = true
    @State private var audioPlayer: AVAudioPlayer?
    @State private var elapsedTimer: Timer?
    @State private var audioLevelsTimer: Timer?
    
    // Get agent ID from configuration
    private var agentId: String {
        ConfigurationService.shared.getElevenLabsAgentId()
    }
    
    private var avatarSpeakingLevel: Double {
        min(max(conversationManager.agentOutputVolume, 0), 1)
    }
    
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                mainContentView
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
        .onAppear {
            print("CallView onAppear called, starting call")
            avatarOrchestrator.beginDialing()
            startCall()
            // Start animations
            pulseAnimation = true
            
            // Start audio level animation
            startAudioLevelUpdates()
            startElapsedTimer()
        }
        .onDisappear {
            print("CallView onDisappear called, ending call")
            // Reset dialing state for next call
            isDialing = true
            stopManagedTimers()
            endCall()
        }
        .onReceive(conversationManager.$connectionState) { state in
            guard case .error(let message) = state else { return }
            guard isQuotaOrBillingError(message) else { return }

            NotificationCenter.default.post(
                name: .voiceCallUnavailable,
                object: nil,
                userInfo: ["reason": message]
            )
            withAnimation(.easeInOut(duration: 0.2)) {
                endCall()
            }
        }
        .transition(.opacity.animation(.easeInOut(duration: 0.3)))
    }
    
    // MARK: - View Components
    
    private var mainContentView: some View {
        ZStack {
            if shouldShowFloatingStatus {
                topOverlayView
                    .allowsHitTesting(false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                interactiveCallStatusView
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }

            callControlsView
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .adaptivePadding()
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 20)
    }

    private var shouldShowFloatingStatus: Bool {
        if isDialing {
            return true
        }

        if case .error = conversationManager.connectionState {
            return false
        }

        return true
    }

    private var topOverlayView: some View {
        VStack(spacing: 12) {
            callerInfoView
            callStatusPill
        }
        .padding(.top, 54)
    }

    @ViewBuilder
    private var interactiveCallStatusView: some View {
        if case .error = conversationManager.connectionState, !isDialing {
            callStatusView
        } else {
            callStatusView
                .allowsHitTesting(false)
        }
    }
    
    private var callerInfoView: some View {
        HStack(spacing: 12) {
            Text("Liora")
                .font(.dsTitle())
                .minimumScaleFactor(0.8)
                .fontWeight(.semibold)
                .foregroundColor(.white)
                .glow(color: DesignSystem.Colors.primary.opacity(0.5), radius: 2)
            
            // Only show elapsed time when not dialing
            if !isDialing {
                Text(elapsedTime)
                    .font(DesignSystem.Typography.caption)
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color.white.opacity(0.12)))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.16))
        )
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    private var callStatusView: some View {
        VStack(spacing: 0) {
            callStatusContent
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.black.opacity(0.28))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .padding(.horizontal, 24)
    }

    private var callStatusPill: some View {
        HStack(spacing: 10) {
            Image(systemName: statusSystemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(statusTint)

            Text(statusText)
                .font(DesignSystem.Typography.caption)
                .foregroundColor(.white.opacity(0.92))
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.15))
        )
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }
    
    @ViewBuilder
    private var callStatusContent: some View {
        if isDialing {
            dialingView
        } else {
            switch conversationManager.connectionState {
            case .error(let message):
                errorStateView(message: message)
            case .connecting:
                initializingView
            case .connected:
                if !conversationManager.agentTranscript.isEmpty {
                    speakingView
                } else if !conversationManager.userTranscript.isEmpty {
                    aiProcessingView
                } else {
                    listeningView
                }
            case .disconnected:
                waitingView
            }
        }
    }
    
    private func errorStateView(message: String) -> some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.2))
                    .frame(width: 80, height: 80)
                
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.red)
            }
            .padding(.bottom, 12)
            
            Text(message)
                .font(DesignSystem.Typography.subtitle)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .glow(color: Color.red.opacity(0.5), radius: 2)
            
            Button(action: {
                conversationManager.startConversation(agentId: agentId)
            }) {
                Text("Retry")
                    .font(DesignSystem.Typography.subtitle)
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(DesignSystem.Colors.accent)
                    )
                    .shadow(color: DesignSystem.Colors.accent.opacity(0.5), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(ScaleButtonStyle())
            .padding(.top, 8)
        }
    }
    
    private var initializingView: some View {
        VStack(spacing: 16) {
            LoadingRingsView()
                .frame(width: 60, height: 60)
            
            Text("Initializing call...")
                .font(DesignSystem.Typography.subtitle)
                .foregroundColor(.white)
                .glow(color: DesignSystem.Colors.primary.opacity(0.5), radius: 2)
        }
    }
    
    private var aiProcessingView: some View {
        VStack(spacing: 16) {
            LoadingRingsView(color1: DesignSystem.Colors.accent, color2: DesignSystem.Colors.secondary.opacity(0.7))
                .frame(width: 60, height: 60)
            
            Text("Liora is thinking...")
                .font(DesignSystem.Typography.subtitle)
                .foregroundColor(.white)
                .glow(color: DesignSystem.Colors.accent.opacity(0.5), radius: 2)
        }
    }
    
    private var speakingView: some View {
        VStack(spacing: 16) {
            AudioWaveformView(audioLevels: audioLevels)
                .frame(width: 120, height: 60)
                .padding(.bottom, 12)
            
            Text("Liora is speaking...")
                .font(DesignSystem.Typography.subtitle)
                .foregroundColor(.white)
                .glow(color: DesignSystem.Colors.accent.opacity(0.5), radius: 2)
        }
    }
    
    private var listeningView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(DesignSystem.Colors.secondary.opacity(0.2))
                    .frame(width: 80, height: 80)
                
                Image(systemName: "mic.fill")
                    .font(.system(size: 40))
                    .foregroundColor(DesignSystem.Colors.secondary)
                    .scaleEffect(pulseAnimation ? 1.2 : 1.0)
                    .animation(
                        Animation.easeInOut(duration: 1.0)
                            .repeatForever(autoreverses: true),
                        value: pulseAnimation
                    )
            }
            .padding(.bottom, 12)
            
            Text("Listening...")
                .font(DesignSystem.Typography.subtitle)
                .foregroundColor(.white)
                .glow(color: DesignSystem.Colors.secondary.opacity(0.5), radius: 2)
        }
    }
    
    private var waitingView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 80, height: 80)
                
                Image(systemName: "ear")
                    .font(.system(size: 40))
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(.bottom, 12)
            
            Text("Waiting for your voice...")
                .font(DesignSystem.Typography.subtitle)
                .foregroundColor(.white)
                .glow(color: Color.white.opacity(0.3), radius: 2)
        }
    }
    
    private var dialingView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(DesignSystem.Colors.primary.opacity(0.2))
                    .frame(width: 80, height: 80)
                
                Image(systemName: "phone.fill")
                    .font(.system(size: 35))
                    .foregroundColor(DesignSystem.Colors.primary)
                    .rotationEffect(.degrees(pulseAnimation ? 10 : -10))
                    .animation(
                        Animation.easeInOut(duration: 0.5)
                            .repeatForever(autoreverses: true),
                        value: pulseAnimation
                    )
            }
            .scaleEffect(pulseAnimation ? 1.1 : 0.9)
            .animation(
                Animation.easeInOut(duration: 0.8)
                    .repeatForever(autoreverses: true),
                value: pulseAnimation
            )
            
            Text("Calling Liora...")
                .font(DesignSystem.Typography.subtitle)
                .foregroundColor(.white)
                .glow(color: DesignSystem.Colors.primary.opacity(0.5), radius: 2)
        }
    }
    
    private var callControlsView: some View {
        HStack {
            Button(action: {
                print("End call button pressed")
                
                let generator = UIImpactFeedbackGenerator(style: .heavy)
                generator.impactOccurred()
                
                withAnimation {
                    endCall()
                }
            }) {
                Circle()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(hex: "FF3B30"),
                                Color(hex: "FF6B56")
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 72)
                    .overlay(
                        Image(systemName: "phone.down.fill")
                            .font(.system(size: 30))
                            .foregroundColor(.white)
                    )
                    .shadow(color: Color.red.opacity(0.5), radius: 10, x: 0, y: 5)
            }
            .buttonStyle(ScaleButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 34)
    }
    
    // MARK: - Helper Methods
    
    private func startCall() {
        print("startCall called")
        
        // Play calling sound
        playCallingSound()
        
        // Start animations
        withAnimation {
            pulseAnimation = true
        }
        
        // Delay the actual call start by 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            // Stop calling sound
            self.audioPlayer?.stop()
            self.audioPlayer = nil
            
            // Transition from dialing to actual call
            withAnimation {
                self.isDialing = false
            }
            
            // Start the timer
            self.callStartTime = Date()
            self.updateElapsedTime()
            
            print("Starting conversation with ElevenLabs")
            self.avatarOrchestrator.beginDialing()
            self.conversationManager.startConversation(agentId: self.agentId)
        }
    }
    
    private func endCall() {
        print("endCall called")
        // Stop any playing sounds
        audioPlayer?.stop()
        audioPlayer = nil
        conversationManager.endConversation()
        isCallActive = false
        avatarOrchestrator.dismissCallOverlay()
        print("Call ended successfully")
    }
    
    private func playCallingSound() {
        // Try to use system calling sound first
        AudioServicesPlaySystemSound(1151) // Standard calling sound
        
        // Alternative: Load and play a custom sound if you have one
        // If you want to use a custom sound file, uncomment and adjust:
        /*
        if let soundURL = Bundle.main.url(forResource: "calling", withExtension: "mp3") {
            do {
                audioPlayer = try AVAudioPlayer(contentsOf: soundURL)
                audioPlayer?.numberOfLoops = -1 // Loop indefinitely
                audioPlayer?.volume = 0.7
                audioPlayer?.play()
            } catch {
                print("Failed to play calling sound: \(error)")
            }
        }
        */
    }
    
    private func updateElapsedTime() {
        let interval = Date().timeIntervalSince(callStartTime)
        let minutes = Int(interval) / 60
        let seconds = Int(interval) % 60
        elapsedTime = String(format: "%02d:%02d", minutes, seconds)
    }
    
    
    private func startElapsedTimer() {
        elapsedTimer?.invalidate()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            guard !isDialing else { return }
            updateElapsedTime()
        }
    }

    private func startAudioLevelUpdates() {
        audioLevelsTimer?.invalidate()
        audioLevelsTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            let speakingLevel = CGFloat(max(avatarSpeakingLevel, 0))
            if speakingLevel > 0.03 {
                let intensity = max(0.35, speakingLevel)
                withAnimation(.easeInOut(duration: 0.1)) {
                    for i in 0..<audioLevels.count {
                        audioLevels[i] = CGFloat.random(in: 0.12...1.0) * intensity
                    }
                }
            } else {
                withAnimation(.easeInOut(duration: 0.3)) {
                    for i in 0..<audioLevels.count {
                        audioLevels[i] = 0.1
                    }
                }
            }
        }
    }

    private func stopManagedTimers() {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        audioLevelsTimer?.invalidate()
        audioLevelsTimer = nil
    }
    
    private func isQuotaOrBillingError(_ message: String) -> Bool {
        let lower = message.lowercased()
        return lower.contains("credit")
            || lower.contains("quota")
            || lower.contains("insufficient")
            || lower.contains("billing")
            || lower.contains("payment")
    }

    private var statusText: String {
        if isDialing {
            return "Calling Liora..."
        }

        switch conversationManager.connectionState {
        case .error:
            return "Call issue"
        case .connecting:
            return "Initializing call..."
        case .connected:
            if !conversationManager.agentTranscript.isEmpty {
                return "Liora is speaking..."
            } else if !conversationManager.userTranscript.isEmpty {
                return "Liora is thinking..."
            } else {
                return "Listening..."
            }
        case .disconnected:
            return "Waiting for your voice..."
        }
    }

    private var statusSystemImage: String {
        if isDialing {
            return "phone.fill"
        }

        switch conversationManager.connectionState {
        case .error:
            return "exclamationmark.triangle.fill"
        case .connecting:
            return "sparkles"
        case .connected:
            if !conversationManager.agentTranscript.isEmpty {
                return "waveform"
            } else if !conversationManager.userTranscript.isEmpty {
                return "ellipsis.bubble.fill"
            } else {
                return "mic.fill"
            }
        case .disconnected:
            return "ear"
        }
    }

    private var statusTint: Color {
        if isDialing {
            return DesignSystem.Colors.primary
        }

        switch conversationManager.connectionState {
        case .error:
            return .red
        case .connecting:
            return DesignSystem.Colors.primary
        case .connected:
            if !conversationManager.agentTranscript.isEmpty {
                return DesignSystem.Colors.accent
            } else if !conversationManager.userTranscript.isEmpty {
                return DesignSystem.Colors.accent
            } else {
                return DesignSystem.Colors.secondary
            }
        case .disconnected:
            return .white.opacity(0.8)
        }
    }

}

// MARK: - Supporting Views

// Audio waveform visualization
struct AudioWaveformView: View {
    let audioLevels: [CGFloat]
    
    var body: some View {
        HStack(spacing: 3) {
            ForEach(audioLevels.indices, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                DesignSystem.Colors.secondary,
                                DesignSystem.Colors.accent
                            ]),
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(width: 3, height: 40 * audioLevels[index])
            }
        }
    }
}

// Loading animation with concentric rings
struct LoadingRingsView: View {
    @State private var isAnimating = false
    var color1: Color = DesignSystem.Colors.primary
    var color2: Color = DesignSystem.Colors.primary.opacity(0.8)
    var color3: Color = DesignSystem.Colors.primary.opacity(0.6)
    
    var body: some View {
        ZStack {
            Circle()
                .stroke(
                    color1.opacity(0.8 - Double(0) * 0.2),
                    lineWidth: 3 - CGFloat(0) * 0.5
                )
                .frame(width: 30 + CGFloat(0 * 15), height: 30 + CGFloat(0 * 15))
                .scaleEffect(isAnimating ? 1.0 : 0.8)
                .opacity(isAnimating ? 1.0 : 0.3)
                .animation(
                    Animation.easeInOut(duration: 0.8)
                        .repeatForever(autoreverses: true)
                        .delay(Double(0) * 0.2),
                    value: isAnimating
                )
            Circle()
                .stroke(
                    color2.opacity(0.8 - Double(1) * 0.2),
                    lineWidth: 3 - CGFloat(1) * 0.5
                )
                .frame(width: 30 + CGFloat(1 * 15), height: 30 + CGFloat(1 * 15))
                .scaleEffect(isAnimating ? 1.0 : 0.8)
                .opacity(isAnimating ? 1.0 : 0.3)
                .animation(
                    Animation.easeInOut(duration: 0.8)
                        .repeatForever(autoreverses: true)
                        .delay(Double(1) * 0.2),
                    value: isAnimating
                )
            Circle()
                .stroke(
                    color3.opacity(0.8 - Double(2) * 0.2),
                    lineWidth: 3 - CGFloat(2) * 0.5
                )
                .frame(width: 30 + CGFloat(2 * 15), height: 30 + CGFloat(2 * 15))
                .scaleEffect(isAnimating ? 1.0 : 0.8)
                .opacity(isAnimating ? 1.0 : 0.3)
                .animation(
                    Animation.easeInOut(duration: 0.8)
                        .repeatForever(autoreverses: true)
                        .delay(Double(2) * 0.2),
                    value: isAnimating
                )
        }
        .onAppear {
            isAnimating = true
        }
    }
}

#if DEBUG
struct CallView_Previews: PreviewProvider {
    static var previews: some View {
        CallView(isCallActive: .constant(true))
    }
}
#endif
