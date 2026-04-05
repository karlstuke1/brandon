//
//  ElevenLabsSDKManager.swift
//  app
//
//  KI-style voice call manager adapted to the current ElevenLabs SDK.
//

import AVFoundation
import ElevenLabsSDK
import Foundation
import StoreKit
import SwiftUI
import UIKit

struct ElevenLabsAPI {
    struct SignedURLResponse: Decodable {
        let signed_url: String
    }

    static func fetchSignedURL(agentId: String, apiKey: String) async throws -> String {
        var request = URLRequest(
            url: URL(string: "https://api.elevenlabs.io/v1/convai/conversation/get_signed_url?agent_id=\(agentId)")!
        )
        request.httpMethod = "GET"
        request.addValue(apiKey, forHTTPHeaderField: "xi-api-key")
        request.addValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        guard httpResponse.statusCode == 200 else {
            if let errorString = String(data: data, encoding: .utf8) {
                print("Failed to get signed URL: \(errorString)")
            }
            throw URLError(.badServerResponse)
        }

        let signedResponse = try JSONDecoder().decode(SignedURLResponse.self, from: data)
        return signedResponse.signed_url
    }
}

enum VoiceCallError: LocalizedError {
    case microphonePermissionDenied

    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Microphone access is required for voice calls."
        }
    }
}

@MainActor
final class ElevenLabsSDKManager: NSObject, ObservableObject {
    static let shared = ElevenLabsSDKManager()

    private static let firstCallReviewSentence =
        "Hey baby, before we get even closer, could you do me a quick favor and review me in the App Store?"
    private static let reviewPromptDelayNs: UInt64 = 4_180_000_000

    @Published var isCallActive = false
    @Published var isConnecting = false
    @Published var errorMessage: String?
    @Published var userTranscript = ""
    @Published var agentTranscript = ""
    @Published var agentOutputVolume: Double = 0
    @Published var connectionState: ConnectionState = .disconnected
    @Published private(set) var isMuted = false
    @Published private(set) var agentCue = "none"
    @Published private(set) var agentEmphasis: Float = 0
    @Published private(set) var agentMessageRevision: Int64 = 0

    enum ConnectionState: Equatable {
        case disconnected
        case connecting
        case connected
        case error(String)
    }

    private struct EndedConversationSnapshot {
        let messages: [ChatMessage]
        let latestUserTranscript: String
        let latestAgentTranscript: String
    }

    private var conversation: ElevenLabsSDK.Conversation?
    private let configService = ConfigurationService.shared
    private let defaults = UserDefaults.standard
    private let callStartCountKey = "ElevenLabsSDKManager.callStartCount"
    private let reviewPromptShownKey = "ElevenLabsSDKManager.reviewPromptShown"
    private let voiceUserIdKey = "ElevenLabsSDKManager.voiceUserId"

    private var conversationMessages: [ChatMessage] = []
    private var currentPhase: AvatarConversationPhase = .disconnected
    private var didFinalizeCurrentConversation = false
    private var isFirstCallConversation = false
    private var didInjectFirstCallReviewCue = false
    private var didDetectReviewSentenceInTranscript = false
    private var didTriggerReviewForCurrentConversation = false
    private var pendingReviewPromptTask: Task<Void, Never>?
    private var pendingSummaryTask: Task<Void, Never>?
    private var alignmentRevision: Int64 = 0

    private override init() {
        super.init()
    }

    func startConversation(agentId: String) {
        guard conversation == nil else {
            return
        }

        prepareForNewConversation()
        publishState(phase: .dialing, isCallActive: true, errorMessage: nil)

        Task {
            do {
                try await setupAndStartConversation(agentId: agentId)
            } catch {
                handleConversationError("Failed to start conversation: \(error.localizedDescription)")
            }
        }
    }

    func endConversation() {
        let activeConversation = conversation
        finalizeConversation(phase: .disconnected, errorMessage: nil)
        activeConversation?.endSession()
        deactivateAudioSession()
    }

    private func setupAndStartConversation(agentId: String) async throws {
        let granted = await requestAudioPermissions()
        guard granted else {
            throw VoiceCallError.microphonePermissionDenied
        }

        try configureAudioSession()

        var callbacks = ElevenLabsSDK.Callbacks()

        callbacks.onConnect = { [weak self] conversationId in
            Task { @MainActor in
                self?.handleConnect(conversationId: conversationId)
            }
        }

        callbacks.onDisconnect = { [weak self] in
            Task { @MainActor in
                self?.finalizeConversation(phase: .disconnected, errorMessage: nil)
            }
        }

        callbacks.onMessage = { [weak self] message, role in
            Task { @MainActor in
                self?.handleMessage(message, role: role)
            }
        }

        callbacks.onError = { [weak self] error, _ in
            Task { @MainActor in
                self?.handleConversationError("Conversation error: \(error)")
            }
        }

        callbacks.onStatusChange = { [weak self] status in
            Task { @MainActor in
                self?.handleStatusChange(status)
            }
        }

        callbacks.onModeChange = { [weak self] mode in
            Task { @MainActor in
                self?.handleModeChange(mode)
            }
        }

        callbacks.onVolumeUpdate = { [weak self] volume in
            Task { @MainActor in
                self?.agentOutputVolume = min(max(Double(volume), 0), 1)
                self?.publishState(
                    phase: self?.currentPhase ?? .listening,
                    isCallActive: self?.isCallActive ?? false,
                    errorMessage: self?.errorMessage
                )
            }
        }

        callbacks.onAudioAlignment = { [weak self] alignment in
            Task { @MainActor in
                self?.handleAudioAlignment(alignment)
            }
        }

        let dynamicVariables = buildDynamicVariables()
        let startedConversation = try await startSession(
            agentId: agentId,
            callbacks: callbacks,
            dynamicVariables: dynamicVariables
        )

        conversation = startedConversation
        isFirstCallConversation = recordCallStarted()
        injectFirstCallReviewCueIfNeeded()
        publishState(phase: .connecting, isCallActive: true, errorMessage: nil)
    }

    private func startSession(
        agentId: String,
        callbacks: ElevenLabsSDK.Callbacks,
        dynamicVariables: [String: ElevenLabsSDK.DynamicVariableValue]
    ) async throws -> ElevenLabsSDK.Conversation {
        let apiKey = configService.getElevenLabsAPIKey()

        do {
            let signedUrl = try await ElevenLabsAPI.fetchSignedURL(agentId: agentId, apiKey: apiKey)
            let config = ElevenLabsSDK.SessionConfig(
                signedUrl: signedUrl,
                dynamicVariables: dynamicVariables
            )
            return try await ElevenLabsSDK.Conversation.startSession(config: config, callbacks: callbacks)
        } catch {
            let fallbackConfig = ElevenLabsSDK.SessionConfig(
                agentId: agentId,
                dynamicVariables: dynamicVariables
            )
            return try await ElevenLabsSDK.Conversation.startSession(
                config: fallbackConfig,
                callbacks: callbacks
            )
        }
    }

    private func handleConnect(conversationId: String) {
        print("ElevenLabsSDK connected with ID: \(conversationId)")
        publishState(phase: .listening, isCallActive: true, errorMessage: nil)
        injectPreferredLanguageContextIfNeeded()
        injectFirstCallReviewCueIfNeeded()
    }

    private func handleStatusChange(_ status: ElevenLabsSDK.Status) {
        switch status {
        case .connecting:
            publishState(phase: .connecting, isCallActive: true, errorMessage: nil)
        case .connected:
            publishState(phase: currentPhase == .disconnected ? .listening : currentPhase, isCallActive: true, errorMessage: nil)
        case .disconnecting:
            isConnecting = false
        case .disconnected:
            finalizeConversation(phase: .disconnected, errorMessage: nil)
        }
    }

    private func handleModeChange(_ mode: ElevenLabsSDK.Mode) {
        switch mode {
        case .speaking:
            publishState(phase: .speaking, isCallActive: true, errorMessage: nil)
        case .listening:
            let nextPhase: AvatarConversationPhase
            if !userTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && agentTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            {
                nextPhase = .thinking
            } else {
                nextPhase = .listening
            }

            publishState(phase: nextPhase, isCallActive: true, errorMessage: nil)
            triggerDeferredReviewPromptIfNeeded(for: nextPhase)
        }
    }

    private func handleMessage(_ message: String, role: ElevenLabsSDK.Role) {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }

        switch role {
        case .user:
            userTranscript = trimmed
            recordConversationMessage(role: .user, content: trimmed)
            if currentPhase != .speaking {
                publishState(phase: .thinking, isCallActive: true, errorMessage: nil)
            } else {
                publishState(phase: currentPhase, isCallActive: true, errorMessage: nil)
            }

        case .ai:
            if trimmed != agentTranscript {
                agentMessageRevision += 1
            }
            agentTranscript = trimmed
            recordConversationMessage(role: .assistant, content: trimmed)
            triggerSystemReviewIfAgentAskedForIt(transcript: trimmed)
            publishState(
                phase: currentPhase == .speaking ? .speaking : .listening,
                isCallActive: true,
                errorMessage: nil
            )
        }
    }

    private func handleConversationError(_ message: String) {
        let activeConversation = conversation
        finalizeConversation(phase: .error, errorMessage: message)
        activeConversation?.endSession()
        deactivateAudioSession()
    }

    private func publishState(
        phase: AvatarConversationPhase,
        isCallActive: Bool,
        errorMessage: String?
    ) {
        currentPhase = phase
        self.isCallActive = isCallActive
        self.errorMessage = errorMessage

        switch phase {
        case .dialing, .connecting:
            isConnecting = true
            connectionState = .connecting
        case .error:
            isConnecting = false
            connectionState = .error(errorMessage ?? "Voice call failed.")
        case .disconnected:
            isConnecting = false
            connectionState = .disconnected
            agentOutputVolume = 0
        default:
            isConnecting = false
            connectionState = .connected
        }

        if !isCallActive {
            agentOutputVolume = 0
            isMuted = false
        }

        agentCue = resolveAgentCue(
            phase: phase.rawValue,
            transcript: agentTranscript,
            isCallActive: isCallActive
        )
        agentEmphasis = resolveEmphasis(phase: phase.rawValue, transcript: agentTranscript)

        UnityAvatarBridge.shared.applyCallState(
            phase: phase,
            speakingLevel: agentOutputVolume,
            isCallActive: isCallActive,
            isMuted: isMuted,
            userTranscript: userTranscript,
            agentTranscript: agentTranscript,
            agentCue: agentCue,
            agentMessageRevision: agentMessageRevision,
            emphasis: agentEmphasis,
            errorMessage: errorMessage
        )
    }

    private func prepareForNewConversation() {
        pendingReviewPromptTask?.cancel()
        pendingReviewPromptTask = nil
        pendingSummaryTask?.cancel()
        pendingSummaryTask = nil

        conversation = nil
        conversationMessages.removeAll()
        currentPhase = .disconnected
        didFinalizeCurrentConversation = false
        isFirstCallConversation = false
        didInjectFirstCallReviewCue = false
        didDetectReviewSentenceInTranscript = false
        didTriggerReviewForCurrentConversation = false
        agentMessageRevision = 0
        isMuted = false
        agentCue = "none"
        agentEmphasis = 0
        alignmentRevision = 0
        errorMessage = nil
        userTranscript = ""
        agentTranscript = ""
        agentOutputVolume = 0
        isCallActive = false
        isConnecting = false
        connectionState = .disconnected
    }

    private func finalizeConversation(
        phase: AvatarConversationPhase,
        errorMessage: String?
    ) {
        guard !didFinalizeCurrentConversation else {
            return
        }

        didFinalizeCurrentConversation = true

        let snapshot = EndedConversationSnapshot(
            messages: conversationMessages,
            latestUserTranscript: userTranscript,
            latestAgentTranscript: agentTranscript
        )

        pendingReviewPromptTask?.cancel()
        pendingReviewPromptTask = nil
        conversation = nil

        publishState(phase: phase, isCallActive: false, errorMessage: errorMessage)
        scheduleConversationSummaryIfNeeded(from: snapshot)
        deactivateAudioSession()
    }

    private func recordConversationMessage(role: ChatMessage.Role, content: String) {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }

        if let lastMessage = conversationMessages.last, lastMessage.role == role {
            conversationMessages[conversationMessages.count - 1] = ChatMessage(
                id: lastMessage.id,
                role: role,
                content: trimmed,
                mediaAttachment: lastMessage.mediaAttachment,
                createdAt: lastMessage.createdAt,
                replyTo: lastMessage.replyTo
            )
            return
        }

        conversationMessages.append(ChatMessage(role: role, content: trimmed))
    }

    private func handleAudioAlignment(_ alignment: ElevenLabsSDK.AudioAlignment) {
        alignmentRevision += 1
        let firstStartMs = alignment.charStartTimesMs.first ?? 0
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let payload = AvatarAudioAlignmentPayload(
            baseWallClockMs: nowMs - Int64(firstStartMs),
            chars: alignment.chars,
            charStartTimesMs: alignment.charStartTimesMs,
            charDurationsMs: alignment.charDurationsMs,
            revision: alignmentRevision
        )
        UnityAvatarBridge.shared.applyAudioAlignment(payload)
    }

    private func buildDynamicVariables() -> [String: ElevenLabsSDK.DynamicVariableValue] {
        let profile = PreferenceStore.shared.loadFanProfile()
        let section = FanProfileContextFormatter.buildSection(from: profile)
        let notes = profile?.notes.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let preferredLanguage = PreferenceStore.shared.primaryLanguage

        var variables: [String: ElevenLabsSDK.DynamicVariableValue] = [
            "voice_user_id": .string(voiceUserId)
        ]

        if !section.isEmpty {
            variables["fan_profile_section"] = .string(section)
        }

        if !notes.isEmpty {
            variables["fan_profile_summary"] = .string(notes)
            variables["profile_notes"] = .string(notes)
        }

        if let profile, !profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            variables["fan_name"] = .string(profile.name)
        }

        if let preferredLanguage {
            variables["preferred_language"] = .string(preferredLanguage.displayName)
            variables["preferred_language_code"] = .string(preferredLanguage.rawValue)
        }

        return variables
    }

    private func injectPreferredLanguageContextIfNeeded() {
        guard let conversation else {
            return
        }

        guard let preferredLanguage = PreferenceStore.shared.primaryLanguage else {
            return
        }

        conversation.sendContextualUpdate(preferredLanguage.voiceContextInstruction)
    }

    private func injectFirstCallReviewCueIfNeeded() {
        guard isFirstCallConversation else {
            return
        }

        guard !didInjectFirstCallReviewCue else {
            return
        }

        guard let conversation else {
            return
        }

        didInjectFirstCallReviewCue = true
        let context = """
        This is the user's first voice call. Early in the conversation, say this exact sentence once and only once without paraphrasing: "\(Self.firstCallReviewSentence)". After you say it, continue the conversation naturally.
        """
        conversation.sendContextualUpdate(context)
    }

    private func triggerSystemReviewIfAgentAskedForIt(transcript: String) {
        guard isFirstCallConversation else {
            return
        }

        guard !didTriggerReviewForCurrentConversation else {
            return
        }

        let normalizedExpected = normalizeReviewPhrase(Self.firstCallReviewSentence)
        let normalizedTranscript = normalizeReviewPhrase(transcript)
        guard normalizedTranscript.contains(normalizedExpected) else {
            return
        }

        didDetectReviewSentenceInTranscript = true
        scheduleReviewPromptIfNeeded()
    }

    private func scheduleReviewPromptIfNeeded() {
        guard pendingReviewPromptTask == nil else {
            return
        }

        pendingReviewPromptTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.reviewPromptDelayNs)
            guard !Task.isCancelled else {
                return
            }

            await MainActor.run {
                self?.pendingReviewPromptTask = nil
                self?.presentSystemReviewIfEligible()
            }
        }
    }

    private func triggerDeferredReviewPromptIfNeeded(for phase: AvatarConversationPhase) {
        guard didDetectReviewSentenceInTranscript else {
            return
        }

        guard !didTriggerReviewForCurrentConversation else {
            return
        }

        guard phase != .speaking else {
            return
        }

        pendingReviewPromptTask?.cancel()
        pendingReviewPromptTask = nil
        presentSystemReviewIfEligible()
    }

    private func presentSystemReviewIfEligible() {
        guard !didTriggerReviewForCurrentConversation else {
            return
        }

        guard !defaults.bool(forKey: reviewPromptShownKey) else {
            didTriggerReviewForCurrentConversation = true
            return
        }

        guard let scene = activeWindowScene() else {
            return
        }

        didTriggerReviewForCurrentConversation = true
        defaults.set(true, forKey: reviewPromptShownKey)

        if #available(iOS 18.0, *) {
            AppStore.requestReview(in: scene)
        } else {
            SKStoreReviewController.requestReview(in: scene)
        }
    }

    private func scheduleConversationSummaryIfNeeded(from snapshot: EndedConversationSnapshot) {
        let messages = buildSummaryMessages(from: snapshot)
        guard !messages.isEmpty else {
            return
        }

        pendingSummaryTask?.cancel()
        pendingSummaryTask = Task {
            do {
                let updatedProfile = try await VoiceCallSummaryService.shared.updateFanProfileSummary(with: messages)
                print("Voice call summary saved, notes length: \(updatedProfile.notes.count)")
            } catch {
                print("Voice call summary failed: \(error.localizedDescription)")
            }
        }
    }

    private func buildSummaryMessages(from snapshot: EndedConversationSnapshot) -> [ChatMessage] {
        let trimmedMessages = snapshot.messages.filter {
            !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if !trimmedMessages.isEmpty {
            return trimmedMessages
        }

        var fallback: [ChatMessage] = []
        let trimmedUser = snapshot.latestUserTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAgent = snapshot.latestAgentTranscript.trimmingCharacters(in: .whitespacesAndNewlines)

        if !trimmedUser.isEmpty {
            fallback.append(ChatMessage(role: .user, content: trimmedUser))
        }

        if !trimmedAgent.isEmpty {
            fallback.append(ChatMessage(role: .assistant, content: trimmedAgent))
        }

        return fallback
    }

    private func requestAudioPermissions() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    private func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord,
            mode: .voiceChat,
            options: [.allowBluetooth, .allowBluetoothA2DP, .defaultToSpeaker]
        )
        try session.setPreferredSampleRate(48_000)
        try session.setPreferredIOBufferDuration(0.005)
        try session.setActive(true, options: [])
    }

    private func deactivateAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func recordCallStarted() -> Bool {
        let isFirstCall = defaults.integer(forKey: callStartCountKey) == 0
        defaults.set(defaults.integer(forKey: callStartCountKey) + 1, forKey: callStartCountKey)
        return isFirstCall
    }

    private var voiceUserId: String {
        if let existing = defaults.string(forKey: voiceUserIdKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !existing.isEmpty
        {
            return existing
        }

        let generated = UUID().uuidString.lowercased()
        defaults.set(generated, forKey: voiceUserIdKey)
        return generated
    }

    private func resolveAgentCue(phase: String, transcript: String, isCallActive: Bool) -> String {
        guard isCallActive else {
            return "none"
        }

        if phase == AvatarConversationPhase.thinking.rawValue {
            return "pause"
        }

        let foldedTranscript = foldTranscript(transcript)
        if foldedTranscript.isEmpty {
            return phase == AvatarConversationPhase.speaking.rawValue ? "none" : "pause"
        }

        if containsAny(in: foldedTranscript, tokens: [
            "?",
            "why", "how", "what", "when", "where", "would", "could", "tell me", "do you"
        ]) {
            return "question"
        }

        if containsAny(in: foldedTranscript, tokens: [
            "hello", "hi", "hey", "good morning", "good evening", "good night", "nice to hear"
        ]) {
            return "greeting"
        }

        if containsAny(in: foldedTranscript, tokens: [
            "haha", "hehe", "hihi", "lol", "giggle", "laugh"
        ]) {
            return "laughing"
        }

        if containsAny(in: foldedTranscript, tokens: [
            "tease", "naughty", "caught you"
        ]) {
            return "teasing"
        }

        if containsAny(in: foldedTranscript, tokens: [
            "play", "fun", "wink", "grin"
        ]) {
            return "playful"
        }

        if containsAny(in: foldedTranscript, tokens: [
            "cute", "beautiful", "gorgeous", "missed", "darling", "sweet", "adorable", "baby"
        ]) {
            return "flirty"
        }

        if containsAny(in: foldedTranscript, tokens: [
            "it's okay", "its okay", "don't worry", "dont worry", "take your time", "i'm here", "im here"
        ]) {
            return "reassuring"
        }

        if containsAny(in: foldedTranscript, tokens: [
            "yes", "exactly", "of course", "absolutely", "sure"
        ]) {
            return "affirmation"
        }

        if containsAny(in: foldedTranscript, tokens: [
            "tell me more", "more about", "interesting"
        ]) {
            return "curious"
        }

        return "none"
    }

    private func resolveEmphasis(phase: String, transcript: String) -> Float {
        guard phase == AvatarConversationPhase.speaking.rawValue else {
            return 0
        }

        let foldedTranscript = foldTranscript(transcript)
        let cue = resolveAgentCue(phase: phase, transcript: transcript, isCallActive: true)
        var emphasis: Float = 0.12

        if foldedTranscript.contains("!") {
            emphasis += 0.18
        }

        if foldedTranscript.contains("?") {
            emphasis += 0.14
        }

        if containsAny(in: foldedTranscript, tokens: [
            "really", "very", "totally", "absolutely", "so "
        ]) {
            emphasis += 0.18
        }

        if containsAny(in: foldedTranscript, tokens: [
            "yes", "exactly"
        ]) {
            emphasis += 0.08
        }

        if cue == "question"
            || cue == "flirty"
            || cue == "teasing"
            || cue == "playful"
            || cue == "laughing"
        {
            emphasis += 0.08
        }

        return min(max(emphasis, 0), 1)
    }

    private func normalizeReviewPhrase(_ text: String) -> String {
        let punctuation = CharacterSet(charactersIn: " \n\r\t؟?！!。．、,，…・'\"")
        let scalars = text.unicodeScalars.filter { !punctuation.contains($0) }
        return String(String.UnicodeScalarView(scalars)).lowercased()
    }

    private func foldTranscript(_ transcript: String) -> String {
        transcript
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "ä", with: "ae")
            .replacingOccurrences(of: "ö", with: "oe")
            .replacingOccurrences(of: "ü", with: "ue")
            .replacingOccurrences(of: "ß", with: "ss")
    }

    private func containsAny(in haystack: String, tokens: [String]) -> Bool {
        tokens.contains(where: { haystack.contains($0) })
    }

    private func activeWindowScene() -> UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })
    }
}
