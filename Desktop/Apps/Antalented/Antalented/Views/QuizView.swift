import SwiftUI

struct QuizView: View {
    @EnvironmentObject var appState: AppState

    private var currentQuestion: QuestionModel {
        let index = min(appState.currentQuestionIndex, DataStore.shared.questions.count - 1)
        return DataStore.shared.questions[index]
    }

    private var progressLabel: String {
        "Question \(appState.currentQuestionIndex + 1) of \(DataStore.shared.questions.count)"
    }

    var body: some View {
        let descriptor = QuestionSceneDescriptor.forQuestion(currentQuestion, index: appState.currentQuestionIndex)
        let blueprint = QuestionExperienceBlueprint.blueprint(for: currentQuestion, index: appState.currentQuestionIndex)

        ZStack {
            QuestionSceneBackgroundView(descriptor: descriptor, pointCloud: appState.facePointCloud, phase: .idle, eventToken: appState.currentQuestionIndex)
            Color.black.opacity(0.42).ignoresSafeArea()

            VStack(spacing: 24) {
                HStack {
                    if appState.currentQuestionIndex > 0 {
                        Button("Back") { appState.rewindQuestion() }
                            .style(.caption)
                            .foregroundColor(.theme.gold)
                    }
                    Spacer()
                    Text(progressLabel)
                        .style(.monoData)
                        .foregroundColor(.theme.ash)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)

                Spacer()

                Text(blueprint.ambientLabel.uppercased())
                    .style(.monoData)
                    .foregroundColor(.theme.ember)

                Text(currentQuestion.prompt)
                    .style(.headline)
                    .foregroundColor(.theme.bone)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                if !appState.answerResidues.isEmpty {
                    DecisionResidueRail(residues: appState.answerResidues)
                        .padding(.horizontal, 24)
                }

                VStack(spacing: 14) {
                    optionButton(title: currentQuestion.optionA, index: 0, color: .theme.frost)
                    optionButton(title: currentQuestion.optionB, index: 1, color: .theme.ember)
                }
                .padding(.horizontal, 24)

                Spacer()
            }
        }
    }

    private func optionButton(title: String, index: Int, color: Color) -> some View {
        Button {
            if let residue = appState.residueForCurrentQuestion(optionIndex: index) {
                appState.registerResidue(residue)
            }
            appState.answerQuestion(optionIndex: index)
        } label: {
            HStack {
                Text(title)
                    .style(.bodyEmphasis)
                    .foregroundColor(.theme.bone)
                Spacer()
                Image(systemName: "arrow.right")
                    .foregroundColor(color)
            }
            .padding(18)
            .background(Color.theme.graphite.opacity(0.88))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(color.opacity(0.35), lineWidth: 1))
            .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }
}
