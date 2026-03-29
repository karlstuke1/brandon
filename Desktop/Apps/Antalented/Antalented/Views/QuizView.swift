import SwiftUI

struct QuizView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var presentedAt = Date()
    @State private var isAdvancing = false
    @State private var chapterInsight: ChapterInsightPayload? = nil
    @State private var promptProgress: Double = 0
    @State private var showInteractionStage = false
    @State private var introToken = 0

    private var currentQuestion: QuestionModel {
        DataStore.shared.questions[appState.currentQuestionIndex]
    }

    private var descriptor: QuestionSceneDescriptor {
        QuestionSceneDescriptor.forQuestion(
            currentQuestion,
            index: appState.currentQuestionIndex
        )
    }

    private var blueprint: QuestionExperienceBlueprint {
        QuestionExperienceBlueprint.blueprint(
            for: currentQuestion,
            index: appState.currentQuestionIndex
        )
    }

    private var chapter: QuizChapter {
        QuizChapter.forQuestionIndex(appState.currentQuestionIndex)
    }

    private var calibration: CalibrationProfileSnapshot {
        CalibrationProfileSnapshot.load()
    }

    private var profilePreview: DecisionSignalProfile {
        appState.decisionProfile
    }

    private var scenePhase: QuestionScenePhase {
        if isAdvancing { return .transition }
        return showInteractionStage ? .idle : .intro
    }

    private var questionRevealDelay: Double {
        reduceMotion ? 0.02 : 0.18
    }

    private var chapterInsightDismissDelay: Double {
        reduceMotion ? 0.32 : 0.62
    }

    private var chapterAdvanceDelay: Double {
        reduceMotion ? 0.42 : 0.76
    }

    private var standardAdvanceDelay: Double {
        reduceMotion ? 0.08 : 0.22
    }

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: descriptor,
                pointCloud: appState.facePointCloud,
                phase: scenePhase,
                eventToken: appState.currentQuestionIndex
            )

            Color.black.opacity(0.34)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                ChapterProgressHeader(
                    chapter: chapter,
                    questionIndex: appState.currentQuestionIndex,
                    canGoBack: appState.currentQuestionIndex > 0 && !isAdvancing,
                    calibration: calibration,
                    onBack: stepBack
                )
                .padding(.top, 18)
                .padding(.horizontal, 20)

                if !appState.answerResidues.isEmpty {
                    ResidueLedgerStrip(residues: appState.answerResidues)
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                }

                Spacer().frame(height: 18)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        legacyIntroBlock
                            .padding(.horizontal, 18)

                        HStack(spacing: 10) {
                            SignalPill(label: blueprint.ambientLabel, tint: descriptor.accent)
                            SignalPill(label: profilePreview.executionBiasTitle, tint: descriptor.secondary)
                        }
                        .padding(.horizontal, 20)
                        .opacity(showInteractionStage ? 1 : 0)
                        .offset(y: showInteractionStage ? 0 : 12)

                        interactionSurface
                            .padding(.horizontal, 20)
                            .id(appState.currentQuestionIndex)
                            .opacity(showInteractionStage ? 1 : 0)
                            .offset(y: showInteractionStage ? 0 : 24)
                            .allowsHitTesting(showInteractionStage && !isAdvancing)

                        Spacer().frame(height: 24)
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
            }

            if let chapterInsight {
                ChapterInsightOverlay(payload: chapterInsight)
            }
        }
        .onAppear {
            SoundEngine.shared.startQuizAmbient()
            beginQuestionPresentation()
        }
        .onDisappear {
            SoundEngine.shared.stopQuizAmbient()
            introToken += 1
        }
        .onChange(of: appState.currentQuestionIndex) { _, _ in
            beginQuestionPresentation()
        }
        .animation(.easeInOut(duration: 0.26), value: appState.currentQuestionIndex)
        .animation(.easeInOut(duration: 0.24), value: chapterInsight != nil)
        .animation(.easeOut(duration: 0.22), value: showInteractionStage)
    }

    private var legacyIntroBlock: some View {
        VStack(spacing: 16) {
            Text(blueprint.eyebrow)
                .style(.monoData)
                .foregroundColor(descriptor.secondary.opacity(0.94))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.25))
                .cornerRadius(999)

            AnimatedQuestionText(
                text: blueprint.prompt,
                accentColor: descriptor.accent,
                progress: promptProgress,
                emphasisWords: descriptor.emphasisTokens(for: blueprint.prompt)
            )
            .padding(.horizontal, 14)

            Text(blueprint.hint)
                .style(.caption)
                .foregroundColor(.theme.smoke)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
                .opacity(promptProgress > 0.45 ? 0.96 : 0)
                .offset(y: promptProgress > 0.45 ? 0 : 8)
        }
    }

    @ViewBuilder
    private var interactionSurface: some View {
        switch blueprint.style {
        case .duelSwipe:
            DuelSwipeChoiceView(
                blueprint: blueprint,
                descriptor: descriptor,
                onCommit: commitSelection
            )

        case .spectrum:
            AxisSelectionView(
                blueprint: blueprint,
                descriptor: descriptor,
                style: .spectrum,
                onCommit: commitSelection
            )

        case .holdChoice:
            HoldChoiceView(
                blueprint: blueprint,
                descriptor: descriptor,
                onCommit: commitSelection
            )

        case .timeline:
            AxisSelectionView(
                blueprint: blueprint,
                descriptor: descriptor,
                style: .timeline,
                onCommit: commitSelection
            )

        case .mirrorReveal:
            MirrorRevealChoiceView(
                blueprint: blueprint,
                descriptor: descriptor,
                onCommit: commitSelection
            )
        }
    }

    private func stepBack() {
        guard appState.currentQuestionIndex > 0, !isAdvancing else { return }
        Haptics.shared.play(.light)
        appState.rewindQuestion()
    }

    private func beginQuestionPresentation() {
        introToken += 1
        let token = introToken

        isAdvancing = false
        showInteractionStage = reduceMotion
        promptProgress = 0

        SoundEngine.shared.playQuestionIntro(
            category: currentQuestion.category,
            questionIndex: appState.currentQuestionIndex
        )

        withAnimation(.easeOut(duration: reduceMotion ? 0.16 : 0.78)) {
            promptProgress = 1
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + questionRevealDelay) {
            guard token == introToken else { return }
            presentedAt = Date()
            withAnimation(.easeOut(duration: reduceMotion ? 0.16 : 0.28)) {
                showInteractionStage = true
            }
        }
    }

    private func commitSelection(_ optionIndex: Int) {
        guard !isAdvancing else { return }
        isAdvancing = true

        let hesitation = Date().timeIntervalSince(presentedAt)
        let residue = appState.residueForCurrentQuestion(optionIndex: optionIndex)

        let syntheticResidues: [AnswerResidue]
        if let residue {
            syntheticResidues = appState.answerResidues + [residue]
        } else {
            syntheticResidues = appState.answerResidues
        }

        let syntheticAnswers = appState.quizAnswers + [optionIndex]
        let syntheticProfile = DecisionSignalProfile.from(
            answers: syntheticAnswers,
            residues: syntheticResidues
        )

        QuizAudioDirector.shared.playSelection(
            style: blueprint.style,
            hesitation: hesitation,
            questionIndex: appState.currentQuestionIndex
        )

        if reduceMotion {
            Haptics.shared.play(.light)
        } else {
            Haptics.shared.play(.medium)
        }

        if let residue {
            appState.registerResidue(residue)
        }

        if QuizChapter.isEnd(questionIndex: appState.currentQuestionIndex) {
            let payload = QuestionExperienceBlueprint.chapterInsight(
                for: chapter,
                profile: syntheticProfile,
                recentResidues: syntheticResidues
            )

            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                chapterInsight = payload
            }

            QuizAudioDirector.shared.playChapterSeal(for: chapter)

            DispatchQueue.main.asyncAfter(deadline: .now() + chapterInsightDismissDelay) {
                withAnimation(.easeOut(duration: 0.22)) {
                    chapterInsight = nil
                }
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + chapterAdvanceDelay) {
                appState.answerQuestion(optionIndex: optionIndex)
                isAdvancing = false
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + standardAdvanceDelay) {
                appState.answerQuestion(optionIndex: optionIndex)
                isAdvancing = false
            }
        }
    }
}
