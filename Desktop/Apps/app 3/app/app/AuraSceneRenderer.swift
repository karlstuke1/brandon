import SwiftUI

struct AuraSceneRenderer: View {
    let item: AuraSceneTimelineItem
    let visualTier: AuraVisualTier
    var onShardSelected: ((AuraPrefetchShard) -> Void)?
    var onWhisperHoldCompleted: ((TimeInterval) -> Void)?

    @StateObject private var thermalController = AuraThermalController()
    @State private var artifactFlipped = false

    var body: some View {
        let requested = item.envelope.sceneDirective.lightingEnvironment
        let effectiveLighting = thermalController.effectiveLighting(for: requested)

        VStack(alignment: .leading, spacing: 14) {
            AuraEnvironmentView(
                lighting: effectiveLighting,
                cameraDepth: item.envelope.sceneDirective.cameraZDepth,
                visualTier: visualTier
            )
            .frame(height: visualTier == .tier1 ? 220 : 180)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(alignment: .topLeading) {
                if thermalController.isThrottled {
                    Text("aura shifted to dark mode")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(8)
                }
            }

            ForEach(Array(item.envelope.contentBlocks.enumerated()), id: \.offset) { _, block in
                switch block.type {
                case .ambientThought:
                    AuraAmbientThoughtView(text: block.text ?? "...")
                case .cognitiveHesitation:
                    AuraCognitiveHesitationView(
                        abortedText: block.abortedText ?? "",
                        finalText: block.text ?? "..."
                    )
                case .somaticWhisper:
                    AuraSomaticWhisperView(
                        promptText: block.text ?? "hold to listen",
                        onCompleted: { duration in
                            onWhisperHoldCompleted?(duration)
                        }
                    )
                case .tactileArtifact:
                    AuraTactileArtifactView(
                        caption: block.text,
                        mediaPrompt: block.mediaPrompt,
                        isFlipped: artifactFlipped,
                        onFlip: { artifactFlipped = true }
                    )
                case .unknown:
                    AuraAmbientThoughtView(text: block.text ?? "...")
                }
            }

            if !item.envelope.prefetchShards.isEmpty {
                AuraPrefetchShardsView(shards: item.envelope.prefetchShards, onSelect: onShardSelected)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.black.opacity(0.25))
                .background(.ultraThinMaterial)
        )
    }
}

struct AuraEnvironmentView: View {
    let lighting: AuraLightingEnvironment
    let cameraDepth: Double
    let visualTier: AuraVisualTier

    var body: some View {
        ZStack {
            Rectangle()
                .fill(backgroundGradient)

            AuraParticleFieldView(lighting: lighting, visualTier: visualTier)
                .opacity(visualTier == .tier3 ? 0.35 : 0.8)

            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 80, height: 80)
                .blur(radius: max(4, CGFloat(cameraDepth * 2.8)))
                .scaleEffect(max(0.6, 1.4 - CGFloat(cameraDepth) * 0.12))
                .offset(y: 35)

            LinearGradient(
                colors: [.clear, .black.opacity(0.45)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var backgroundGradient: LinearGradient {
        switch lighting {
        case .warmLamp:
            return LinearGradient(
                colors: [Color(red: 0.25, green: 0.16, blue: 0.12), Color(red: 0.06, green: 0.03, blue: 0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .melancholicBlue:
            return LinearGradient(
                colors: [Color(red: 0.1, green: 0.18, blue: 0.32), Color(red: 0.03, green: 0.05, blue: 0.11)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .pitchBlack:
            return LinearGradient(
                colors: [Color(red: 0.03, green: 0.02, blue: 0.05), Color.black],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

struct AuraParticleFieldView: View {
    let lighting: AuraLightingEnvironment
    let visualTier: AuraVisualTier

    private var particleCount: Int {
        switch visualTier {
        case .tier1: return 70
        case .tier2: return 40
        case .tier3: return 16
        }
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                for idx in 0..<particleCount {
                    let seed = Double(idx) * 0.77
                    let x = (sin(time * 0.3 + seed) * 0.5 + 0.5) * size.width
                    let y = (cos(time * 0.45 + seed * 1.3) * 0.5 + 0.5) * size.height
                    let radius = CGFloat((idx % 3) + 1)
                    let rect = CGRect(x: x, y: y, width: radius, height: radius)
                    context.fill(Path(ellipseIn: rect), with: .color(particleColor.opacity(0.45)))
                }
            }
        }
    }

    private var particleColor: Color {
        switch lighting {
        case .warmLamp:
            return Color.orange
        case .melancholicBlue:
            return Color.blue
        case .pitchBlack:
            return Color.purple
        }
    }
}

struct AuraAmbientThoughtView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.custom("Cormorant Garamond", size: 20))
            .foregroundStyle(Color.white.opacity(0.88))
            .lineSpacing(5)
            .padding(.vertical, 4)
            .textSelection(.enabled)
    }
}

struct AuraCognitiveHesitationView: View {
    let abortedText: String
    let finalText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if !abortedText.isEmpty {
                Text(abortedText)
                    .font(.custom("Cormorant Garamond", size: 18))
                    .foregroundStyle(Color.red.opacity(0.7))
                    .strikethrough(true, color: .red.opacity(0.6))
            }
            Text(finalText)
                .font(.custom("Cormorant Garamond", size: 20))
                .foregroundStyle(Color.white.opacity(0.9))
        }
    }
}

struct AuraSomaticWhisperView: View {
    let promptText: String
    var onCompleted: ((TimeInterval) -> Void)?

    @State private var holding = false
    @State private var progress: CGFloat = 0
    @State private var holdStart: Date?
    @State private var revealed = false
    @State private var timer: Timer?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                // no-op: interaction is press-and-hold via gesture
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: holding ? "waveform.circle.fill" : "waveform.circle")
                    Text(revealed ? "she whispered" : promptText)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .textCase(.uppercase)
                        .tracking(1.2)
                }
                .foregroundStyle(Color.white.opacity(0.85))
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white.opacity(holding ? 0.16 : 0.08))
                )
                .overlay(alignment: .bottomLeading) {
                    Capsule()
                        .fill(Color.white.opacity(0.7))
                        .frame(width: max(4, progress * 260), height: 2)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 6)
                }
            }
            .buttonStyle(.plain)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in startHold() }
                    .onEnded { _ in endHold() }
            )

            if revealed {
                Text("\"\(promptText)\"")
                    .font(.custom("Cormorant Garamond", size: 20))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .onDisappear {
            timer?.invalidate()
        }
    }

    private func startHold() {
        guard !holding else { return }
        holding = true
        AuraTelemetryService.shared.track(.whisperHoldStart)
        holdStart = Date()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { _ in
            progress = min(1.0, progress + 0.018)
            if progress >= 1.0 {
                revealed = true
                holding = false
                timer?.invalidate()
                let duration = Date().timeIntervalSince(holdStart ?? Date())
                onCompleted?(duration)
            }
        }
    }

    private func endHold() {
        guard holding else { return }
        holding = false
        timer?.invalidate()
        if !revealed {
            withAnimation(.easeOut(duration: 0.25)) {
                progress = 0
            }
        }
    }
}

struct AuraTactileArtifactView: View {
    let caption: String?
    let mediaPrompt: String?
    let isFlipped: Bool
    var onFlip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 160)

                if isFlipped {
                    VStack(spacing: 10) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 24))
                        Text(caption ?? mediaPrompt ?? "captured in a quiet moment")
                            .font(.custom("Cormorant Garamond", size: 20))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }
                    .foregroundStyle(.white.opacity(0.9))
                    .transition(.opacity)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.system(size: 20))
                        Text("tap to reveal")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .textCase(.uppercase)
                            .tracking(1.6)
                    }
                    .foregroundStyle(.white.opacity(0.72))
                }
            }
            .onTapGesture {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    if !isFlipped {
                        AuraTelemetryService.shared.track(.artifactReveal)
                    }
                    onFlip()
                }
            }
        }
    }
}

struct AuraPrefetchShardsView: View {
    let shards: [AuraPrefetchShard]
    var onSelect: ((AuraPrefetchShard) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(shards.enumerated()), id: \.offset) { _, shard in
                Button {
                    onSelect?(shard)
                } label: {
                    Text(shard.label)
                        .font(.custom("Cormorant Garamond", size: 18))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(0.08))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
