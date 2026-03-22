import SwiftUI

struct AnimatedFacePointCloudView: View {
    var pointCloud: FacePointCloudModel?
    var mode: PointCloudRenderMode = .idle
    var accentColor: Color = .theme.frost
    var secondaryColor: Color = .theme.ember
    var intensity: Double = 1.0
    var eventToken: Int = 0
    var showsConnections: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var modeStartDate = Date()

    private var resolvedCloud: FacePointCloudModel {
        pointCloud ?? FacePointCloudModel.procedural
    }

    var body: some View {
        Group {
            if reduceMotion {
                canvas(at: 0, modeElapsed: 0)
            } else {
                TimelineView(.animation) { timeline in
                    let now = timeline.date.timeIntervalSinceReferenceDate
                    let elapsed = max(0, timeline.date.timeIntervalSince(modeStartDate))
                    canvas(at: now, modeElapsed: elapsed)
                }
            }
        }
        .onAppear {
            modeStartDate = .now
        }
        .onChange(of: mode) { _, _ in
            modeStartDate = .now
        }
        .onChange(of: eventToken) { _, _ in
            modeStartDate = .now
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func canvas(at absoluteTime: TimeInterval, modeElapsed: TimeInterval) -> some View {
        Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: true) { context, size in
            var mutableContext = context
            render(into: &mutableContext, size: size, absoluteTime: absoluteTime, modeElapsed: modeElapsed)
        }
    }

    private func render(into context: inout GraphicsContext, size: CGSize, absoluteTime: TimeInterval, modeElapsed: TimeInterval) {
        let bounds = resolvedCloud.normalizedBounds
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let motionIntensity = CGFloat(intensity)
        let modeResponse = responseAmplitude(for: mode, elapsed: modeElapsed, motionIntensity: motionIntensity)

        let transformedPoints: [CGPoint] = resolvedCloud.points.enumerated().map { index, point in
            let breathing = breathingScale(for: mode, elapsed: modeElapsed)
            let scaledAnchor = CGPoint(
                x: center.x + (point.x - center.x) * breathing,
                y: center.y + (point.y - center.y) * breathing
            )
            let anchor = CGPoint(x: scaledAnchor.x * size.width, y: scaledAnchor.y * size.height)

            let drift = driftOffset(for: point, index: index, absoluteTime: absoluteTime)
            let radial = radialOffset(for: point, center: center, amplitude: modeResponse, elapsed: modeElapsed)
            let anomaly = anomalyOffset(for: point, index: index, elapsed: modeElapsed)
            let dissolve = dissolveOffset(for: point, center: center, elapsed: modeElapsed)

            let combined: CGSize
            switch mode {
            case .dissolve:
                combined = CGSize(
                    width: drift.width * 0.4 + dissolve.width,
                    height: drift.height * 0.4 + dissolve.height
                )
            case .anomaly:
                combined = CGSize(
                    width: drift.width * 0.7 + radial.width + anomaly.width,
                    height: drift.height * 0.7 + radial.height + anomaly.height
                )
            default:
                combined = CGSize(
                    width: drift.width + radial.width,
                    height: drift.height + radial.height
                )
            }

            return CGPoint(x: anchor.x + combined.width, y: anchor.y + combined.height)
        }

        if showsConnections {
            drawConnections(into: &context, points: transformedPoints)
        }

        drawPoints(into: &context, points: transformedPoints, size: size, modeElapsed: modeElapsed)
        drawOverlays(into: &context, size: size, modeElapsed: modeElapsed)
    }

    private func drawConnections(into context: inout GraphicsContext, points: [CGPoint]) {
        for connection in resolvedCloud.connections {
            guard connection.from < points.count, connection.to < points.count else { continue }
            let start = points[connection.from]
            let end = points[connection.to]

            var path = Path()
            path.move(to: start)
            path.addLine(to: end)

            let opacity = Double(connection.strength) * baseConnectionOpacity(for: mode)
            context.stroke(
                path,
                with: .color(secondaryColor.opacity(opacity)),
                lineWidth: connection.strength > 0.6 ? 0.9 : 0.6
            )
        }
    }

    private func drawPoints(into context: inout GraphicsContext, points: [CGPoint], size: CGSize, modeElapsed: TimeInterval) {
        for (index, renderedPoint) in points.enumerated() {
            let sourcePoint = resolvedCloud.points[index]
            let pulse = pointPulse(for: sourcePoint, index: index, elapsed: modeElapsed)
            let radius = max(1.1, sourcePoint.weight * 2.4 * pulse)

            let rect = CGRect(
                x: renderedPoint.x - radius,
                y: renderedPoint.y - radius,
                width: radius * 2,
                height: radius * 2
            )

            let glowRect = rect.insetBy(dx: -radius * 1.2, dy: -radius * 1.2)
            var glowContext = context
            glowContext.opacity = 0.42
            glowContext.addFilter(.blur(radius: max(2, radius * 1.25)))
            glowContext.fill(Path(ellipseIn: glowRect), with: .color(accentColor.opacity(0.35)))
            glowContext.fill(Path(ellipseIn: rect), with: .color(secondaryColor.opacity(0.18)))

            context.fill(Path(ellipseIn: rect), with: .color(accentColor.opacity(0.92)))
        }

        if mode == .loading || mode == .observe {
            let scanY = CGFloat((sin(modeElapsed * 0.9) * 0.5 + 0.5)) * size.height
            let scanRect = CGRect(x: size.width * 0.18, y: scanY, width: size.width * 0.64, height: 1.5)
            context.fill(Path { $0.addRect(scanRect) }, with: .color(secondaryColor.opacity(0.35)))
        }
    }

    private func drawOverlays(into context: inout GraphicsContext, size: CGSize, modeElapsed: TimeInterval) {
        let haloRect = CGRect(
            x: size.width * 0.18,
            y: size.height * 0.10,
            width: size.width * 0.64,
            height: size.height * 0.80
        )

        var haloContext = context
        haloContext.addFilter(.blur(radius: 22))
        haloContext.opacity = 0.18
        haloContext.stroke(Path(ellipseIn: haloRect), with: .color(accentColor), lineWidth: 2)

        if mode == .answerSelected || mode == .anomaly {
            let progress = CGFloat((modeElapsed / 0.7).clamped(to: 0...1))
            let radius = CGFloat.lerp(size.width * 0.08, size.width * 0.55, progress)
            let ringRect = CGRect(
                x: size.width / 2 - radius,
                y: size.height / 2 - radius,
                width: radius * 2,
                height: radius * 2
            )
            context.stroke(
                Path(ellipseIn: ringRect),
                with: .color(secondaryColor.opacity(Double(1 - progress) * 0.34)),
                lineWidth: 1.3
            )
        }
    }

    private func breathingScale(for mode: PointCloudRenderMode, elapsed: TimeInterval) -> CGFloat {
        guard !reduceMotion else { return 1 }
        switch mode {
        case .loading:
            return 1 + CGFloat(sin(elapsed * 1.6)) * 0.02
        case .observe:
            return 1 + CGFloat(sin(elapsed * 1.2)) * 0.014
        case .reveal:
            return 1 + CGFloat(sin(elapsed * 0.8)) * 0.024
        default:
            return 1 + CGFloat(sin(elapsed * 0.9)) * 0.01
        }
    }

    private func driftOffset(for point: FacePointCloudModel.Point, index: Int, absoluteTime: TimeInterval) -> CGSize {
        guard !reduceMotion else { return .zero }

        let seed = Double(index) * 0.3183
        let amplitudeBase = CGFloat(1.2 + sourceAmplitude(for: point))
        let x = CGFloat(sin(absoluteTime * (0.65 + seed * 0.15) + seed * 7.0)) * amplitudeBase
        let y = CGFloat(cos(absoluteTime * (0.78 + seed * 0.18) + seed * 5.1)) * amplitudeBase

        return CGSize(width: x, height: y)
    }

    private func radialOffset(for point: FacePointCloudModel.Point, center: CGPoint, amplitude: CGFloat, elapsed: TimeInterval) -> CGSize {
        guard amplitude > 0.001 else { return .zero }

        let dx = point.x - center.x
        let dy = point.y - center.y
        let distance = max(0.001, sqrt(dx * dx + dy * dy))
        let direction = CGVector(dx: dx / distance, dy: dy / distance)

        let wave = sin(CGFloat(elapsed) * 14 - distance * 26)
        let envelope = max(0, 1 - CGFloat(elapsed) / 0.9)
        let pulse = max(0, wave) * amplitude * envelope

        return CGSize(width: direction.dx * pulse, height: direction.dy * pulse)
    }

    private func anomalyOffset(for point: FacePointCloudModel.Point, index: Int, elapsed: TimeInterval) -> CGSize {
        guard mode == .anomaly else { return .zero }
        let seed = Double(index) * 0.91
        let x = CGFloat(sin(elapsed * (9 + seed * 0.6)) * 3.4)
        let y = CGFloat(cos(elapsed * (7 + seed * 0.3)) * 2.6)
        return CGSize(width: x, height: y)
    }

    private func dissolveOffset(for point: FacePointCloudModel.Point, center: CGPoint, elapsed: TimeInterval) -> CGSize {
        guard mode == .dissolve else { return .zero }
        let progress = CGFloat((elapsed / 0.7).clamped(to: 0...1))
        let dx = point.x - center.x
        let dy = point.y - center.y
        let distance = max(0.001, sqrt(dx * dx + dy * dy))
        let direction = CGVector(dx: dx / distance, dy: dy / distance)
        let distanceScale = CGFloat.lerp(0, 48, progress) + sourceAmplitude(for: point) * 2
        return CGSize(width: direction.dx * distanceScale, height: direction.dy * distanceScale)
    }

    private func responseAmplitude(for mode: PointCloudRenderMode, elapsed: TimeInterval, motionIntensity: CGFloat) -> CGFloat {
        switch mode {
        case .answerSelected: return 18 * motionIntensity
        case .anomaly: return 24 * motionIntensity
        case .reveal: return 8 * motionIntensity
        case .loading: return 5 * motionIntensity
        default: return 0
        }
    }

    private func pointPulse(for point: FacePointCloudModel.Point, index: Int, elapsed: TimeInterval) -> CGFloat {
        let seed = CGFloat((index % 7) + 1) * 0.12
        let oscillation = CGFloat(sin(elapsed * 2.8 + Double(seed * 12)))
        let modeBoost: CGFloat
        switch mode {
        case .loading: modeBoost = 0.16
        case .observe: modeBoost = 0.10
        case .answerSelected, .anomaly: modeBoost = 0.22
        case .reveal: modeBoost = 0.18
        case .dissolve: modeBoost = -0.12
        default: modeBoost = 0.06
        }
        return max(0.65, 1 + oscillation * modeBoost)
    }

    private func baseConnectionOpacity(for mode: PointCloudRenderMode) -> Double {
        switch mode {
        case .loading: return 0.34
        case .observe: return 0.28
        case .answerSelected: return 0.38
        case .anomaly: return 0.44
        case .dissolve: return 0.16
        case .reveal: return 0.32
        case .idle: return 0.22
        }
    }

    private func sourceAmplitude(for point: FacePointCloudModel.Point) -> CGFloat {
        max(0.6, point.weight * 1.4)
    }
}
