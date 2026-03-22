import SwiftUI

struct NoiseFieldOverlay: View {
    let descriptor: QuestionSceneDescriptor
    var phase: QuestionScenePhase = .idle

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: reduceMotion ? 0.35 : 0.08)) { timeline in
            Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: true) { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                render(into: context, size: size, time: time)
            }
        }
        .blendMode(.screen)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func render(into context: GraphicsContext, size: CGSize, time: TimeInterval) {
        let seeded = SeededValues(seed: descriptor.seed + 99)
        let lineCount = 18
        let phaseBoost: Double = phase == .answerSelected ? 1.4 : 1.0

        for line in 0..<lineCount {
            let y = CGFloat(line) / CGFloat(max(lineCount - 1, 1)) * size.height
                + CGFloat(sin(time * 0.4 + Double(line) * 0.9)) * 8
            let opacity = descriptor.scanlineStrength * seeded.range(line, 0.02, 0.06) * phaseBoost
            let rect = CGRect(x: 0, y: y, width: size.width, height: line.isMultiple(of: 4) ? 1.5 : 0.8)
            context.fill(Path { $0.addRect(rect) }, with: .color(.white.opacity(opacity)))
        }

        for index in 0..<44 {
            let x = seeded.cgRange(index + 300, 0, size.width)
            let y = seeded.cgRange(index + 900, 0, size.height)
                + CGFloat(sin(time * seeded.range(index + 1200, 0.2, 1.0) + seeded.range(index + 1400, 0, .pi * 2))) * 10

            let radius = seeded.cgRange(index + 1800, 0.35, 1.4)
            let rect = CGRect(x: x, y: y, width: radius, height: radius)
            let opacity = seeded.range(index + 2100, 0.02, 0.08)
            context.fill(Path(ellipseIn: rect), with: .color(descriptor.secondary.opacity(opacity)))
        }
    }
}
