import SwiftUI

@available(iOS 18.0, *)
struct StaggeredQuestionTextRenderer: TextRenderer, Animatable {
    var progress: Double
    var accentColor: Color

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for (lineIndex, line) in layout.enumerated() {
            let delay = Double(lineIndex) * 0.18
            let localProgress = ((progress - delay) / 0.72).clamped(to: 0...1)
            guard localProgress > 0.001 else { continue }

            var lineContext = context
            lineContext.opacity = localProgress
            lineContext.translateBy(x: 0, y: CGFloat(16 * (1 - localProgress)))

            for run in line {
                var glow = lineContext
                glow.opacity = localProgress * 0.42
                glow.addFilter(.blur(radius: 10 * (1 - localProgress)))
                glow.draw(run)

                lineContext.draw(run)
            }
        }
    }
}

struct AnimatedQuestionText: View {
    let text: String
    var accentColor: Color
    var progress: Double
    var emphasisWords: [String] = []

    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                Text(text)
                    .font(.headline)
                    .foregroundStyle(Color.theme.bone)
                    .multilineTextAlignment(.center)
                    .lineSpacing(7)
                    .textRenderer(StaggeredQuestionTextRenderer(progress: progress, accentColor: accentColor))
            } else {
                Text(text)
                    .font(.headline)
                    .foregroundStyle(Color.theme.bone)
                    .multilineTextAlignment(.center)
                    .lineSpacing(7)
                    .opacity(progress)
                    .offset(y: CGFloat((1 - progress) * 18))
            }
        }
    }
}

enum SelectionResponseKind: String {
    case mirrorShatter
    case surveillanceSlice
    case fractureHeal
    case nodeBurst
}

enum ChoiceOutcome {
    case idle
    case winning
    case losing
}

extension QuestionMotionFamily {
    var defaultSelectionResponse: SelectionResponseKind {
        switch self {
        case .machiavellian:
            return .surveillanceSlice
        case .resilience:
            return .fractureHeal
        case .cognition:
            return .nodeBurst
        case .shadow:
            return .mirrorShatter
        }
    }
}

struct ChoiceResponseVariant {
    let kind: SelectionResponseKind
    let seed: Int
    let intensity: Double

    static func make(
        family: QuestionMotionFamily,
        questionIndex: Int,
        optionIndex: Int,
        outcome: ChoiceOutcome
    ) -> ChoiceResponseVariant {
        let base = questionIndex * 97 + optionIndex * 17 + (outcome == .winning ? 11 : 23)
        let intensity: Double

        switch family {
        case .shadow:
            intensity = outcome == .winning ? 1.0 : 0.42
        case .machiavellian:
            intensity = outcome == .winning ? 0.95 : 0.38
        case .resilience:
            intensity = outcome == .winning ? 0.88 : 0.34
        case .cognition:
            intensity = outcome == .winning ? 0.92 : 0.36
        }

        return ChoiceResponseVariant(
            kind: family.defaultSelectionResponse,
            seed: base,
            intensity: intensity
        )
    }
}

struct InteractiveChoiceCard: View {
    let question: QuestionModel
    let sceneDescriptor: QuestionSceneDescriptor
    let choiceDescriptor: ChoiceCardDescriptor
    let optionIndex: Int
    let questionIndex: Int
    let commitTrigger: Int
    let isFocused: Bool
    let isDimmed: Bool
    let isCommitted: Bool
    let onFocusChanged: (Bool) -> Void
    let onCommit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isPressing = false
    @State private var visible = false
    @State private var normalizedPressPoint = CGPoint(x: 0.5, y: 0.5)
    @State private var previewHapticFired = false

    private var outcome: ChoiceOutcome {
        if isCommitted { return .winning }
        if isDimmed { return .losing }
        return .idle
    }

    private var variant: ChoiceResponseVariant {
        ChoiceResponseVariant.make(
            family: sceneDescriptor.family,
            questionIndex: questionIndex,
            optionIndex: optionIndex,
            outcome: outcome == .idle ? .winning : outcome
        )
    }

    private var entranceOffset: CGSize {
        switch sceneDescriptor.family {
        case .machiavellian:
            return CGSize(width: optionIndex == 0 ? -42 : 42, height: 0)
        case .resilience:
            return CGSize(width: 0, height: optionIndex == 0 ? 18 : 28)
        case .cognition:
            return CGSize(width: optionIndex == 0 ? -24 : 24, height: 18)
        case .shadow:
            return CGSize(width: 0, height: 30)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            let tiltX = reduceMotion ? 0 : (0.5 - normalizedPressPoint.y) * 10 * (isPressing ? 1 : 0)
            let tiltY = reduceMotion ? 0 : (normalizedPressPoint.x - 0.5) * 10 * (isPressing ? 1 : 0)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 22)
                    .fill(Color.theme.graphite.opacity(0.22))
                    .background(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 22)
                            .stroke(
                                isCommitted
                                    ? choiceDescriptor.accent
                                    : sceneDescriptor.secondary.opacity(isFocused ? 0.55 : 0.24),
                                lineWidth: isCommitted || isFocused ? 2 : 1
                            )
                    )

                RoundedRectangle(cornerRadius: 22)
                    .fill(
                        LinearGradient(
                            colors: [
                                choiceDescriptor.accent.opacity(isPressing ? 0.16 : 0.06),
                                Color.clear,
                                Color.black.opacity(0.28)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                ChoiceCardEnergyOverlay(
                    family: sceneDescriptor.family,
                    accent: choiceDescriptor.accent,
                    secondary: sceneDescriptor.secondary,
                    activeIntensity: isPressing ? 1 : (isFocused ? 0.6 : 0.25)
                )
                .clipShape(RoundedRectangle(cornerRadius: 22))

                SelectionResponseOverlay(
                    kind: variant.kind,
                    trigger: commitTrigger,
                    outcome: outcome,
                    origin: normalizedPressPoint,
                    seed: variant.seed,
                    intensity: variant.intensity,
                    accent: choiceDescriptor.accent,
                    secondary: sceneDescriptor.secondary,
                    cornerRadius: 22
                )
                .clipShape(RoundedRectangle(cornerRadius: 22))

                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(choiceDescriptor.eyebrow)
                                .style(.monoData)
                                .foregroundColor(choiceDescriptor.accent.opacity(0.94))

                            Text(choiceDescriptor.title)
                                .style(.headline)
                                .foregroundColor(.theme.bone)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        Image(systemName: choiceDescriptor.symbolName)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(choiceDescriptor.accent)
                            .padding(10)
                            .background(Color.black.opacity(0.18))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    Text(optionIndex == 0 ? question.optionA : question.optionB)
                        .style(.body)
                        .foregroundColor(.theme.bone)
                        .multilineTextAlignment(.leading)

                    VStack(alignment: .leading, spacing: 10) {
                        Text(choiceDescriptor.subtitle)
                            .style(.caption)
                            .foregroundColor(.theme.smoke)
                            .lineLimit(isFocused || isPressing || isCommitted ? 3 : 1)
                            .opacity(isFocused || isPressing || isCommitted ? 1 : 0.82)

                        HStack(spacing: 10) {
                            ChoiceSignalBar(
                                color: choiceDescriptor.accent,
                                width: 70,
                                active: isFocused || isPressing || isCommitted
                            )
                            ChoiceSignalBar(
                                color: sceneDescriptor.secondary,
                                width: 30,
                                active: isFocused || isCommitted
                            )

                            Spacer()

                            if isPressing {
                                Text("RELEASE TO COMMIT")
                                    .style(.caption)
                                    .foregroundColor(choiceDescriptor.accent)
                                    .transition(.opacity.combined(with: .move(edge: .trailing)))
                            } else if isCommitted {
                                Text("TRACE CAPTURED")
                                    .style(.caption)
                                    .foregroundColor(choiceDescriptor.accent)
                                    .transition(.opacity)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .contentShape(RoundedRectangle(cornerRadius: 22))
            .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.75)
            .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.75)
            .scaleEffect(isCommitted ? 0.93 : (isPressing ? 1.035 : (isFocused ? 1.015 : 1.0)))
            .offset(
                x: committedOffsetX + (visible ? 0 : entranceOffset.width),
                y: committedOffsetY + (visible ? 0 : entranceOffset.height) + dimmedOffsetY
            )
            .opacity(isDimmed ? 0.26 : (visible ? 1 : 0))
            .shadow(color: choiceDescriptor.accent.opacity(isPressing || isCommitted ? 0.28 : 0.08), radius: isPressing ? 18 : 10, y: 8)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        normalizedPressPoint = CGPoint(
                            x: (value.location.x / max(geo.size.width, 1)).clamped(to: 0...1),
                            y: (value.location.y / max(geo.size.height, 1)).clamped(to: 0...1)
                        )
                        guard !isCommitted else { return }

                        if !isPressing {
                            isPressing = true
                            onFocusChanged(true)
                            if !previewHapticFired {
                                Haptics.shared.play(.light)
                                previewHapticFired = true
                            }
                        }
                    }
                    .onEnded { value in
                        let isInside = rect.contains(value.location)
                        let shouldCommit = isInside && !isCommitted

                        isPressing = false
                        previewHapticFired = false

                        if shouldCommit {
                            Haptics.shared.play(.medium)
                            onCommit()
                        } else {
                            onFocusChanged(false)
                        }
                    }
            )
            .onAppear {
                reveal()
            }
            .onChange(of: questionIndex) { _, _ in
                visible = false
                isPressing = false
                reveal()
            }
        }
        .frame(maxWidth: .infinity, minHeight: 212)
    }

    private var committedOffsetX: CGFloat {
        guard isCommitted else { return 0 }
        return optionIndex == 0 ? 26 : -26
    }

    private var committedOffsetY: CGFloat {
        isCommitted ? -118 : 0
    }

    private var dimmedOffsetY: CGFloat {
        isDimmed ? 12 : 0
    }

    private func reveal() {
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.02 : 0.10 + Double(optionIndex) * 0.10)) {
            withAnimation(.spring(response: 0.58, dampingFraction: 0.78)) {
                visible = true
            }
        }
    }
}

private struct ChoiceSignalBar: View {
    let color: Color
    let width: CGFloat
    let active: Bool

    var body: some View {
        Capsule()
            .fill(color.opacity(active ? 0.72 : 0.24))
            .frame(width: active ? width : width * 0.42, height: 6)
            .animation(.easeInOut(duration: 0.25), value: active)
    }
}

private struct ChoiceCardEnergyOverlay: View {
    let family: QuestionMotionFamily
    let accent: Color
    let secondary: Color
    let activeIntensity: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1.0 / 10.0 : 1.0 / 24.0, paused: false)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate

            Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: true) { context, size in
                let opacity = activeIntensity.clamped(to: 0...1)

                switch family {
                case .machiavellian:
                    let scanY = size.height * CGFloat((sin(time * 1.2) + 1) * 0.5)
                    let scanRect = CGRect(x: 0, y: scanY, width: size.width, height: 2)
                    context.fill(Path(scanRect), with: .color(accent.opacity(opacity * 0.42)))

                case .resilience:
                    let radius = min(size.width, size.height) * CGFloat(0.20 + ((sin(time * 1.4) + 1) * 0.06))
                    var ring = Path()
                    ring.addEllipse(
                        in: CGRect(
                            x: size.width * 0.78 - radius,
                            y: size.height * 0.28 - radius,
                            width: radius * 2,
                            height: radius * 2
                        )
                    )
                    context.stroke(ring, with: .color(accent.opacity(opacity * 0.24)), lineWidth: 1.2)

                case .cognition:
                    let points = stride(from: 0, to: 5, by: 1).map { index in
                        CGPoint(
                            x: size.width * (0.18 + CGFloat(index) * 0.16),
                            y: size.height * (0.22 + CGFloat(sin(time * 1.0 + Double(index)) * 0.02))
                        )
                    }
                    var path = Path()
                    for idx in 0..<(points.count - 1) {
                        path.move(to: points[idx])
                        path.addLine(to: points[idx + 1])
                    }
                    context.stroke(path, with: .color(secondary.opacity(opacity * 0.28)), lineWidth: 1)

                case .shadow:
                    for index in 0..<8 {
                        let x = size.width * (0.08 + CGFloat(index) * 0.1)
                        let travel = CGFloat((sin(time * 0.6 + Double(index)) + 1) * 0.5)
                        let rect = CGRect(x: x, y: size.height * travel, width: 1, height: 12 + CGFloat(index))
                        context.fill(Path(rect), with: .color(accent.opacity(opacity * 0.14)))
                    }
                }
            }
        }
    }
}

private struct SelectionResponseOverlay: View {
    let kind: SelectionResponseKind
    let trigger: Int
    let outcome: ChoiceOutcome
    let origin: CGPoint
    let seed: Int
    let intensity: Double
    let accent: Color
    let secondary: Color
    let cornerRadius: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startDate: Date = .distantPast

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1.0 / 12.0 : 1.0 / 30.0, paused: false)) { timeline in
            let elapsed = startDate == .distantPast ? 999 : max(0, timeline.date.timeIntervalSince(startDate))
            let duration = reduceMotion ? 0.28 : 0.56
            let progress = min(1, elapsed / duration)

            Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: true) { context, size in
                guard trigger > 0, outcome != .idle, progress < 1 else { return }

                let center = CGPoint(x: origin.x * size.width, y: origin.y * size.height)
                switch kind {
                case .mirrorShatter:
                    drawMirrorShatter(into: context, size: size, center: center, progress: progress)
                case .surveillanceSlice:
                    drawSurveillanceSlice(into: context, size: size, center: center, progress: progress)
                case .fractureHeal:
                    drawFractureHeal(into: context, size: size, center: center, progress: progress)
                case .nodeBurst:
                    drawNodeBurst(into: context, size: size, center: center, progress: progress)
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            if trigger > 0 {
                startDate = .now
            }
        }
        .onChange(of: trigger) { _, _ in
            startDate = .now
        }
    }

    private func drawMirrorShatter(
        into context: GraphicsContext,
        size: CGSize,
        center: CGPoint,
        progress: Double
    ) {
        let opacity = (1 - progress) * (outcome == .winning ? 0.52 : 0.24)
        let spread = CGFloat(progress) * CGFloat(90 * intensity)

        for index in 0..<8 {
            let angle = (Double(index) / 8.0) * .pi * 2 + randomUnit(index) * 0.5
            let end = CGPoint(
                x: center.x + cos(angle) * spread * (0.65 + randomUnit(index + 20)),
                y: center.y + sin(angle) * spread * (0.45 + randomUnit(index + 40))
            )

            var crack = Path()
            crack.move(to: center)
            crack.addLine(to: end)
            context.stroke(crack, with: .color(accent.opacity(opacity)), lineWidth: index.isMultiple(of: 2) ? 1.4 : 0.8)
        }
    }

    private func drawSurveillanceSlice(
        into context: GraphicsContext,
        size: CGSize,
        center: CGPoint,
        progress: Double
    ) {
        let opacity = (1 - progress) * (outcome == .winning ? 0.46 : 0.18)

        for index in 0..<4 {
            let sliceHeight = CGFloat(8 + index * 6)
            let yOffset = CGFloat(-42 + index * 26) + CGFloat(randomUnit(index + 60) * 10)
            let width = size.width * CGFloat(0.20 + progress * (0.55 + randomUnit(index + 80) * 0.20))
            let x = center.x - width / 2 + CGFloat((randomUnit(index + 100) - 0.5) * 40)
            let rect = CGRect(
                x: x,
                y: center.y + yOffset - sliceHeight / 2,
                width: width,
                height: sliceHeight
            )

            context.fill(
                Path(roundedRect: rect, cornerRadius: 4),
                with: .color((index.isMultiple(of: 2) ? accent : secondary).opacity(opacity))
            )
        }
    }

    private func drawFractureHeal(
        into context: GraphicsContext,
        size: CGSize,
        center: CGPoint,
        progress: Double
    ) {
        let burst = sin(progress * .pi)
        let spread = CGFloat(burst) * CGFloat(36 * intensity)
        let opacity = (1 - progress * 0.7) * (outcome == .winning ? 0.40 : 0.20)

        for lineIndex in 0..<3 {
            var path = Path()
            path.move(to: CGPoint(x: center.x - 90, y: center.y + CGFloat(lineIndex * 18 - 18)))

            for pointIndex in 0..<6 {
                let x = CGFloat(pointIndex) * 36
                let y = CGFloat((randomUnit(lineIndex * 10 + pointIndex) - 0.5) * 22)
                let direction = lineIndex == 1 ? -1.0 : 1.0
                path.addLine(
                    to: CGPoint(
                        x: center.x - 90 + x,
                        y: center.y + CGFloat(lineIndex * 18 - 18) + y + spread * direction
                    )
                )
            }

            context.stroke(path, with: .color(accent.opacity(opacity)), lineWidth: 1.2)
        }
    }

    private func drawNodeBurst(
        into context: GraphicsContext,
        size: CGSize,
        center: CGPoint,
        progress: Double
    ) {
        let opacity = (1 - progress) * (outcome == .winning ? 0.55 : 0.24)
        let spread = CGFloat(progress) * CGFloat(120 * intensity)

        for index in 0..<12 {
            let angle = (Double(index) / 12.0) * .pi * 2 + randomUnit(index + 140) * 0.4
            let radius = spread * (0.45 + randomUnit(index + 170))
            let point = CGPoint(
                x: center.x + cos(angle) * radius,
                y: center.y + sin(angle) * radius * 0.68
            )

            var link = Path()
            link.move(to: center)
            link.addLine(to: point)
            context.stroke(link, with: .color(secondary.opacity(opacity * 0.45)), lineWidth: 0.8)

            let particleRect = CGRect(x: point.x - 3, y: point.y - 3, width: 6, height: 6)
            context.fill(Path(ellipseIn: particleRect), with: .color(accent.opacity(opacity)))
        }
    }

    private func randomUnit(_ index: Int) -> Double {
        let raw = sin(Double(seed * 97 + index * 57) * 0.7123) * 43758.5453123
        return raw - floor(raw)
    }
}

struct DecisionResidueRail: View {
    let residues: [AnswerResidue]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(residues.suffix(4))) { residue in
                    ResidueChip(residue: residue, compact: true)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .padding(.vertical, 2)
        }
        .scrollDisabled(true)
    }
}

struct ResidueChip: View {
    let residue: AnswerResidue
    var compact: Bool = false

    var body: some View {
        HStack(spacing: compact ? 8 : 10) {
            Image(systemName: residue.symbolName)
                .font(.system(size: compact ? 10 : 12, weight: .semibold))
                .foregroundColor(residue.color)

            VStack(alignment: .leading, spacing: compact ? 1 : 2) {
                Text(residue.title)
                    .style(.caption)
                    .foregroundColor(.theme.bone)

                if !compact {
                    Text(residue.subtitle)
                        .style(.caption)
                        .foregroundColor(.theme.ash)
                }
            }
        }
        .padding(.horizontal, compact ? 10 : 12)
        .padding(.vertical, compact ? 8 : 10)
        .background(
            RoundedRectangle(cornerRadius: compact ? 12 : 14)
                .fill(Color.black.opacity(0.28))
                .overlay(
                    RoundedRectangle(cornerRadius: compact ? 12 : 14)
                        .stroke(residue.color.opacity(0.28), lineWidth: 1)
                )
        )
    }
}

struct FlyingResidueToken: View {
    let residue: AnswerResidue
    let sourceOptionIndex: Int
    let arrived: Bool

    var body: some View {
        ResidueChip(residue: residue, compact: false)
            .scaleEffect(arrived ? 0.88 : 1.0)
            .offset(
                x: arrived ? 0 : (sourceOptionIndex == 0 ? -120 : 120),
                y: arrived ? -260 : 120
            )
            .opacity(arrived ? 0.0 : 1.0)
    }
}
