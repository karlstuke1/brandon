import SwiftUI

private enum AnalysisStage: Int, CaseIterable {
    case ingest
    case correlate
    case synthesize
    case anomaly
    case compile

    var title: String {
        switch self {
        case .ingest: return "Initiating Dossier Scan"
        case .correlate: return "Cross-Referencing Pressure Signals"
        case .synthesize: return "Merging Face + Choice Lattice"
        case .anomaly: return "Anomaly Check"
        case .compile: return "Compiling Psychological Dossier"
        }
    }

    var subtitle: String {
        switch self {
        case .ingest:
            return "Decision residues are being stabilized into machine-readable traces."
        case .correlate:
            return "The system is checking which pressure pattern dominates under load."
        case .synthesize:
            return "Self-image geometry is being fused with your response style."
        case .anomaly:
            return "Rare-structure markers are being verified against the live profile."
        case .compile:
            return "The final dossier package is locking before reveal."
        }
    }
}

struct AnalysisView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var timeElapsed: Double = 0
    @State private var timer: Timer?

    private let totalDuration: Double = 13.6

    private var profile: DecisionSignalProfile {
        appState.decisionProfile
    }

    private var progress: Double {
        min(1, timeElapsed / totalDuration)
    }

    private var stage: AnalysisStage {
        switch timeElapsed {
        case ..<2.4: return .ingest
        case ..<5.6: return .correlate
        case ..<9.0: return .synthesize
        case ..<11.8: return .anomaly
        default: return .compile
        }
    }

    private var backgroundPhase: QuestionScenePhase {
        switch stage {
        case .ingest:
            return .intro
        case .correlate, .synthesize:
            return .idle
        case .anomaly, .compile:
            return .answerSelected
        }
    }

    private var pointCloudMode: PointCloudRenderMode {
        if progress >= 1 { return .reveal }

        switch stage {
        case .ingest:
            return .loading
        case .correlate, .synthesize:
            return .observe
        case .anomaly:
            return .anomaly
        case .compile:
            return .answerSelected
        }
    }

    private var scannerAccent: Color {
        progress >= 1 ? .theme.gold : .theme.frost
    }

    private var scannerSecondary: Color {
        switch stage {
        case .anomaly:
            return .theme.ember
        case .compile:
            return .theme.gold
        default:
            return .theme.ember
        }
    }

    private var statusTitle: String {
        progress >= 1 ? "RARE ARCHETYPE DETECTED" : stage.title.uppercased()
    }

    private var statusSubtitle: String {
        progress >= 1
            ? "Top \(appState.calculatedArchetype?.rarityPercentile ?? "0.3%") psychological profile"
            : stage.subtitle
    }

    private var diagnosticReadouts: [String] {
        let traces = appState.answerResidues.suffix(2).map { $0.title.uppercased() }
        let traceLine = traces.isEmpty ? "TRACE FIELD: CALIBRATING" : "LATEST TRACES: \(traces.joined(separator: " // "))"
        let faceLine = appState.facePointCloud == nil ? "FACE LATTICE: PROCEDURAL FALLBACK" : "FACE LATTICE: SELFIE LOCKED"
        let archetypeLine = appState.calculatedArchetype?.rarityPercentile.uppercased() ?? "RUNNING"

        return [
            "DECISION NODES PARSED: \(max(appState.quizAnswers.count, 1))/\(DataStore.shared.questions.count)",
            "RESIDUE CAPTURE: \(appState.answerResidues.count) STABLE",
            "DOMINANT VECTOR: \(profile.dominantCategoryTitle.uppercased())",
            "EXECUTION BIAS: \(profile.executionBiasTitle.uppercased())",
            traceLine,
            faceLine,
            "CONFIDENCE SCORE: \(profile.confidenceScore)%",
            "RARITY CHECK: \(archetypeLine)"
        ]
    }

    private var activeReadout: String {
        let index = min(Int(timeElapsed / 1.3), diagnosticReadouts.count - 1)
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

                if progress >= 1 {
                    Button(action: {
                        appState.completeAnalysis()
                    }) {
                        Text("Unlock Your Dossier")
                            .style(.bodyEmphasis)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                LinearGradient(
                                    colors: [.theme.blood, .theme.ember],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(12)
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 8)
                }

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
                intensity: stage == .anomaly ? 1.35 : 1.0,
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
                .foregroundColor(.theme.ash)
        }
    }

    private func startTimer() {
        timeElapsed = 0
        Haptics.shared.notify(.success)

        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            timeElapsed += 0.1

            if abs(timeElapsed - 2.4) < 0.05 { Haptics.shared.play(.medium) }
            if abs(timeElapsed - 5.6) < 0.05 { Haptics.shared.play(.medium) }
            if abs(timeElapsed - 9.0) < 0.05 { Haptics.shared.play(.heavy) }
            if abs(timeElapsed - 11.8) < 0.05 { Haptics.shared.play(.heavy) }

            if progress >= 1 {
                stopTimer()
                Haptics.shared.dramaticRumble()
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
        return CGFloat(sin(timeElapsed * 1.35)) * 112
    }

    private var anomalyPulse: CGFloat {
        guard stage == .anomaly || stage == .compile || progress >= 1 else { return 0 }
        if reduceMotion { return 0.04 }
        return CGFloat((sin(timeElapsed * 5.8) * 0.5 + 0.5) * 0.10)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.26), lineWidth: 1)
                .frame(width: 224, height: 224)

            Circle()
                .stroke(secondary.opacity(stage == .anomaly ? 0.30 : 0.18), lineWidth: 1.2)
                .frame(width: 258, height: 258)
                .scaleEffect(1 + anomalyPulse)

            Circle()
                .stroke(secondary.opacity(stage == .compile || progress >= 1 ? 0.16 : 0), lineWidth: 4)
                .frame(width: 284, height: 284)
                .scaleEffect(1 + anomalyPulse * 1.8)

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
