import SwiftUI

struct QuizView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedOption: Int? = nil
    @State private var focusedOption: Int? = nil
    @State private var animateOut = false
    @State private var showContent = false
    @State private var questionShownAt = Date()
    @State private var promptProgress: Double = 0
    @State private var sceneTrigger = 0
    @State private var pendingResidue: AnswerResidue? = nil
    @State private var pendingResidueSourceOption = 0
    @State private var residueTokenArrived = false

    private var currentQuestion: QuestionModel {
        DataStore.shared.questions[appState.currentQuestionIndex]
    }

    private var descriptor: QuestionSceneDescriptor {
        QuestionSceneDescriptor.forQuestion(currentQuestion, index: appState.currentQuestionIndex)
    }

    private var scenePhase: QuestionScenePhase {
        if animateOut { return .transition }
        if selectedOption != nil { return .answerSelected }
        return promptProgress < 0.95 ? .intro : .idle
    }

    private var focusedChoiceDescriptor: ChoiceCardDescriptor? {
        guard let focusedOption else { return nil }
        return ChoiceMetaFactory.descriptor(for: currentQuestion, optionIndex: focusedOption)
    }

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: descriptor,
                pointCloud: appState.facePointCloud,
                phase: scenePhase,
                eventToken: sceneTrigger
            )

            Color.black.opacity(0.28)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                    .opacity(animateOut ? 0 : 1)

                progressBar
                    .opacity(animateOut ? 0 : 1)

                Spacer().frame(height: 18)

                headerBlock
                    .opacity(animateOut ? 0 : 1)

                Spacer().frame(height: 20)

                if !animateOut {
                    contentBlock
                        .padding(.horizontal, 24)
                }

                Spacer()
            }

            if let pendingResidue {
                FlyingResidueToken(
                    residue: pendingResidue,
                    sourceOptionIndex: pendingResidueSourceOption,
                    arrived: residueTokenArrived
                )
                .allowsHitTesting(false)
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
        VStack(spacing: 10) {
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
                    Text(descriptor.family.title)
                        .style(.monoData)
                        .foregroundColor(descriptor.accent.opacity(0.95))

                    Text("\(appState.currentQuestionIndex + 1) / \(DataStore.shared.questions.count)")
                        .style(.caption)
                        .foregroundColor(.theme.smoke)
                }

                Spacer()

                Circle()
                    .fill(descriptor.secondary.opacity(0.85))
                    .frame(width: 8, height: 8)
                    .padding(.trailing, 8)
            }

            if !appState.answerResidues.isEmpty {
                DecisionResidueRail(residues: appState.answerResidues)
                    .padding(.horizontal, 4)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.theme.steel.opacity(0.58))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [descriptor.accent, descriptor.secondary],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(
                        width: geo.size.width
                            * CGFloat(appState.currentQuestionIndex + 1)
                            / CGFloat(DataStore.shared.questions.count)
                    )
                    .animation(.spring(response: 0.55, dampingFraction: 0.82), value: appState.currentQuestionIndex)
            }
        }
        .frame(height: 5)
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    private var headerBlock: some View {
        VStack(spacing: 16) {
            Text(currentQuestion.category.rawValue.uppercased())
                .style(.monoData)
                .foregroundColor(descriptor.secondary.opacity(0.92))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.25))
                .cornerRadius(999)

            AnimatedQuestionText(
                text: currentQuestion.prompt,
                accentColor: descriptor.accent,
                progress: promptProgress,
                emphasisWords: descriptor.emphasisTokens(for: currentQuestion.prompt)
            )
            .padding(.horizontal, 18)
            .opacity(showContent ? 1 : 0)
            .offset(y: showContent ? 0 : 18)

            Text(sceneHintText)
                .style(.caption)
                .foregroundColor(focusedChoiceDescriptor?.accent ?? .theme.smoke)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
                .opacity(showContent ? 0.95 : 0)
                .offset(y: showContent ? 0 : 8)
        }
        .padding(.horizontal, 12)
    }

    private var contentBlock: some View {
        VStack(spacing: 16) {
            ForEach([0, 1], id: \.self) { optionIndex in
                InteractiveChoiceCard(
                    question: currentQuestion,
                    sceneDescriptor: descriptor,
                    choiceDescriptor: ChoiceMetaFactory.descriptor(for: currentQuestion, optionIndex: optionIndex),
                    optionIndex: optionIndex,
                    questionIndex: appState.currentQuestionIndex,
                    commitTrigger: sceneTrigger,
                    isFocused: focusedOption == optionIndex,
                    isDimmed: selectedOption != nil
                        ? selectedOption != optionIndex
                        : (focusedOption != nil && focusedOption != optionIndex),
                    isCommitted: selectedOption == optionIndex,
                    onFocusChanged: { isActive in
                        guard selectedOption == nil else { return }
                        withAnimation(.easeOut(duration: 0.18)) {
                            focusedOption = isActive ? optionIndex : (focusedOption == optionIndex ? nil : focusedOption)
                        }
                    },
                    onCommit: {
                        commitSelection(optionIndex)
                    }
                )
            }
        }
        .opacity(showContent ? 1 : 0)
        .offset(y: showContent ? 0 : 24)
    }

    private var sceneHintText: String {
        if let focusedChoiceDescriptor {
            return focusedChoiceDescriptor.subtitle
        }

        switch descriptor.family {
        case .machiavellian:
            return "Touch a stance to inspect it. Release to bank the decision."
        case .resilience:
            return "Choose the posture your nervous system trusts under pressure."
        case .cognition:
            return "Pick the signal your mind follows when uncertainty sharpens."
        case .shadow:
            return "Touch the answer that feels a little too true."
        }
    }

    private func loadQuestion() {
        animateOut = false
        selectedOption = nil
        focusedOption = nil
        showContent = false
        promptProgress = 0
        pendingResidue = nil
        residueTokenArrived = false
        questionShownAt = Date()

        SoundEngine.shared.playQuestionIntro(
            category: currentQuestion.category,
            questionIndex: appState.currentQuestionIndex
        )

        withAnimation(.easeOut(duration: reduceMotion ? 0.16 : 0.42)) {
            showContent = true
        }

        withAnimation(.easeOut(duration: reduceMotion ? 0.18 : 0.82)) {
            promptProgress = 1
        }
    }

    private func stepBack() {
        guard appState.currentQuestionIndex > 0, selectedOption == nil else { return }
        withAnimation {
            appState.rewindQuestion()
        }
    }

    private func commitSelection(_ optionIndex: Int) {
        guard selectedOption == nil else { return }

        let hesitation = Date().timeIntervalSince(questionShownAt)
        let residue = appState.residueForCurrentQuestion(optionIndex: optionIndex)

        SoundEngine.shared.playSelection(
            category: currentQuestion.category,
            hesitation: hesitation,
            questionIndex: appState.currentQuestionIndex
        )
        Haptics.shared.play(.medium)

        withAnimation(.spring(response: 0.36, dampingFraction: 0.72)) {
            selectedOption = optionIndex
            focusedOption = optionIndex
        }

        sceneTrigger += 1

        if let residue {
            pendingResidue = residue
            pendingResidueSourceOption = optionIndex
            residueTokenArrived = false

            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.02 : 0.05)) {
                withAnimation(.spring(response: 0.58, dampingFraction: 0.80)) {
                    residueTokenArrived = true
                }
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.14 : 0.38)) {
                appState.registerResidue(residue)
                pendingResidue = nil
                residueTokenArrived = false
            }
        }

        if appState.currentQuestionIndex == DataStore.shared.questions.count - 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) {
                Haptics.shared.play(.heavy)
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.42 : 0.92)) {
            SoundEngine.shared.playAdvance()
            advanceToNextQuestion()
        }
    }

    private func advanceToNextQuestion() {
        withAnimation(.easeInOut(duration: reduceMotion ? 0.16 : 0.30)) {
            animateOut = true
        }

        Haptics.shared.play(.light)

        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.16 : 0.30)) {
            if let selectedOption {
                appState.answerQuestion(optionIndex: selectedOption)
            }
        }
    }
}
