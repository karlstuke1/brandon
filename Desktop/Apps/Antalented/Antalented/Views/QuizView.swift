import SwiftUI

struct QuizView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedOption: Int? = nil
    @State private var questionShownAt = Date()
    @State private var promptProgress: Double = 0
    @State private var cardsVisible = false
    @State private var contentOpacity = 0.0
    @State private var contentOffset: CGFloat = 24
    @State private var answerPulse = 0

    private var currentQuestion: QuestionModel {
        DataStore.shared.questions[appState.currentQuestionIndex]
    }

    private var descriptor: QuestionSceneDescriptor {
        QuestionSceneDescriptor.forQuestion(currentQuestion, index: appState.currentQuestionIndex)
    }

    private var scenePhase: QuestionScenePhase {
        if selectedOption != nil { return .answerSelected }
        return promptProgress < 0.95 ? .intro : .idle
    }

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: descriptor,
                pointCloud: appState.facePointCloud,
                phase: scenePhase,
                eventToken: answerPulse
            )

            Color.black.opacity(0.18)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                progressBar

                Spacer(minLength: 28)

                VStack(spacing: 28) {
                    QuestionHeader(descriptor: descriptor, questionNumber: appState.currentQuestionIndex + 1)

                    AnimatedQuestionText(
                        text: currentQuestion.prompt,
                        accentColor: descriptor.accent,
                        progress: promptProgress,
                        emphasisWords: descriptor.emphasisTokens(for: currentQuestion.prompt)
                    )
                    .padding(.horizontal, 6)

                    VStack(spacing: 16) {
                        ReactiveOptionCard(
                            label: "OPTION A",
                            text: currentQuestion.optionA,
                            accent: descriptor.accent,
                            secondary: descriptor.secondary,
                            isVisible: cardsVisible,
                            isSelected: selectedOption == 0,
                            isDimmed: selectedOption != nil && selectedOption != 0,
                            horizontalOffset: -descriptor.cardSpread,
                            action: { selectOption(0) }
                        )

                        ReactiveOptionCard(
                            label: "OPTION B",
                            text: currentQuestion.optionB,
                            accent: descriptor.secondary,
                            secondary: descriptor.accent,
                            isVisible: cardsVisible,
                            isSelected: selectedOption == 1,
                            isDimmed: selectedOption != nil && selectedOption != 1,
                            horizontalOffset: descriptor.cardSpread,
                            action: { selectOption(1) }
                        )
                    }
                }
                .padding(.horizontal, 22)
                .opacity(contentOpacity)
                .offset(y: contentOffset)

                Spacer()

                footerNote
                    .padding(.bottom, 20)
            }
        }
        .onAppear {
            SoundEngine.shared.startQuizAmbient()
            loadQuestion()
        }
        .onDisappear {
            SoundEngine.shared.stopQuizAmbient()
        }
        .onChange(of: appState.currentQuestionIndex) { _, _ in
            loadQuestion()
        }
    }

    private var topBar: some View {
        HStack(spacing: 16) {
            Button(action: stepBack) {
                if appState.currentQuestionIndex > 0 {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.theme.bone)
                        .frame(width: 40, height: 40)
                        .background(Color.theme.graphite.opacity(0.55))
                        .clipShape(Circle())
                } else {
                    Color.clear.frame(width: 40, height: 40)
                }
            }
            .buttonStyle(.plain)
            .disabled(appState.currentQuestionIndex == 0 || selectedOption != nil)

            Spacer()

            VStack(spacing: 4) {
                Text("PSYCHOLOGICAL AUDIT")
                    .style(.monoData)
                    .foregroundColor(descriptor.accent.opacity(0.9))

                Text("\(appState.currentQuestionIndex + 1) / 15")
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
            }

            Spacer()

            Circle()
                .fill(descriptor.secondary.opacity(0.8))
                .frame(width: 8, height: 8)
                .padding(.trailing, 8)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.theme.steel.opacity(0.65))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [descriptor.accent, descriptor.secondary],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(
                        width: geo.size.width * CGFloat(appState.currentQuestionIndex + 1) / CGFloat(DataStore.shared.questions.count)
                    )
            }
        }
        .frame(height: 5)
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    private var footerNote: some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform")
                .foregroundColor(descriptor.secondary.opacity(0.7))
            Text("Answer instinctively. The scene reacts to your choice.")
                .style(.caption)
                .foregroundColor(.theme.ash)
        }
    }

    private func loadQuestion() {
        selectedOption = nil
        questionShownAt = Date()
        promptProgress = 0
        cardsVisible = false
        contentOpacity = 0
        contentOffset = 24

        SoundEngine.shared.playQuestionIntro(
            category: currentQuestion.category,
            questionIndex: appState.currentQuestionIndex
        )

        withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.45)) {
            contentOpacity = 1
            contentOffset = 0
        }

        withAnimation(.easeOut(duration: reduceMotion ? 0.2 : 0.85)) {
            promptProgress = 1
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.05 : 0.16)) {
            withAnimation(.spring(response: 0.58, dampingFraction: 0.82)) {
                cardsVisible = true
            }
        }
    }

    private func stepBack() {
        guard appState.currentQuestionIndex > 0, selectedOption == nil else { return }

        if !appState.quizAnswers.isEmpty {
            appState.quizAnswers.removeLast()
        }

        withAnimation {
            appState.currentQuestionIndex -= 1
        }
    }

    private func selectOption(_ index: Int) {
        guard selectedOption == nil else { return }

        let hesitation = Date().timeIntervalSince(questionShownAt)

        SoundEngine.shared.playSelection(
            category: currentQuestion.category,
            hesitation: hesitation,
            questionIndex: appState.currentQuestionIndex
        )
        Haptics.shared.play(.medium)

        withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
            selectedOption = index
        }

        answerPulse += 1

        if appState.currentQuestionIndex == 14 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                Haptics.shared.play(.heavy)
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.32 : 0.82)) {
            SoundEngine.shared.playAdvance()
            advanceToNextQuestion()
        }
    }

    private func advanceToNextQuestion() {
        withAnimation(.easeInOut(duration: 0.22)) {
            contentOpacity = 0
            contentOffset = -14
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            if let selectedOption {
                appState.answerQuestion(optionIndex: selectedOption)
            }
        }
    }
}

private struct QuestionHeader: View {
    let descriptor: QuestionSceneDescriptor
    let questionNumber: Int

    var body: some View {
        VStack(spacing: 10) {
            Text(descriptor.family.title)
                .style(.monoData)
                .foregroundColor(descriptor.accent.opacity(0.95))

            Text(descriptor.heroLabel)
                .style(.body)
                .foregroundColor(.theme.smoke)
                .multilineTextAlignment(.center)

            HStack(spacing: 8) {
                Capsule()
                    .fill(descriptor.accent.opacity(0.85))
                    .frame(width: 42, height: 3)

                Text("NODE \(questionNumber)")
                    .style(.caption)
                    .foregroundColor(.theme.ash)

                Capsule()
                    .fill(descriptor.secondary.opacity(0.7))
                    .frame(width: 14, height: 3)
            }
        }
    }
}
