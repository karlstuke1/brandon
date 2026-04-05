//
//  CallAvatarSceneView.swift
//  app
//
//  Host seam for the Unity avatar scene spike.
//

import SwiftUI
import UIKit

struct CallAvatarSceneView: View {
    let phase: AvatarConversationPhase
    let speakingLevel: Double
    let fallbackImageName: String
    var showsStatusPill: Bool = true
    var enablesSceneGestures: Bool = false

    @ObservedObject private var avatarBridge = UnityAvatarBridge.shared
    @ObservedObject private var runtimeManager = UnityRuntimeManager.shared

    private var shouldShowUnity: Bool {
        avatarBridge.isExperienceReady
            || avatarBridge.isBridgeReady
            || runtimeManager.runtimeState == .running
    }

    private var overlayStrength: Double {
        switch phase {
        case .speaking:
            return max(0.16, speakingLevel * 0.35)
        case .thinking, .connecting:
            return 0.18
        default:
            return 0.12
        }
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black

                Image(fallbackImageName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                    .opacity(shouldShowUnity ? 0 : 1)

                UnityAvatarEmbeddedView()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .opacity(shouldShowUnity ? 1 : 0.001)
                    .allowsHitTesting(shouldShowUnity)

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.34),
                        Color.black.opacity(0.08),
                        Color.black.opacity(0.52)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                RadialGradient(
                    colors: [
                        DesignSystem.Colors.accent.opacity(overlayStrength),
                        Color.clear
                    ],
                    center: .bottomTrailing,
                    startRadius: 20,
                    endRadius: max(proxy.size.width, proxy.size.height) * 0.7
                )
                .allowsHitTesting(false)

                if showsStatusPill {
                    VStack {
                        HStack {
                            debugReadinessPill
                            Spacer()
                            statusPill
                        }
                        .padding(.top, 18)
                        .padding(.horizontal, 18)

                        Spacer()
                    }
                    .allowsHitTesting(false)
                }

                if enablesSceneGestures {
                    AvatarSceneGestureCaptureView()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
        }
        .ignoresSafeArea()
        .task {
            avatarBridge.prepareBeachGirlExperience()
        }
    }

    @ViewBuilder
    private var debugReadinessPill: some View {
#if DEBUG
        Text(debugStatusText)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundColor(.white.opacity(0.92))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.26), in: Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
#else
        EmptyView()
#endif
    }

    private var statusPill: some View {
        Text(phase.displayName)
            .font(DesignSystem.Typography.caption)
            .foregroundColor(.white.opacity(0.88))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.24), in: Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
    }

    private var debugStatusText: String {
        let runtime = switch runtimeManager.runtimeState {
        case .idle:
            "idle"
        case .starting:
            "starting"
        case .running:
            "running"
        case .failed:
            "failed"
        }

        let bridge = avatarBridge.isBridgeReady ? "bridge" : "no-bridge"
        let scene = avatarBridge.isExperienceReady ? "scene" : "loading"
        return "\(runtime) • \(bridge) • \(scene)"
    }
}

struct AvatarSceneGestureCaptureView: UIViewRepresentable {
    @ObservedObject private var avatarBridge = UnityAvatarBridge.shared
    @ObservedObject private var runtimeManager = UnityRuntimeManager.shared

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> AttachmentView {
        AttachmentView()
    }

    func updateUIView(_ uiView: AttachmentView, context: Context) {
        context.coordinator.isEnabled =
            runtimeManager.runtimeState == .running
            || avatarBridge.isBridgeReady
            || avatarBridge.isExperienceReady
        context.coordinator.attach(to: uiView)
    }

    static func dismantleUIView(_ uiView: AttachmentView, coordinator: Coordinator) {
        coordinator.detachIfNeeded(for: uiView)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private let yawDegreesPerScreenWidth = 96.0
        private let pitchDegreesPerScreenHeight = 26.0
        private let minimumZoomDelta = 0.01

        var isEnabled = false {
            didSet {
                syncRecognizerState()
            }
        }

        private weak var attachmentView: AttachmentView?
        private weak var hostView: UIView?

        private lazy var panRecognizer: UIPanGestureRecognizer = {
            let recognizer = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            recognizer.minimumNumberOfTouches = 1
            recognizer.maximumNumberOfTouches = 2
            recognizer.cancelsTouchesInView = false
            recognizer.delaysTouchesBegan = false
            recognizer.delaysTouchesEnded = false
            recognizer.delegate = self
            return recognizer
        }()

        private lazy var pinchRecognizer: UIPinchGestureRecognizer = {
            let recognizer = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
            recognizer.cancelsTouchesInView = false
            recognizer.delegate = self
            return recognizer
        }()

        private lazy var resetRecognizer: UITapGestureRecognizer = {
            let recognizer = UITapGestureRecognizer(target: self, action: #selector(handleReset(_:)))
            recognizer.numberOfTouchesRequired = 1
            recognizer.numberOfTapsRequired = 2
            recognizer.cancelsTouchesInView = false
            recognizer.delegate = self
            return recognizer
        }()

        func attach(to attachmentView: AttachmentView) {
            self.attachmentView = attachmentView
            let nextHostView = attachmentView.superview ?? attachmentView

            guard hostView !== nextHostView else {
                return
            }

            detach()
            hostView = nextHostView
            nextHostView.addGestureRecognizer(panRecognizer)
            nextHostView.addGestureRecognizer(pinchRecognizer)
            nextHostView.addGestureRecognizer(resetRecognizer)
            syncRecognizerState()
        }

        func detachIfNeeded(for attachmentView: AttachmentView) {
            guard self.attachmentView === attachmentView else { return }
            detach()
        }

        private func detach() {
            hostView?.removeGestureRecognizer(panRecognizer)
            hostView?.removeGestureRecognizer(pinchRecognizer)
            hostView?.removeGestureRecognizer(resetRecognizer)
            hostView = nil
        }

        private func syncRecognizerState() {
            panRecognizer.isEnabled = isEnabled
            pinchRecognizer.isEnabled = isEnabled
            resetRecognizer.isEnabled = isEnabled
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard isEnabled, touch.type == .direct else {
                return false
            }

            guard let attachmentView else {
                return false
            }

            let point = touch.location(in: attachmentView)
            return attachmentView.bounds.contains(point)
        }

        @objc
        private func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard isEnabled, let hostView else { return }

            if recognizer.state == .began {
                recognizer.setTranslation(.zero, in: hostView)
                return
            }

            guard recognizer.state == .changed else { return }

            let translation = recognizer.translation(in: hostView)
            recognizer.setTranslation(.zero, in: hostView)

            let width = max(hostView.bounds.width, 1)
            let height = max(hostView.bounds.height, 1)
            let normalizedX = Double(translation.x / width)
            let normalizedY = Double(translation.y / height)

            let yawDelta = normalizedX * yawDegreesPerScreenWidth
            let pitchDelta = -normalizedY * pitchDegreesPerScreenHeight

            if abs(yawDelta) < 0.01 && abs(pitchDelta) < 0.01 {
                return
            }

            if !UnityAvatarBridge.shared.isBridgeReady {
                UnityAvatarBridge.shared.markBridgeReady()
            }
            AvatarOrchestrator.shared.markSceneInteraction()
            UnityAvatarBridge.shared.applyCameraInteraction(
                yawDeltaDegrees: yawDelta,
                pitchDeltaDegrees: pitchDelta
            )
        }

        @objc
        private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            guard isEnabled else { return }

            if recognizer.state == .began {
                recognizer.scale = 1
                return
            }

            guard recognizer.state == .changed else { return }

            let zoomScale = Double(min(max(recognizer.scale, 0.94), 1.06))
            recognizer.scale = 1

            if abs(zoomScale - 1) < minimumZoomDelta {
                return
            }

            if !UnityAvatarBridge.shared.isBridgeReady {
                UnityAvatarBridge.shared.markBridgeReady()
            }
            AvatarOrchestrator.shared.markSceneInteraction()
            UnityAvatarBridge.shared.applyCameraInteraction(zoomScale: zoomScale)
        }

        @objc
        private func handleReset(_ recognizer: UITapGestureRecognizer) {
            guard isEnabled, recognizer.state == .ended else { return }
            if !UnityAvatarBridge.shared.isBridgeReady {
                UnityAvatarBridge.shared.markBridgeReady()
            }
            AvatarOrchestrator.shared.markSceneInteraction()
            UnityAvatarBridge.shared.resetCameraOrbit()
        }
    }

    final class AttachmentView: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isOpaque = false
            isUserInteractionEnabled = true
            isMultipleTouchEnabled = true
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    }
}

private extension AvatarConversationPhase {
    var displayName: String {
        switch self {
        case .dialing:
            return "Dialing"
        case .connecting:
            return "Connecting"
        case .listening:
            return "Listening"
        case .thinking:
            return "Thinking"
        case .speaking:
            return "Speaking"
        case .disconnected:
            return "Idle"
        case .error:
            return "Error"
        }
    }
}
