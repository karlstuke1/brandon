import SwiftUI

struct ChapterProgressHeader: View {
    let chapter: QuizChapter
    let questionIndex: Int
    let canGoBack: Bool
    let calibration: CalibrationProfileSnapshot
    let onBack: () -> Void

    private var localQuestionIndex: Int {
        questionIndex - chapter.questionRange.lowerBound
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(canGoBack ? .theme.bone : .theme.ash.opacity(0.25))
                        .frame(width: 42, height: 42)
                        .background(Color.theme.graphite.opacity(0.72))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(!canGoBack)

                VStack(alignment: .leading, spacing: 4) {
                    Text("PHASE \(chapter.rawValue + 1) • \(chapter.title.uppercased())")
                        .style(.monoData)
                        .foregroundColor(chapter.accent)

                    Text("\(localQuestionIndex + 1) of \(chapter.questionCount)")
                        .style(.caption)
                        .foregroundColor(.theme.smoke)
                }

                Spacer()

                SignalPill(
                    label: calibration.primaryBadge,
                    tint: chapter.accent
                )
            }

            HStack(spacing: 10) {
                ForEach(QuizChapter.allCases) { item in
                    Capsule()
                        .fill(item.rawValue <= chapter.rawValue ? item.accent : Color.theme.steel.opacity(0.8))
                        .frame(height: item == chapter ? 8 : 4)
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(item == chapter ? 0.14 : 0), lineWidth: 1)
                        )
                        .opacity(item.rawValue == chapter.rawValue ? 1.0 : 0.65)
                        .animation(.easeOut(duration: 0.24), value: chapter)
                }
            }
        }
    }
}

struct SignalPill: View {
    let label: String
    let tint: Color

    var body: some View {
        Text(label.uppercased())
            .style(.caption)
            .foregroundColor(.theme.bone)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(Color.theme.graphite.opacity(0.88))
                    .overlay(
                        Capsule()
                            .stroke(tint.opacity(0.28), lineWidth: 1)
                    )
            )
    }
}

struct ResidueLedgerStrip: View {
    let residues: [AnswerResidue]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(residues.suffix(4))) { residue in
                    HStack(spacing: 8) {
                        Image(systemName: residue.symbolName)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(residue.color)

                        Text(residue.title)
                            .style(.caption)
                            .foregroundColor(.theme.bone)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color.theme.graphite.opacity(0.82))
                    .overlay(
                        Capsule()
                            .stroke(residue.color.opacity(0.25), lineWidth: 1)
                    )
                    .clipShape(Capsule())
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct QuestionHeroBlock: View {
    let chapter: QuizChapter
    let blueprint: QuestionExperienceBlueprint
    let descriptor: QuestionSceneDescriptor

    var body: some View {
        VStack(spacing: 16) {
            Text(blueprint.eyebrow)
                .style(.monoData)
                .foregroundColor(chapter.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.26))
                        .overlay(
                            Capsule()
                                .stroke(chapter.accent.opacity(0.22), lineWidth: 1)
                        )
                )

            Text(blueprint.prompt)
                .style(.displayLarge)
                .foregroundColor(.theme.bone)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.horizontal, 10)

            Text(blueprint.hint)
                .style(.caption)
                .foregroundColor(.theme.smoke)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
        }
    }
}

struct InteractiveOptionCard: View {
    let title: String
    let bodyText: String
    let symbol: String
    let accent: Color
    let secondary: Color
    var emphasis: CGFloat = 0
    var revealed: Bool = true
    var footer: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 14) {
            HStack {
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.14 + Double(emphasis) * 0.10))
                        .frame(width: 42, height: 42)

                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(accent)
                }

                Spacer(minLength: 0)
            }

            Text(title)
                .style(.headline)
                .foregroundColor(.theme.bone)
                .multilineTextAlignment(.leading)

            Text(bodyText)
                .style(.body)
                .foregroundColor(.theme.smoke)
                .lineSpacing(4)
                .blur(radius: revealed ? 0 : 7)
                .opacity(revealed ? 1 : 0.58)

            Spacer(minLength: 0)

            if let footer {
                Text(footer.uppercased())
                    .style(.caption)
                    .foregroundColor(accent.opacity(0.92))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 220, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.theme.graphite.opacity(0.96),
                            secondary.opacity(0.08 + Double(emphasis) * 0.08),
                            accent.opacity(0.12 + Double(emphasis) * 0.14)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(accent.opacity(0.16 + Double(emphasis) * 0.22), lineWidth: 1)
        )
        .shadow(color: accent.opacity(0.08 + Double(emphasis) * 0.10), radius: 14, y: 10)

        Group {
            if let action {
                Button(action: action) {
                    content
                }
                .buttonStyle(.plain)
            } else {
                content
            }
        }
    }
}

struct DuelSwipeChoiceView: View {
    let blueprint: QuestionExperienceBlueprint
    let descriptor: QuestionSceneDescriptor
    let onCommit: (Int) -> Void

    @State private var dragOffset: CGFloat = 0
    @State private var hasCommitted = false

    var body: some View {
        GeometryReader { geo in
            let threshold = max(90, geo.size.width * 0.18)
            let normalized = max(-1, min(1, dragOffset / threshold))

            ZStack {
                HStack(spacing: 14) {
                    InteractiveOptionCard(
                        title: blueprint.leftTitle,
                        bodyText: blueprint.leftBody,
                        symbol: blueprint.leftSymbol,
                        accent: descriptor.accent,
                        secondary: descriptor.secondary,
                        emphasis: max(0, -normalized),
                        footer: "Option A",
                        action: { commit(0) }
                    )

                    InteractiveOptionCard(
                        title: blueprint.rightTitle,
                        bodyText: blueprint.rightBody,
                        symbol: blueprint.rightSymbol,
                        accent: descriptor.secondary,
                        secondary: descriptor.accent,
                        emphasis: max(0, normalized),
                        footer: "Option B",
                        action: { commit(1) }
                    )
                }

                VStack(spacing: 14) {
                    Text("DRAG")
                        .style(.monoData)
                        .foregroundColor(.theme.bone)

                    Text(normalized < 0 ? blueprint.leftTitle : normalized > 0 ? blueprint.rightTitle : "Center read")
                        .style(.headline)
                        .foregroundColor(.theme.bone)

                    Capsule()
                        .fill(Color.theme.steel.opacity(0.72))
                        .frame(height: 4)
                        .overlay(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [descriptor.accent, descriptor.secondary],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(
                                    width: max(40, 120 + abs(normalized) * 72),
                                    height: 4
                                )
                        )
                }
                .frame(width: min(220, geo.size.width * 0.62), height: 148)
                .background(
                    RoundedRectangle(cornerRadius: 22)
                        .fill(Color.black.opacity(0.48))
                        .overlay(
                            RoundedRectangle(cornerRadius: 22)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )
                )
                .offset(x: dragOffset, y: min(geo.size.height * 0.31, 92))
                .rotationEffect(.degrees(Double(normalized) * 5.5))
                .shadow(color: Color.black.opacity(0.28), radius: 18, y: 14)
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { value in
                            guard !hasCommitted else { return }
                            dragOffset = value.translation.width
                        }
                        .onEnded { _ in
                            guard !hasCommitted else { return }
                            if abs(dragOffset) > threshold {
                                commit(dragOffset < 0 ? 0 : 1)
                            } else {
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.76)) {
                                    dragOffset = 0
                                }
                            }
                        }
                )
            }
        }
        .frame(height: 360)
    }

    private func commit(_ optionIndex: Int) {
        guard !hasCommitted else { return }
        hasCommitted = true
        withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
            dragOffset = optionIndex == 0 ? -180 : 180
        }
        onCommit(optionIndex)
    }
}

struct AxisSelectionView: View {
    let blueprint: QuestionExperienceBlueprint
    let descriptor: QuestionSceneDescriptor
    let style: QuizInteractionStyle
    let onCommit: (Int) -> Void

    @State private var position: CGFloat = 0.5

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 14) {
                GeometryReader { geo in
                    let trackWidth = max(1, geo.size.width - 34)
                    let x = 17 + (trackWidth * position)

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.theme.steel.opacity(0.82))
                            .frame(height: 18)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [descriptor.accent.opacity(0.85), descriptor.secondary.opacity(0.92)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(height: 18)

                        HStack(spacing: style == .timeline ? 18 : 24) {
                            ForEach(0..<7, id: \.self) { _ in
                                Capsule()
                                    .fill(Color.white.opacity(0.15))
                                    .frame(width: 2, height: style == .timeline ? 24 : 14)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 12)

                        Circle()
                            .fill(Color.theme.bone)
                            .frame(width: 34, height: 34)
                            .overlay(
                                Circle()
                                    .stroke(Color.black.opacity(0.18), lineWidth: 4)
                            )
                            .shadow(color: .black.opacity(0.22), radius: 10, y: 6)
                            .position(x: x, y: 17)
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let newValue = max(0, min(1, (value.location.x - 17) / trackWidth))
                                position = newValue
                                QuizAudioDirector.shared.playToneScrub()
                            }
                    )
                }
                .frame(height: 42)

                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(blueprint.leftTitle)
                            .style(.bodyEmphasis)
                            .foregroundColor(.theme.bone)
                        Text(blueprint.leftBody)
                            .style(.caption)
                            .foregroundColor(.theme.smoke)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 4) {
                        Text(blueprint.rightTitle)
                            .style(.bodyEmphasis)
                            .foregroundColor(.theme.bone)
                        Text(blueprint.rightBody)
                            .style(.caption)
                            .foregroundColor(.theme.smoke)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            .padding(20)
            .background(Color.theme.graphite.opacity(0.86))
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(descriptor.secondary.opacity(0.22), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 22))

            Button(action: {
                onCommit(position < 0.5 ? 0 : 1)
            }) {
                Text(blueprint.commitLabel)
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(
                        LinearGradient(
                            colors: [descriptor.accent, descriptor.secondary],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
        }
    }
}

struct HoldChoiceView: View {
    let blueprint: QuestionExperienceBlueprint
    let descriptor: QuestionSceneDescriptor
    let onCommit: (Int) -> Void

    @State private var hasCommitted = false

    var body: some View {
        HStack(spacing: 14) {
            HoldCommitCard(
                title: blueprint.leftTitle,
                bodyText: blueprint.leftBody,
                symbol: blueprint.leftSymbol,
                accent: descriptor.accent,
                secondary: descriptor.secondary,
                footer: "Hold for A"
            ) {
                commit(0)
            }

            HoldCommitCard(
                title: blueprint.rightTitle,
                bodyText: blueprint.rightBody,
                symbol: blueprint.rightSymbol,
                accent: descriptor.secondary,
                secondary: descriptor.accent,
                footer: "Hold for B"
            ) {
                commit(1)
            }
        }
    }

    private func commit(_ optionIndex: Int) {
        guard !hasCommitted else { return }
        hasCommitted = true
        onCommit(optionIndex)
    }
}

private struct HoldCommitCard: View {
    let title: String
    let bodyText: String
    let symbol: String
    let accent: Color
    let secondary: Color
    let footer: String
    let onCommit: () -> Void

    @State private var progress: CGFloat = 0

    var body: some View {
        InteractiveOptionCard(
            title: title,
            bodyText: bodyText,
            symbol: symbol,
            accent: accent,
            secondary: secondary,
            emphasis: progress,
            footer: footer
        )
        .overlay(alignment: .bottomLeading) {
            Capsule()
                .fill(accent)
                .frame(width: max(24, 180 * progress), height: 4)
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
                .animation(.linear(duration: 0.72), value: progress)
        }
        .onLongPressGesture(
            minimumDuration: 0.72,
            maximumDistance: 30,
            pressing: { pressing in
                if pressing {
                    QuizAudioDirector.shared.playHoldCharge()
                }
                withAnimation(pressing ? .linear(duration: 0.72) : .easeOut(duration: 0.18)) {
                    progress = pressing ? 1.0 : 0.0
                }
            },
            perform: onCommit
        )
    }
}

struct MirrorRevealChoiceView: View {
    let blueprint: QuestionExperienceBlueprint
    let descriptor: QuestionSceneDescriptor
    let onCommit: (Int) -> Void

    @State private var revealedIndex: Int? = nil
    @State private var hasCommitted = false

    var body: some View {
        HStack(spacing: 14) {
            MirrorPanel(
                title: blueprint.leftTitle,
                bodyText: blueprint.leftBody,
                symbol: blueprint.leftSymbol,
                accent: descriptor.accent,
                secondary: descriptor.secondary,
                isRevealed: revealedIndex == 0
            ) {
                inspectOrCommit(0)
            }

            MirrorPanel(
                title: blueprint.rightTitle,
                bodyText: blueprint.rightBody,
                symbol: blueprint.rightSymbol,
                accent: descriptor.secondary,
                secondary: descriptor.accent,
                isRevealed: revealedIndex == 1
            ) {
                inspectOrCommit(1)
            }
        }
    }

    private func inspectOrCommit(_ optionIndex: Int) {
        guard !hasCommitted else { return }

        if revealedIndex == optionIndex {
            hasCommitted = true
            onCommit(optionIndex)
            return
        }

        QuizAudioDirector.shared.playInspectionLift()
        withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
            revealedIndex = optionIndex
        }
    }
}

private struct MirrorPanel: View {
    let title: String
    let bodyText: String
    let symbol: String
    let accent: Color
    let secondary: Color
    let isRevealed: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            InteractiveOptionCard(
                title: title,
                bodyText: bodyText,
                symbol: symbol,
                accent: accent,
                secondary: secondary,
                emphasis: isRevealed ? 1 : 0,
                revealed: isRevealed,
                footer: isRevealed ? "Tap again to seal" : "Tap to inspect",
                action: action
            )
            .frame(minHeight: 244)

            InteractiveOptionCard(
                title: title,
                bodyText: bodyText,
                symbol: symbol,
                accent: accent,
                secondary: secondary,
                emphasis: isRevealed ? 1 : 0,
                revealed: isRevealed
            )
            .scaleEffect(x: 1, y: -1, anchor: .center)
            .opacity(0.16)
            .mask(
                LinearGradient(
                    colors: [.white.opacity(0.7), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .blur(radius: 3)
            .allowsHitTesting(false)
            .frame(height: 92)
            .offset(y: -6)
        }
    }
}

struct ChapterInsightOverlay: View {
    let payload: ChapterInsightPayload

    var body: some View {
        ZStack {
            Color.black.opacity(0.46)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(payload.accent.opacity(0.16))
                        .frame(width: 92, height: 92)

                    Circle()
                        .stroke(payload.accent.opacity(0.28), lineWidth: 1)
                        .frame(width: 112, height: 112)

                    Image(systemName: payload.symbol)
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(payload.accent)
                }

                Text(payload.eyebrow)
                    .style(.monoData)
                    .foregroundColor(payload.accent)

                Text(payload.title)
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)
                    .multilineTextAlignment(.center)

                Text(payload.body)
                    .style(.body)
                    .foregroundColor(.theme.smoke)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 18)
            }
            .padding(28)
            .background(
                RoundedRectangle(cornerRadius: 30)
                    .fill(Color.theme.obsidian.opacity(0.96))
                    .overlay(
                        RoundedRectangle(cornerRadius: 30)
                            .stroke(payload.accent.opacity(0.24), lineWidth: 1)
                    )
            )
            .padding(.horizontal, 28)
            .shadow(color: payload.accent.opacity(0.12), radius: 26, y: 18)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }
}
