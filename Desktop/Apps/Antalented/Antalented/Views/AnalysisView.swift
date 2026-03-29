import SwiftUI

private enum AnalysisStage: Int, CaseIterable {
    case ingest
    case synthesize
    case compile

    var title: String {
        switch self {
        case .ingest:
            return "Initiating Dossier Scan"
        case .synthesize:
            return "Merging Face + Choice Lattice"
        case .compile:
            return "Compiling Psychological Dossier"
        }
    }

    var subtitle: String {
        switch self {
        case .ingest:
            return "Decision residues are being stabilized into machine-readable traces."
        case .synthesize:
            return "Self-image geometry is being fused with your response style."
        case .compile:
            return "The final dossier package is locking before the reveal."
        }
    }
}

struct AnalysisView: View {
    @EnvironmentObject var appState: AppState

    @State private var timeElapsed: Double = 0
    @State private var timer: Timer?
    @State private var didAutoAdvance = false

    private let totalDuration: Double = 3.2

    private var profile: DecisionSignalProfile {
        appState.decisionProfile
    }

    private var progress: Double {
        min(1, timeElapsed / totalDuration)
    }

    private var stage: AnalysisStage {
        switch timeElapsed {
        case ..<1.0:
            return .ingest
        case ..<2.2:
            return .synthesize
        default:
            return .compile
        }
    }

    private var backgroundPhase: QuestionScenePhase {
        switch stage {
        case .ingest:
            return .intro
        case .synthesize:
            return .idle
        case .compile:
            return .answerSelected
        }
    }

    private var pointCloudMode: PointCloudRenderMode {
        if progress >= 1 { return .reveal }

        switch stage {
        case .ingest:
            return .loading
        case .synthesize:
            return .observe
        case .compile:
            return .answerSelected
        }
    }

    private var scannerAccent: Color {
        progress >= 1 ? .theme.gold : .theme.frost
    }

    private var scannerSecondary: Color {
        stage == .compile ? .theme.gold : .theme.ember
    }

    private var statusTitle: String {
        progress >= 1 ? "PROFILE READY" : stage.title.uppercased()
    }

    private var statusSubtitle: String {
        progress >= 1
            ? "The read is stable. Moving to your locked preview."
            : stage.subtitle
    }

    private var diagnosticReadouts: [String] {
        let traces = appState.answerResidues.suffix(2).map { $0.title.uppercased() }
        let traceLine = traces.isEmpty ? "TRACE FIELD: CALIBRATING" : "LATEST TRACES: \(traces.joined(separator: " // "))"
        let faceLine = appState.facePointCloud == nil ? "FACE LATTICE: PROCEDURAL FALLBACK" : "FACE LATTICE: SELFIE LOCKED"

        return [
            "DECISION NODES PARSED: \(max(appState.quizAnswers.count, 1))/\(DataStore.shared.questions.count)",
            "RESIDUE CAPTURE: \(appState.answerResidues.count) STABLE",
            "DOMINANT VECTOR: \(profile.dominantCategoryTitle.uppercased())",
            traceLine,
            faceLine,
            "CONFIDENCE SCORE: \(profile.confidenceScore)%"
        ]
    }

    private var activeReadout: String {
        let index = min(Int(timeElapsed / 0.55), diagnosticReadouts.count - 1)
        return diagnosticReadouts[index]
    }

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: .analysisSequence,
                pointCloud: appState.facePointCloud,
                phase: backgroundPhase,
                eventToken: Int(timeElapsed * 10)
            )

            Color.black.opacity(0.42).ignoresSafeArea()

            VStack(spacing: 18) {
                Text("PSYCHOLOGICAL DOSSIER")
                    .style(.monoData)
                    .foregroundColor(.theme.ash)
                    .padding(.top, 24)

                scannerHero

                VStack(spacing: 12) {
                    Text(statusTitle)
                        .style(progress >= 1 ? .displayLarge : .headline)
                        .foregroundColor(progress >= 1 ? .theme.gold : .theme.bone)
                        .multilineTextAlignment(.center)

                    Text(statusSubtitle)
                        .style(.body)
                        .foregroundColor(.theme.smoke)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)

                    Text(activeReadout)
                        .style(.monoData)
                        .foregroundColor(.theme.ash)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .frame(minHeight: 34)
                }

                progressBar

                Spacer()
            }
            .padding(.bottom, 28)
        }
        .onAppear {
            startTimer()
        }
        .onDisappear {
            stopTimer()
        }
    }

    private var scannerHero: some View {
        ZStack {
            AnalysisScannerOverlay(
                stage: stage,
                progress: progress,
                timeElapsed: timeElapsed,
                accent: scannerAccent,
                secondary: scannerSecondary
            )

            AnimatedFacePointCloudView(
                pointCloud: appState.facePointCloud ?? FacePointCloudModel.procedural,
                mode: pointCloudMode,
                accentColor: scannerAccent,
                secondaryColor: scannerSecondary,
                intensity: stage == .compile ? 1.18 : 1.0,
                eventToken: Int(timeElapsed * 10),
                showsConnections: true
            )
            .frame(width: 280, height: 340)
            .opacity(progress >= 1 ? 0.98 : 0.94)
            .blendMode(.screen)
        }
        .frame(height: 360)
        .padding(.bottom, 4)
    }

    private var progressBar: some View {
        VStack(spacing: 10) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.theme.steel.opacity(0.6))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [.theme.frost, .theme.ember, .theme.gold],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 6)
            .padding(.horizontal, 32)

            Text("\(Int(progress * 100))%")
                .style(.monoData)
                .foregroundColor(progress >= 1 ? .theme.gold : .theme.ash)
        }
    }

    private func startTimer() {
        didAutoAdvance = false
        stopTimer()
        timeElapsed = 0
        Haptics.shared.notify(.success)

        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            timeElapsed += 0.1

            if abs(timeElapsed - 1.0) < 0.05 { Haptics.shared.play(.medium) }
            if abs(timeElapsed - 2.2) < 0.05 { Haptics.shared.play(.heavy) }

            if progress >= 1 {
                stopTimer()
                Haptics.shared.dramaticRumble()
                guard !didAutoAdvance else { return }
                didAutoAdvance = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    appState.completeAnalysis()
                }
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

private struct AnalysisScannerOverlay: View {
    let stage: AnalysisStage
    let progress: Double
    let timeElapsed: Double
    let accent: Color
    let secondary: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var scanOffset: CGFloat {
        if reduceMotion { return 0 }
        return CGFloat(sin(timeElapsed * 1.8)) * 96
    }

    private var compilePulse: CGFloat {
        guard stage == .compile || progress >= 1 else { return 0 }
        if reduceMotion { return 0.04 }
        return CGFloat((sin(timeElapsed * 5.8) * 0.5 + 0.5) * 0.10)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.26), lineWidth: 1)
                .frame(width: 224, height: 224)

            Circle()
                .stroke(secondary.opacity(0.24), lineWidth: 1.2)
                .frame(width: 258, height: 258)
                .scaleEffect(1 + compilePulse)

            Circle()
                .stroke(secondary.opacity(stage == .compile || progress >= 1 ? 0.16 : 0), lineWidth: 4)
                .frame(width: 284, height: 284)
                .scaleEffect(1 + compilePulse * 1.8)

            Rectangle()
                .fill(accent.opacity(0.10))
                .frame(width: 1, height: 224)

            Rectangle()
                .fill(accent.opacity(0.08))
                .frame(width: 224, height: 1)

            Rectangle()
                .fill(secondary.opacity(0.22))
                .frame(width: 232, height: 1.5)
                .blur(radius: 0.6)
                .offset(y: scanOffset)

            RoundedRectangle(cornerRadius: 28)
                .strokeBorder(accent.opacity(0.08), lineWidth: 1)
                .frame(width: 320, height: 356)
        }
    }
}
