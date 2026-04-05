//
//  UnityAvatarBridge.swift
//  app
//
//  Native bridge for the Beach Girl Unity spike.
//

import Combine
import Darwin
import Foundation

struct AvatarExperienceConfiguration: Codable, Equatable {
    let sceneName: String
    let scenePath: String
    let preferredPrefabName: String
    let preferredPrefabPath: String
    let bridgeObjectName: String
    let bridgeComponentName: String
    let experienceLabel: String

    static let beachGirlSpike = AvatarExperienceConfiguration(
        sceneName: "LolaStage",
        scenePath: "Assets/Codex/Scenes/LolaStage.unity",
        preferredPrefabName: "SK_LOLA_PERFORMANCE Blue",
        preferredPrefabPath: "Assets/Ida Faber/KPOP Lola/Prefabs/SK_LOLA_PERFORMANCE Blue.prefab",
        bridgeObjectName: "AvatarBridge",
        bridgeComponentName: "AvatarBridgeReceiver",
        experienceLabel: "Lola Spike"
    )
}

enum AvatarConversationPhase: String, Codable, Equatable {
    case dialing
    case connecting
    case listening
    case thinking
    case speaking
    case disconnected
    case error
}

struct AvatarExperienceState: Codable, Equatable {
    let sceneName: String
    let preferredPrefabName: String
    let phase: AvatarConversationPhase
    let speakingLevel: Double
    let isCallActive: Bool
    let isMuted: Bool
    let userTranscript: String
    let agentTranscript: String
    let agentCue: String
    let agentMessageRevision: Int64
    let emphasis: Float
    let errorMessage: String?
    let updatedAtMillis: Int64
}

struct AvatarCameraInteraction: Codable, Equatable {
    let yawDeltaDegrees: Double
    let pitchDeltaDegrees: Double
    let zoomScale: Double
    let resetToDefault: Bool
    let updatedAtMillis: Int64
}

struct AvatarAudioAlignmentPayload: Codable, Equatable {
    let baseWallClockMs: Int64
    let chars: [String]
    let charStartTimesMs: [Int]
    let charDurationsMs: [Int]
    let revision: Int64
}

struct AvatarSpeechUtterancePayload: Codable, Equatable {
    let baseWallClockMs: Int64
    let chars: [String]
    let charStartTimesMs: [Int]
    let charDurationsMs: [Int]
    let revision: Int64
    let averageEnergy: Float
    let leadTimeSeconds: Float
    let valence: Float
}

final class UnityAvatarBridge: ObservableObject {
    static let shared = UnityAvatarBridge()

    @Published private(set) var isUnityRuntimeAvailable = false
    @Published private(set) var isExperienceReady = false
    @Published private(set) var isBridgeReady = false

    private typealias UnitySendMessageFunction =
        @convention(c) (UnsafePointer<CChar>, UnsafePointer<CChar>, UnsafePointer<CChar>) -> Void

    private let configuration = AvatarExperienceConfiguration.beachGirlSpike
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    private var runtimeHandle: UnsafeMutableRawPointer?
    private var cachedSender: UnitySendMessageFunction?
    private lazy var configurationPayload: String = encode(configuration)
    private var lastConfigurationPayload: String?
    private var lastStatePayload: String?
    private var lastAnimationFramePayload: String?
    private var lastAlignmentPayload: String?
    private var pendingConfigurationPayload: String?
    private var pendingStatePayload: String?
    private var pendingAnimationFramePayload: String?
    private var pendingAlignmentPayload: String?
    private var pendingCameraPayload: String?
    private var pendingSpeechUtterancePayload: String?
    private var shouldStopSpeechUtterance = false
    private var bridgeReadyObserver: NSObjectProtocol?
    private var bridgeReadyFallbackWorkItem: DispatchWorkItem?
    // The currently shippable Lola runtime predates the newer frame/audio bridge
    // methods. Keep the host on the older contract until the refreshed Unity
    // export is rebuilt successfully.
    private let usesLegacyLolaRuntime = true

    private init() {
        bridgeReadyObserver = NotificationCenter.default.addObserver(
            forName: .nativeAvatarBridgeReady,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.markBridgeReady()
        }

        NotificationCenter.default.addObserver(
            forName: .nativeAvatarExperienceReady,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.markExperienceReady()
        }
    }

    func prepareBeachGirlExperience() {
        UnityRuntimeManager.shared.startIfNeeded()

        pendingConfigurationPayload = configurationPayload
        scheduleBridgeReadyFallbackIfNeeded()
        flushPendingPayloadsIfPossible()
    }

    func applyCallState(
        phase: AvatarConversationPhase,
        speakingLevel: Double,
        isCallActive: Bool,
        isMuted: Bool = false,
        userTranscript: String,
        agentTranscript: String,
        agentCue: String = "none",
        agentMessageRevision: Int64 = 0,
        emphasis: Float = 0,
        errorMessage: String? = nil
    ) {
        UnityRuntimeManager.shared.startIfNeeded()
        prepareBeachGirlExperience()

        let roundedSpeakingLevel = (speakingLevel * 100).rounded() / 100
        let state = AvatarExperienceState(
            sceneName: configuration.sceneName,
            preferredPrefabName: configuration.preferredPrefabName,
            phase: phase,
            speakingLevel: roundedSpeakingLevel,
            isCallActive: isCallActive,
            isMuted: isMuted,
            userTranscript: userTranscript,
            agentTranscript: agentTranscript,
            agentCue: agentCue,
            agentMessageRevision: agentMessageRevision,
            emphasis: emphasis,
            errorMessage: errorMessage,
            updatedAtMillis: Int64(Date().timeIntervalSince1970 * 1000)
        )

        pendingStatePayload = encode(state)
        flushPendingPayloadsIfPossible()
    }

    func applyAnimationFrame(_ frame: AvatarAnimationFrame) {
        guard !usesLegacyLolaRuntime else {
            return
        }
        UnityRuntimeManager.shared.startIfNeeded()
        prepareBeachGirlExperience()

        pendingAnimationFramePayload = encode(frame)
        flushPendingPayloadsIfPossible()
    }

    func applyAudioAlignment(_ payload: AvatarAudioAlignmentPayload) {
        guard !usesLegacyLolaRuntime else {
            return
        }
        UnityRuntimeManager.shared.startIfNeeded()
        prepareBeachGirlExperience()

        pendingAlignmentPayload = encode(payload)
        flushPendingPayloadsIfPossible()
    }

    func playSpeechUtterance(_ payload: AvatarSpeechUtterancePayload) {
        guard !usesLegacyLolaRuntime else {
            return
        }
        UnityRuntimeManager.shared.startIfNeeded()
        prepareBeachGirlExperience()

        shouldStopSpeechUtterance = false
        pendingSpeechUtterancePayload = encode(payload)
        flushPendingPayloadsIfPossible()
    }

    func stopSpeechUtterance() {
        guard !usesLegacyLolaRuntime else {
            return
        }
        UnityRuntimeManager.shared.startIfNeeded()
        prepareBeachGirlExperience()

        pendingSpeechUtterancePayload = nil
        shouldStopSpeechUtterance = true
        flushPendingPayloadsIfPossible()
    }

    func resetExperience() {
        lastStatePayload = nil
        lastAnimationFramePayload = nil
        DispatchQueue.main.async {
            self.isExperienceReady = false
        }
        applyAnimationFrame(
            AvatarAnimationFrame(
                mode: .background,
                phase: .disconnected,
                speakingAmplitude: 0,
                gesture: .none,
                affect: "warm",
                cameraPreset: .waistUp,
                expression: AvatarExpression(),
                updatedAtMillis: Int64(Date().timeIntervalSince1970 * 1000)
            )
        )
    }

    func applyCameraInteraction(
        yawDeltaDegrees: Double = 0,
        pitchDeltaDegrees: Double = 0,
        zoomScale: Double = 1,
        resetToDefault: Bool = false
    ) {
        UnityRuntimeManager.shared.startIfNeeded()
        prepareBeachGirlExperience()

        let interaction = AvatarCameraInteraction(
            yawDeltaDegrees: yawDeltaDegrees,
            pitchDeltaDegrees: pitchDeltaDegrees,
            zoomScale: zoomScale,
            resetToDefault: resetToDefault,
            updatedAtMillis: Int64(Date().timeIntervalSince1970 * 1000)
        )

        pendingCameraPayload = encode(interaction)
        flushPendingPayloadsIfPossible()
    }

    func resetCameraOrbit() {
        applyCameraInteraction(resetToDefault: true)
    }

    func markBridgeReady() {
        DispatchQueue.main.async {
            self.isBridgeReady = true
        }
        updateAvailability(isAvailable: true)
        flushPendingPayloadsIfPossible()
    }

    func markExperienceReady() {
        DispatchQueue.main.async {
            self.isExperienceReady = true
        }
    }

    private func resolveSender() -> UnitySendMessageFunction? {
        UnityRuntimeManager.shared.startIfNeeded()

        if let cachedSender {
            return cachedSender
        }

        if runtimeHandle == nil {
            runtimeHandle = dlopen(nil, RTLD_NOW)
        }

        guard let runtimeHandle, let symbol = dlsym(runtimeHandle, "UnitySendMessage") else {
            updateAvailability(isAvailable: false)
            return nil
        }

        let sender = unsafeBitCast(symbol, to: UnitySendMessageFunction.self)
        cachedSender = sender
        return sender
    }

    private func flushPendingPayloadsIfPossible() {
        scheduleBridgeReadyFallbackIfNeeded()
        guard isBridgeReady, let sender = resolveSender() else {
            return
        }

        if let payload = pendingConfigurationPayload, payload != lastConfigurationPayload {
            send(
                sender,
                object: configuration.bridgeObjectName,
                method: "LoadExperience",
                payload: payload
            )
            lastConfigurationPayload = payload
        }

        if let payload = pendingStatePayload, payload != lastStatePayload {
            send(
                sender,
                object: configuration.bridgeObjectName,
                method: "ApplyConversationState",
                payload: payload
            )
            lastStatePayload = payload
        }

        if usesLegacyLolaRuntime {
            pendingAnimationFramePayload = nil
            pendingAlignmentPayload = nil
            pendingSpeechUtterancePayload = nil
            shouldStopSpeechUtterance = false
        } else if let payload = pendingAnimationFramePayload, payload != lastAnimationFramePayload {
            send(
                sender,
                object: configuration.bridgeObjectName,
                method: "ApplyAnimationFrame",
                payload: payload
            )
            lastAnimationFramePayload = payload
        }

        if let payload = pendingCameraPayload {
            send(
                sender,
                object: configuration.bridgeObjectName,
                method: "ApplyCameraInteraction",
                payload: payload
            )
            pendingCameraPayload = nil
        }

        if let payload = pendingAlignmentPayload, payload != lastAlignmentPayload {
            send(
                sender,
                object: configuration.bridgeObjectName,
                method: "ApplyAudioAlignment",
                payload: payload
            )
            lastAlignmentPayload = payload
        }

        if let payload = pendingSpeechUtterancePayload {
            send(
                sender,
                object: configuration.bridgeObjectName,
                method: "PlaySpeechUtterance",
                payload: payload
            )
            pendingSpeechUtterancePayload = nil
        }

        if shouldStopSpeechUtterance {
            send(
                sender,
                object: configuration.bridgeObjectName,
                method: "StopSpeechUtterance",
                payload: "{}"
            )
            shouldStopSpeechUtterance = false
        }
    }

    private func scheduleBridgeReadyFallbackIfNeeded() {
        guard !isBridgeReady else { return }

        bridgeReadyFallbackWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, !self.isBridgeReady else { return }
            guard UnityRuntimeManager.shared.runtimeState == .running else { return }

            self.isBridgeReady = true
            self.updateAvailability(isAvailable: true)
            self.flushPendingPayloadsIfPossible()
        }

        bridgeReadyFallbackWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: workItem)
    }

    private func updateAvailability(isAvailable: Bool) {
        guard isUnityRuntimeAvailable != isAvailable else { return }
        DispatchQueue.main.async {
            self.isUnityRuntimeAvailable = isAvailable
        }
    }

    private func encode<T: Encodable>(_ value: T) -> String {
        guard let data = try? encoder.encode(value),
              let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }

        return string
    }

    private func send(
        _ sender: UnitySendMessageFunction,
        object: String,
        method: String,
        payload: String
    ) {
        object.withCString { objectCString in
            method.withCString { methodCString in
                payload.withCString { payloadCString in
                    sender(objectCString, methodCString, payloadCString)
                }
            }
        }
    }
}

private extension Notification.Name {
    static let nativeAvatarBridgeReady = Notification.Name("NativeAvatarBridgeReadyNotification")
    static let nativeAvatarExperienceReady = Notification.Name("NativeAvatarExperienceReadyNotification")
}
