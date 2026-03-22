import SwiftUI

struct QuestionSceneBackgroundView: View {
    let descriptor: QuestionSceneDescriptor
    var pointCloud: FacePointCloudModel?
    var phase: QuestionScenePhase = .idle
    var eventToken: Int = 0

    private var resolvedPointCloud: FacePointCloudModel? {
        switch descriptor.pointCloudPreference {
        case .none:
            return nil
        case .procedural:
            return FacePointCloudModel.procedural
        case .selfiePreferred:
            return pointCloud ?? FacePointCloudModel.procedural
        }
    }

    var body: some View {
        ZStack {
            AnimatedMeshBackdrop(descriptor: descriptor)
            CategoryGlyphField(descriptor: descriptor, phase: phase)
                .opacity(0.88)

            if let resolvedPointCloud {
                AnimatedFacePointCloudView(
                    pointCloud: resolvedPointCloud,
                    mode: descriptor.pointCloudMode(for: phase),
                    accentColor: descriptor.accent,
                    secondaryColor: descriptor.secondary,
                    intensity: phase == .answerSelected ? 1.25 : 1.0,
                    eventToken: eventToken,
                    showsConnections: true
                )
                .frame(maxWidth: 480, maxHeight: descriptor.family == .shadow ? 560 : 460)
                .scaleEffect(descriptor.family == .shadow ? 1.08 : 0.92)
                .opacity(descriptor.family == .shadow ? 0.62 : 0.16)
                .offset(y: descriptor.family == .shadow ? -10 : -30)
                .blendMode(.screen)
            }

            SceneParticleField(descriptor: descriptor, isEnergized: phase == .answerSelected)
            NoiseFieldOverlay(descriptor: descriptor, phase: phase)

            LinearGradient(
                colors: [
                    Color.black.opacity(0.08),
                    Color.black.opacity(0.22),
                    Color.black.opacity(0.55)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    Color.clear,
                    Color.black.opacity(0.1),
                    Color.black.opacity(0.65)
                ],
                center: .center,
                startRadius: 60,
                endRadius: 600
            )
            .ignoresSafeArea()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct AnimatedMeshBackdrop: View {
    let descriptor: QuestionSceneDescriptor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                if reduceMotion {
                    TimelineView(.periodic(from: .now, by: 0.6)) { timeline in
                        let time = timeline.date.timeIntervalSinceReferenceDate
                        MeshGradient(
                            width: 3,
                            height: 3,
                            points: meshPoints(time: time),
                            colors: descriptor.meshColors
                        )
                        .ignoresSafeArea()
                        .saturation(0.9)
                        .brightness(-0.08)
                    }
                } else {
                    TimelineView(.animation) { timeline in
                        let time = timeline.date.timeIntervalSinceReferenceDate
                        MeshGradient(
                            width: 3,
                            height: 3,
                            points: meshPoints(time: time),
                            colors: descriptor.meshColors
                        )
                        .ignoresSafeArea()
                        .saturation(0.9)
                        .brightness(-0.08)
                    }
                }
            } else {
                LinearGradient(colors: descriptor.meshColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
            }
        }
    }

    private func meshPoints(time: TimeInterval) -> [SIMD2<Float>] {
        let seeded = SeededValues(seed: descriptor.seed)
        let amplitude: Float = reduceMotion ? 0.0 : 0.055

        func oscillate(_ index: Int, phase: Double) -> Float {
            Float(sin(time * seeded.range(index, 0.18, 0.54) + phase)) * amplitude
        }

        let centerX = 0.5 + oscillate(1, phase: 0.9)
        let centerY = 0.5 + oscillate(2, phase: 1.7)

        return [
            SIMD2<Float>(0, 0),
            SIMD2<Float>(0.5 + oscillate(3, phase: 0.4), 0),
            SIMD2<Float>(1, 0),

            SIMD2<Float>(0, 0.5 + oscillate(4, phase: 1.2)),
            SIMD2<Float>(centerX, centerY),
            SIMD2<Float>(1, 0.5 + oscillate(5, phase: 2.1)),

            SIMD2<Float>(0, 1),
            SIMD2<Float>(0.5 + oscillate(6, phase: 2.8), 1),
            SIMD2<Float>(1, 1)
        ]
    }
}

private struct CategoryGlyphField: View {
    let descriptor: QuestionSceneDescriptor
    let phase: QuestionScenePhase

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if reduceMotion {
                glyphCanvas(time: 0)
            } else {
                TimelineView(.animation) { timeline in
                    glyphCanvas(time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
        }
    }

    @ViewBuilder
    private func glyphCanvas(time: TimeInterval) -> some View {
        Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: true) { context, size in
            switch descriptor.family {
            case .machiavellian:
                drawMachiavellian(into: context, size: size, time: time)
            case .resilience:
                drawResilience(into: context, size: size, time: time)
            case .cognition:
                drawCognition(into: context, size: size, time: time)
            case .shadow:
                drawShadow(into: context, size: size, time: time)
            }
        }
    }

    private func drawMachiavellian(into context: GraphicsContext, size: CGSize, time: TimeInterval) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.24)
        let boost = phase == .answerSelected ? 1.25 : 1.0

        for ring in 0..<descriptor.orbitCount {
            let radius = CGFloat(58 + ring * 36) + CGFloat(sin(time * 0.48 + Double(ring) * 0.8)) * 4
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(descriptor.secondary.opacity(0.12 * boost)),
                lineWidth: ring == 0 ? 1.2 : 0.8
            )
        }

        let scanY = CGFloat((sin(time * 0.52) * 0.5 + 0.5)) * size.height * 0.7
        context.fill(
            Path { $0.addRect(CGRect(x: size.width * 0.12, y: scanY, width: size.width * 0.76, height: 1.2)) },
            with: .color(descriptor.accent.opacity(0.18 * boost))
        )

        var path = Path()
        path.move(to: CGPoint(x: size.width * 0.16, y: size.height * 0.34))
        path.addLine(to: CGPoint(x: size.width * 0.84, y: size.height * 0.34))
        path.move(to: CGPoint(x: size.width * 0.5, y: size.height * 0.08))
        path.addLine(to: CGPoint(x: size.width * 0.5, y: size.height * 0.42))
        context.stroke(path, with: .color(.white.opacity(0.06)), lineWidth: 0.8)
    }

    private func drawResilience(into context: GraphicsContext, size: CGSize, time: TimeInterval) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.58)
        let boost = phase == .answerSelected ? 1.4 : 1.0

        for ring in 0..<4 {
            let progress = (sin(time * 0.8 - Double(ring) * 0.9) * 0.5 + 0.5)
            let radius = CGFloat(40 + ring * 32) + CGFloat(progress) * 40
            let opacity = (1 - progress) * 0.18 * boost
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            context.stroke(Path(ellipseIn: rect), with: .color(descriptor.secondary.opacity(opacity)), lineWidth: 1.2)
        }

        var fracture = Path()
        fracture.move(to: CGPoint(x: size.width * 0.18, y: size.height * 0.34))
        fracture.addLine(to: CGPoint(x: size.width * 0.32, y: size.height * 0.42))
        fracture.addLine(to: CGPoint(x: size.width * 0.42, y: size.height * 0.36))
        fracture.addLine(to: CGPoint(x: size.width * 0.56, y: size.height * 0.49))
        fracture.addLine(to: CGPoint(x: size.width * 0.66, y: size.height * 0.41))
        fracture.addLine(to: CGPoint(x: size.width * 0.82, y: size.height * 0.54))

        context.stroke(fracture, with: .color(descriptor.accent.opacity(0.16 * boost)), lineWidth: 1.1)
    }

    private func drawCognition(into context: GraphicsContext, size: CGSize, time: TimeInterval) {
        let columns = 7
        let rows = 8
        var nodes: [CGPoint] = []

        for row in 0..<rows {
            for column in 0..<columns {
                let x = size.width * (0.14 + CGFloat(column) / CGFloat(columns - 1) * 0.72)
                let y = size.height * (0.18 + CGFloat(row) / CGFloat(rows - 1) * 0.46)
                    + CGFloat(sin(time * 0.55 + Double(column * 13 + row * 7))) * 4
                nodes.append(CGPoint(x: x, y: y))
            }
        }

        func index(_ column: Int, _ row: Int) -> Int { row * columns + column }

        for row in 0..<rows {
            for column in 0..<columns {
                let node = nodes[index(column, row)]
                let nodeRect = CGRect(x: node.x - 1.4, y: node.y - 1.4, width: 2.8, height: 2.8)
                context.fill(Path(ellipseIn: nodeRect), with: .color(descriptor.accent.opacity(0.32)))

                if column < columns - 1 {
                    var line = Path()
                    line.move(to: node)
                    line.addLine(to: nodes[index(column + 1, row)])
                    context.stroke(line, with: .color(descriptor.secondary.opacity(0.10)), lineWidth: 0.8)
                }

                if row < rows - 1 {
                    var line = Path()
                    line.move(to: node)
                    line.addLine(to: nodes[index(column, row + 1)])
                    context.stroke(line, with: .color(descriptor.accent.opacity(0.08)), lineWidth: 0.8)
                }
            }
        }
    }

    private func drawShadow(into context: GraphicsContext, size: CGSize, time: TimeInterval) {
        let sliceCount = 9
        let centerX = size.width * 0.5

        for slice in 0..<sliceCount {
            let normalized = CGFloat(slice) / CGFloat(max(sliceCount - 1, 1))
            let x = centerX + (normalized - 0.5) * size.width * 0.36
                + CGFloat(sin(time * 0.22 + Double(slice) * 0.7)) * 6
            let rect = CGRect(x: x, y: size.height * 0.08, width: 1.0, height: size.height * 0.70)
            context.fill(
                Path { $0.addRect(rect) },
                with: .color(descriptor.secondary.opacity(slice.isMultiple(of: 2) ? 0.08 : 0.03))
            )
        }

        let haloRect = CGRect(x: size.width * 0.22, y: size.height * 0.12, width: size.width * 0.56, height: size.height * 0.66)
        context.stroke(
            Path(ellipseIn: haloRect),
            with: .color(descriptor.accent.opacity(phase == .answerSelected ? 0.18 : 0.10)),
            lineWidth: 1.0
        )
    }
}
