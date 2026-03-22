import SwiftUI

struct AnalysisView: View {
    @EnvironmentObject var appState: AppState
    @State private var timeElapsed: Double = 0
    @State private var timer: Timer?

    var statusText: String {
        if timeElapsed < 2.5 { return "Initiating Psychological Audit..." }
        if timeElapsed < 4.0 { return "Measuring Machiavellian Index..." }
        if timeElapsed < 6.0 { return "Calculating Resilience Quotient..." }
        if timeElapsed < 10.0 { return "Mapping cognitive anomalies..." }
        if timeElapsed < 11.0 { return "Compiling threat assessment..." }
        if timeElapsed < 13.0 { return "ANOMALY DETECTED" }
        if timeElapsed < 16.0 { return "COMPILING PSYCHOLOGICAL DOSSIER" }
        return "RARE ARCHETYPE DETECTED"
    }

    var dataReadout: String {
        if timeElapsed < 0.5 { return "" }
        if timeElapsed < 1.0 { return "Loading response matrix..." }
        if timeElapsed < 1.5 { return "Parsing 15 decision nodes..." }
        if timeElapsed < 2.0 { return "Decision tree depth: 4.7σ" }
        if timeElapsed < 2.5 { return "Machiavellian coefficient: CALCULATING" }
        if timeElapsed < 3.0 { return "Coeff: 0.73 ██████░░░░" }
        if timeElapsed < 3.5 { return "Cross-referencing Dark Triad markers..." }
        if timeElapsed < 4.0 { return "Narcissism proxy: 0.41" }
        if timeElapsed < 5.0 { return "Psychopathy proxy: 0.38" }
        if timeElapsed < 6.0 { return "Adversity adaptation: 94th percentile" }
        if timeElapsed < 7.0 { return "Trauma response: REDIRECTED" }
        if timeElapsed < 8.0 { return "Metacognition score: SUPERIOR" }
        if timeElapsed < 9.0 { return "Cognitive anomaly count: 4" }
        if timeElapsed < 10.0 { return "Shadow depth: PROFOUND" }
        if timeElapsed < 11.0 { return "Secondary: 0.67 ██████░░░░" }
        if timeElapsed < 12.0 { return "Rarity check: PROCESSING" }
        if timeElapsed < 13.0 { return "Match found: < 0.01%" }
        return ""
    }

    private var pointCloudMode: PointCloudRenderMode {
        if timeElapsed < 2.0 { return .loading }
        if timeElapsed < 11.0 { return .observe }
        if timeElapsed < 13.0 { return .anomaly }
        return .reveal
    }

    private var scenePhase: QuestionScenePhase {
        if timeElapsed < 12.0 { return .idle }
        if timeElapsed < 16.0 { return .answerSelected }
        return .answerSelected
    }

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: .analysisSequence,
                pointCloud: appState.facePointCloud,
                phase: scenePhase,
                eventToken: Int(timeElapsed * 10)
            )
            .opacity(0.92)

            Color.black.opacity(0.18).ignoresSafeArea()

            if timeElapsed < 13.0 {
                VStack {
                    ZStack {
                        AnimatedFacePointCloudView(
                            pointCloud: appState.facePointCloud,
                            mode: pointCloudMode,
                            accentColor: .theme.frost,
                            secondaryColor: timeElapsed > 10.5 ? .theme.ember : .theme.gold,
                            intensity: timeElapsed > 10.5 ? 1.4 : 1.0,
                            eventToken: Int(timeElapsed * 10)
                        )
                        .frame(width: 280, height: 340)
                        .opacity(0.95)

                        Circle()
                            .strokeBorder(timeElapsed > 10.5 ? Color.theme.ember : Color.theme.frost, lineWidth: 1.4)
                            .frame(width: 230, height: 230)

                        Circle()
                            .stroke(Color.theme.blood.opacity(timeElapsed > 8 ? 0.42 : 0), lineWidth: 4)
                            .frame(width: 250, height: 250)
                            .scaleEffect(timeElapsed > 8 ? 1.08 : 1)
                            .opacity(timeElapsed > 8 ? 0.42 : 0)
                    }
                    .padding(.bottom, 32)

                    Text(statusText)
                        .style(timeElapsed >= 11.0 && timeElapsed < 13.0 ? .displayLarge : .body)
                        .foregroundColor(timeElapsed >= 11.0 && timeElapsed < 13.0 ? .theme.gold : .theme.bone)
                        .multilineTextAlignment(.center)

                    Text(dataReadout)
                        .style(.monoData)
                        .foregroundColor(.theme.ash)
                        .padding(.top, 10)
                        .frame(height: 22)
                }
                .padding(.horizontal, 24)
            }

            if timeElapsed >= 13.0 && timeElapsed < 16.0 {
                VStack {
                    Text(statusText)
                        .style(.monoData)
                        .foregroundColor(.theme.ash)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.theme.steel.opacity(0.75))
                            Capsule()
                                .fill(LinearGradient(colors: [.theme.frost, .theme.ember], startPoint: .leading, endPoint: .trailing))
                                .frame(width: geo.size.width * CGFloat((timeElapsed - 13.0) / 3.0))
                        }
                    }
                    .frame(height: 6)
                    .padding(.horizontal, 40)
                    .padding(.top, 20)

                    Text("\(Int(((timeElapsed - 13.0) / 3.0) * 100))%")
                        .style(.monoData)
                        .foregroundColor(.theme.ash)
                        .padding(.top, 8)
                }
            }

            if timeElapsed >= 16.0 {
                VStack(spacing: 24) {
                    Text("RARE ARCHETYPE DETECTED")
                        .style(.displayLarge)
                        .foregroundColor(.theme.gold)
                        .multilineTextAlignment(.center)

                    Text("Top 0.01% Psychological Profile")
                        .style(.body)
                        .foregroundColor(.theme.bone)

                    HStack {
                        Image(systemName: "lock.fill")
                        Text("Results Secured")
                    }
                    .style(.caption)
                    .foregroundColor(.theme.ash)

                    Spacer().frame(height: 40)

                    Button(action: {
                        appState.completeAnalysis()
                    }) {
                        Text("Unlock Your Dossier")
                            .style(.bodyEmphasis)
                            .foregroundColor(.white)
                            .padding(.vertical, 16)
                            .padding(.horizontal, 32)
                            .background(
                                LinearGradient(
                                    colors: [.theme.blood, .theme.ember],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(12)
                    }
                }
                .transition(.opacity)
            }
        }
        .onAppear {
            startTimer()
        }
        .onDisappear {
            stopTimer()
        }
    }

    private func startTimer() {
        timeElapsed = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            timeElapsed += 0.1

            if abs(timeElapsed - 11.0) < 0.05 { Haptics.shared.play(.heavy) }
            if abs(timeElapsed - 16.0) < 0.05 { Haptics.shared.dramaticRumble() }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}
