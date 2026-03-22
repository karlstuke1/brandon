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

struct ReactiveOptionCard: View {
    let label: String
    let text: String
    let accent: Color
    let secondary: Color
    let isVisible: Bool
    let isSelected: Bool
    let isDimmed: Bool
    let horizontalOffset: CGFloat
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Text(label)
                        .style(.monoData)
                        .foregroundColor(accent.opacity(isSelected ? 1 : 0.72))

                    Spacer()

                    Image(systemName: isSelected ? "waveform.path.ecg.rectangle.fill" : "arrow.right")
                        .font(.system(size: isSelected ? 17 : 13, weight: .semibold))
                        .foregroundColor(accent.opacity(isSelected ? 1 : 0.64))
                }

                Text(text)
                    .style(.body)
                    .foregroundColor(.theme.bone)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(5)

                HStack(spacing: 6) {
                    Capsule()
                        .fill(accent.opacity(0.8))
                        .frame(width: isSelected ? 56 : 28, height: 3)
                    Capsule()
                        .fill(secondary.opacity(isSelected ? 0.85 : 0.22))
                        .frame(width: isSelected ? 18 : 8, height: 3)
                    Spacer()
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .leading)
            .background(cardBackground)
            .overlay(cardBorder)
            .shadow(color: accent.opacity(isSelected ? 0.26 : 0.08), radius: isSelected ? 18 : 10, y: 8)
            .opacity(isDimmed ? 0.35 : 1)
            .scaleEffect(isSelected ? 1.025 : 1)
        }
        .buttonStyle(.plain)
        .offset(x: isVisible ? 0 : horizontalOffset)
        .rotation3DEffect(
            .degrees(isVisible ? 0 : (horizontalOffset < 0 ? -8 : 8)),
            axis: (x: 0, y: 1, z: 0)
        )
        .opacity(isVisible ? 1 : 0)
        .animation(.spring(response: reduceMotion ? 0.12 : 0.58, dampingFraction: 0.82).delay(reduceMotion ? 0 : 0.04), value: isVisible)
        .animation(.spring(response: 0.26, dampingFraction: 0.75), value: isSelected)
        .animation(.easeInOut(duration: 0.2), value: isDimmed)
    }

    @ViewBuilder
    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color.theme.graphite.opacity(isSelected ? 0.96 : 0.82),
                        Color.theme.obsidian.opacity(0.94)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .background(.ultraThinMaterial)
    }

    @ViewBuilder
    private var cardBorder: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(
                LinearGradient(
                    colors: [
                        accent.opacity(isSelected ? 0.95 : 0.38),
                        secondary.opacity(isSelected ? 0.74 : 0.18),
                        .white.opacity(isSelected ? 0.42 : 0.08)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: isSelected ? 1.8 : 1
            )
    }
}
