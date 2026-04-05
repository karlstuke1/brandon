import Combine
import Foundation

enum AvatarMode: String, Codable {
    case background
    case immersive
}

enum AvatarGesture: String, Codable {
    case none
    case acknowledge
    case think
    case smile
    case laugh
    case shy
}

enum AvatarCameraPreset: String, Codable {
    case fullBody
    case waistUp
    case closeUp
}

struct AvatarExpression: Codable, Equatable {
    var jawOpen: Float = 0
    var mouthFunnel: Float = 0
    var mouthPucker: Float = 0
    var smile: Float = 0
    var blinkLeft: Float = 0
    var blinkRight: Float = 0
    var browInnerUp: Float = 0
    var eyeContact: Float = 1
}

struct AvatarAnimationFrame: Codable, Equatable {
    var mode: AvatarMode
    var phase: AvatarConversationPhase
    var speakingAmplitude: Float
    var gesture: AvatarGesture
    var affect: String
    var cameraPreset: AvatarCameraPreset
    var expression: AvatarExpression
    var updatedAtMillis: Int64

    static func == (lhs: AvatarAnimationFrame, rhs: AvatarAnimationFrame) -> Bool {
        lhs.mode == rhs.mode
            && lhs.phase == rhs.phase
            && lhs.speakingAmplitude == rhs.speakingAmplitude
            && lhs.gesture == rhs.gesture
            && lhs.affect == rhs.affect
            && lhs.cameraPreset == rhs.cameraPreset
            && lhs.expression == rhs.expression
    }
}

@MainActor
final class AvatarOrchestrator: ObservableObject {
    static let shared = AvatarOrchestrator()

    @Published private(set) var isCallPresented = false
    @Published private(set) var mode: AvatarMode = .background
    @Published private(set) var phase: AvatarConversationPhase = .listening
    @Published private(set) var speakingAmplitude: Float = 0
    @Published private(set) var affect: String = "warm"
    @Published private(set) var gesture: AvatarGesture = .none
    @Published private(set) var cameraPreset: AvatarCameraPreset = .waistUp

    private var cancellables = Set<AnyCancellable>()
    private var frameTimer: Timer?
    private var lastFrame: AvatarAnimationFrame?

    private var chatPhase: AvatarConversationPhase = .listening
    private var semanticAffect = "warm"
    private var semanticCameraPreset: AvatarCameraPreset = .waistUp
    private var transientGesture: AvatarGesture = .none
    private var transientGestureUntil: Date?
    private var syntheticSpeechUntil: Date?
    private var callOverridePhase: AvatarConversationPhase?
    private var lastLiveSpeechAt: Date?
    private var latestAssistantText = ""

    private var nextBlinkAt = Date().addingTimeInterval(2.8)
    private var blinkStartedAt: Date?
    private var blinkDuration: TimeInterval = 0.12
    private let liveSpeechHoldSeconds: TimeInterval = 0.22

    private init() {
        subscribeToVoicePipelines()
        startFrameLoopIfNeeded()
    }

    func activateStage() {
        UnityAvatarBridge.shared.prepareBeachGirlExperience()
        startFrameLoopIfNeeded()
    }

    func presentCallOverlay() {
        isCallPresented = true
        mode = .immersive
        beginDialing()
        UnityAvatarBridge.shared.prepareBeachGirlExperience()
        UnityAvatarBridge.shared.resetCameraOrbit()
    }

    func dismissCallOverlay() {
        isCallPresented = false
        mode = .background
        callOverridePhase = nil
        chatPhase = .listening
        lastLiveSpeechAt = nil
        UnityAvatarBridge.shared.resetCameraOrbit()
    }

    func beginDialing() {
        callOverridePhase = .dialing
    }

    func handleUserMessage(_ text: String) {
        chatPhase = .thinking
        semanticAffect = "curious"
        semanticCameraPreset = .waistUp
        transientGesture = .acknowledge
        transientGestureUntil = Date().addingTimeInterval(1.1)
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            speakingAmplitude = 0
        }
    }

    func handleAssistantThinkingStarted() {
        chatPhase = .thinking
        semanticAffect = "thoughtful"
        semanticCameraPreset = .closeUp
        transientGesture = .think
        transientGestureUntil = Date().addingTimeInterval(1.6)
    }

    func handleAssistantResponseReceived(_ text: String) {
        latestAssistantText = text
        let directive = inferDirective(from: text)
        semanticAffect = directive.affect
        semanticCameraPreset = directive.cameraPreset
        transientGesture = directive.gesture
        transientGestureUntil = Date().addingTimeInterval(1.9)

        chatPhase = .listening
        if shouldUseSyntheticSpeechFallback {
            startSyntheticSpeech(for: text)
        }
    }

    func handleConversationError(_ message: String) {
        if !message.isEmpty {
            semanticAffect = "concerned"
        }
        chatPhase = .error
        transientGesture = .none
        transientGestureUntil = nil
    }

    func markSceneInteraction() {
        if !isCallPresented {
            semanticCameraPreset = .waistUp
        }
    }

    func captureCurrentSceneViewAsDefault() {
    }

    private func subscribeToVoicePipelines() {
        ElevenLabsSDKManager.shared.$connectionState
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                guard let self else { return }
                switch state {
                case .connecting:
                    self.callOverridePhase = .connecting
                    self.lastLiveSpeechAt = nil
                case .connected:
                    self.callOverridePhase = nil
                case .disconnected:
                    self.lastLiveSpeechAt = nil
                    if !self.isCallPresented {
                        self.callOverridePhase = nil
                    }
                case .error:
                    self.callOverridePhase = .error
                    self.semanticAffect = "concerned"
                    self.lastLiveSpeechAt = nil
                }
            }
            .store(in: &cancellables)

        TextToSpeechService.shared.$isSpeakingActive
            .receive(on: RunLoop.main)
            .sink { [weak self] isSpeaking in
                guard let self else { return }
                if isSpeaking {
                    self.transientGesture = .smile
                    self.transientGestureUntil = Date().addingTimeInterval(0.8)
                }
            }
            .store(in: &cancellables)

        Publishers.CombineLatest(
            ElevenLabsSDKManager.shared.$agentCue.removeDuplicates(),
            ElevenLabsSDKManager.shared.$agentTranscript.removeDuplicates()
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] cue, transcript in
            guard let self else { return }
            self.applyLiveCallDirective(cue: cue, transcript: transcript)
        }
        .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .ttsPlaybackFailed)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, !self.latestAssistantText.isEmpty, !self.isCallPresented else { return }
                self.startSyntheticSpeech(for: self.latestAssistantText)
            }
            .store(in: &cancellables)
    }

    private func startFrameLoopIfNeeded() {
        guard frameTimer == nil else { return }

        frameTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 24.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        frameTimer?.tolerance = 1.0 / 48.0
    }

    private func tick() {
        updateBlinkState()

        let frame = buildFrame(at: Date())
        phase = frame.phase
        speakingAmplitude = frame.speakingAmplitude
        affect = frame.affect
        gesture = frame.gesture
        cameraPreset = frame.cameraPreset
        mode = frame.mode

        guard frame != lastFrame else { return }
        lastFrame = frame
        UnityAvatarBridge.shared.applyAnimationFrame(frame)
    }

    private func buildFrame(at now: Date) -> AvatarAnimationFrame {
        let frameMode: AvatarMode = isCallPresented ? .immersive : .background

        let computedPhase: AvatarConversationPhase
        let computedAmplitude: Float

        if frameMode == .immersive || ElevenLabsSDKManager.shared.isCallActive || callOverridePhase != nil {
            let callState = ElevenLabsSDKManager.shared.connectionState
            switch callState {
            case .error:
                lastLiveSpeechAt = nil
                computedPhase = .error
                computedAmplitude = 0
            case .connecting:
                lastLiveSpeechAt = nil
                computedPhase = .connecting
                computedAmplitude = 0
            case .connected:
                let liveAmplitude = Float(min(max(ElevenLabsSDKManager.shared.agentOutputVolume, 0), 1))
                if liveAmplitude > 0.05 {
                    lastLiveSpeechAt = now
                    computedPhase = .speaking
                    computedAmplitude = liveAmplitude
                } else if let lastLiveSpeechAt,
                          now.timeIntervalSince(lastLiveSpeechAt) < liveSpeechHoldSeconds {
                    computedPhase = .speaking
                    computedAmplitude = 0.06
                } else if !ElevenLabsSDKManager.shared.userTranscript.isEmpty {
                    computedPhase = .thinking
                    computedAmplitude = 0
                } else {
                    computedPhase = .listening
                    computedAmplitude = 0
                }
            case .disconnected:
                lastLiveSpeechAt = nil
                computedPhase = callOverridePhase ?? (isCallPresented ? .dialing : .listening)
                computedAmplitude = 0
            }
        } else if TextToSpeechService.shared.isSpeakingActive {
            lastLiveSpeechAt = nil
            computedPhase = .speaking
            computedAmplitude = max(TextToSpeechService.shared.currentAmplitude, 0.06)
        } else if let until = syntheticSpeechUntil, now < until {
            lastLiveSpeechAt = nil
            computedPhase = .speaking
            computedAmplitude = syntheticAmplitude(at: now, until: until)
        } else {
            lastLiveSpeechAt = nil
            computedPhase = chatPhase == .error ? .error : chatPhase
            computedAmplitude = 0
        }

        let computedGesture = (transientGestureUntil ?? .distantPast) > now ? transientGesture : .none
        let computedAffect = affectForPhase(computedPhase)
        let computedPreset = cameraPresetForPhase(computedPhase, mode: frameMode)
        let expression = buildExpression(
            phase: computedPhase,
            affect: computedAffect,
            amplitude: computedAmplitude,
            now: now
        )

        return AvatarAnimationFrame(
            mode: frameMode,
            phase: computedPhase,
            speakingAmplitude: computedAmplitude,
            gesture: computedGesture,
            affect: computedAffect,
            cameraPreset: computedPreset,
            expression: expression,
            updatedAtMillis: Int64(now.timeIntervalSince1970 * 1000)
        )
    }

    private func affectForPhase(_ phase: AvatarConversationPhase) -> String {
        switch phase {
        case .thinking:
            return "thoughtful"
        case .error:
            return "concerned"
        default:
            return semanticAffect
        }
    }

    private func cameraPresetForPhase(_ phase: AvatarConversationPhase, mode: AvatarMode) -> AvatarCameraPreset {
        if mode == .immersive {
            switch phase {
            case .dialing, .connecting:
                return .waistUp
            case .thinking:
                return .closeUp
            default:
                return max(semanticCameraPreset, .waistUp)
            }
        }

        switch phase {
        case .thinking:
            return .closeUp
        case .speaking:
            return semanticCameraPreset
        default:
            return semanticCameraPreset
        }
    }

    private func buildExpression(
        phase: AvatarConversationPhase,
        affect: String,
        amplitude: Float,
        now: Date
    ) -> AvatarExpression {
        let smileBias: Float
        switch affect {
        case "playful":
            smileBias = 0.54
        case "excited":
            smileBias = 0.48
        case "warm":
            smileBias = 0.38
        case "thoughtful":
            smileBias = 0.12
        default:
            smileBias = 0.18
        }

        let blinkValue = blinkAmount(at: now)
        let eyeContact: Float = phase == .thinking ? 0.35 : 0.92
        let brow: Float = phase == .thinking ? 0.42 : 0.1

        return AvatarExpression(
            jawOpen: min(1, amplitude * 1.05),
            mouthFunnel: min(1, amplitude * 0.18),
            mouthPucker: affect == "shy" ? 0.22 : min(1, amplitude * 0.08),
            smile: min(1, smileBias + (amplitude * 0.16)),
            blinkLeft: blinkValue,
            blinkRight: blinkValue,
            browInnerUp: brow,
            eyeContact: eyeContact
        )
    }

    private func syntheticAmplitude(at now: Date, until: Date) -> Float {
        let total = max(0.4, until.timeIntervalSince1970 - now.timeIntervalSince1970)
        let t = Float((now.timeIntervalSince1970 * 6).truncatingRemainder(dividingBy: 1))
        let wave = abs(sinf(t * .pi * 2))
        return max(0.12, min(0.56, 0.18 + (wave * 0.32) + Float(total * 0.02)))
    }

    private func startSyntheticSpeech(for text: String) {
        let wordCount = max(3, text.split(whereSeparator: \.isWhitespace).count)
        let duration = min(7.5, max(1.6, Double(wordCount) * 0.22))
        syntheticSpeechUntil = Date().addingTimeInterval(duration)
        chatPhase = .listening
    }

    private func updateBlinkState() {
        let now = Date()

        if let startedAt = blinkStartedAt,
           now.timeIntervalSince(startedAt) >= blinkDuration {
            blinkStartedAt = nil
        }

        if blinkStartedAt == nil, now >= nextBlinkAt {
            blinkStartedAt = now
            nextBlinkAt = now.addingTimeInterval(Double.random(in: 2.4...5.6))
        }
    }

    private func blinkAmount(at now: Date) -> Float {
        guard let startedAt = blinkStartedAt else { return 0 }
        let progress = min(1, max(0, now.timeIntervalSince(startedAt) / blinkDuration))
        let mirrored = progress <= 0.5 ? progress * 2 : (1 - progress) * 2
        return Float(max(0, min(1, mirrored)))
    }

    private func inferDirective(from text: String) -> (affect: String, gesture: AvatarGesture, cameraPreset: AvatarCameraPreset) {
        let lowercased = text.lowercased()

        if lowercased.contains("missed you")
            || lowercased.contains("come here")
            || lowercased.contains("baby")
            || lowercased.contains("kiss")
            || lowercased.contains("hold you") {
            return ("warm", .smile, .closeUp)
        }

        if lowercased.contains("haha")
            || lowercased.contains("lol")
            || lowercased.contains("tease")
            || lowercased.contains("play")
            || lowercased.contains("😉")
            || lowercased.contains("😏") {
            return ("playful", .laugh, .closeUp)
        }

        if lowercased.contains("wait until")
            || lowercased.contains("can't wait")
            || lowercased.contains("so excited")
            || lowercased.contains("omg")
            || lowercased.contains("amazing") {
            return ("excited", .smile, .waistUp)
        }

        if lowercased.contains("let me think")
            || lowercased.contains("i think")
            || lowercased.contains("maybe")
            || lowercased.contains("hmm") {
            return ("thoughtful", .think, .closeUp)
        }

        return ("warm", .smile, .waistUp)
    }

    private func applyLiveCallDirective(cue: String, transcript: String) {
        guard ElevenLabsSDKManager.shared.isCallActive else {
            return
        }

        let fallback = inferDirective(from: transcript)
        semanticAffect = affect(for: cue, fallback: fallback.affect)
        semanticCameraPreset = cameraPreset(for: cue, fallback: fallback.cameraPreset)
        transientGesture = gesture(for: cue, fallback: fallback.gesture)
        transientGestureUntil = Date().addingTimeInterval(cue == "pause" ? 0.35 : 0.9)
    }

    private func affect(for cue: String, fallback: String) -> String {
        switch cue {
        case "question", "curious":
            return "thoughtful"
        case "playful", "laughing":
            return "playful"
        case "flirty", "teasing":
            return "warm"
        case "affirmation", "greeting", "reassuring":
            return "warm"
        default:
            return fallback
        }
    }

    private func gesture(for cue: String, fallback: AvatarGesture) -> AvatarGesture {
        switch cue {
        case "question", "curious":
            return .think
        case "playful", "laughing":
            return .laugh
        case "flirty", "teasing", "affirmation", "greeting", "reassuring":
            return .smile
        case "pause":
            return .none
        default:
            return fallback
        }
    }

    private func cameraPreset(for cue: String, fallback: AvatarCameraPreset) -> AvatarCameraPreset {
        switch cue {
        case "question", "curious", "flirty":
            return .closeUp
        case "playful", "laughing":
            return .waistUp
        default:
            return fallback
        }
    }

    private var shouldUseSyntheticSpeechFallback: Bool {
        !PreferenceStore.shared.prefersVoiceOnly
            || PreferenceStore.shared.disableRemoteTTS
            || !UserDefaults.standard.bool(forKey: "hasSeenIntroVideo")
    }
}

private func max(_ lhs: AvatarCameraPreset, _ rhs: AvatarCameraPreset) -> AvatarCameraPreset {
    let order: [AvatarCameraPreset] = [.closeUp, .waistUp, .fullBody]
    let lhsIndex = order.firstIndex(of: lhs) ?? 0
    let rhsIndex = order.firstIndex(of: rhs) ?? 0
    return lhsIndex > rhsIndex ? lhs : rhs
}
