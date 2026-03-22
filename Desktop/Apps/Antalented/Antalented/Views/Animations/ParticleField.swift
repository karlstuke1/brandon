import SwiftUI

struct SceneParticleField: View {
    let descriptor: QuestionSceneDescriptor
    var isEnergized: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if reduceMotion {
                particleCanvas(time: 0)
            } else {
                TimelineView(.animation) { timeline in
                    particleCanvas(time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func particleCanvas(time: TimeInterval) -> some View {
        Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: true) { context, size in
            render(into: context, size: size, time: time)
        }
    }

    private func render(into context: GraphicsContext, size: CGSize, time: TimeInterval) {
        let seeded = SeededValues(seed: descriptor.seed)
        let count = descriptor.particleCount
        let energyBoost = isEnergized ? 1.6 : 1.0

        for index in 0..<count {
            let normalizedX = seeded.range(index, 0.08, 0.92)
            let normalizedY = seeded.range(index + 200, 0.10, 0.92)
            let phase = seeded.range(index + 400, 0, .pi * 2)
            let speed = seeded.range(index + 800, 0.15, 0.65)

            let baseX = size.width * normalizedX
            let baseY = size.height * normalizedY

            let offset = particleOffset(
                family: descriptor.family,
                baseX: baseX,
                baseY: baseY,
                time: time,
                speed: speed,
                phase: phase,
                size: size
            )

            let radius = CGFloat(seeded.range(index + 1200, 1.1, 2.6)) * CGFloat(energyBoost)
            let opacity = seeded.range(index + 1600, 0.08, 0.32) * energyBoost

            let color: Color = index.isMultiple(of: 3) ? descriptor.accent : descriptor.secondary
            let rect = CGRect(x: offset.x - radius, y: offset.y - radius, width: radius * 2, height: radius * 2)

            var mutableContext = context
            if isEnergized {
                mutableContext.blendMode = .screen
            }
            mutableContext.fill(Path(ellipseIn: rect), with: .color(color.opacity(opacity)))
        }
    }

    private func particleOffset(
        family: QuestionMotionFamily,
        baseX: CGFloat,
        baseY: CGFloat,
        time: TimeInterval,
        speed: Double,
        phase: Double,
        size: CGSize
    ) -> CGPoint {
        switch family {
        case .machiavellian:
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.28)
            let radius = hypot(baseX - center.x, baseY - center.y)
            let baseAngle = Double(atan2(baseY - center.y, baseX - center.x))
            let angle = baseAngle + time * speed * 0.22
            return CGPoint(
                x: center.x + CGFloat(cos(angle)) * radius,
                y: center.y + CGFloat(sin(angle)) * radius
            )
        case .resilience:
            let yLift = CGFloat(sin(time * speed + phase)) * 18
            let xShake = CGFloat(cos(time * speed * 0.6 + phase)) * 6
            return CGPoint(x: baseX + xShake, y: baseY - yLift)
        case .cognition:
            let x = baseX + CGFloat(sin(time * speed * 1.8 + phase)) * 9
            let y = baseY + CGFloat(cos(time * speed * 1.4 + phase)) * 9
            return CGPoint(x: x, y: y)
        case .shadow:
            let x = baseX + CGFloat(sin(time * speed + phase)) * 4
            let y = baseY + CGFloat(cos(time * speed * 0.45 + phase)) * 12
            return CGPoint(x: x, y: y)
        }
    }
}
