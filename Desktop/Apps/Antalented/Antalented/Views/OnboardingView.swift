import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState

    @State private var page = 0
    @State private var selectedIntents: Set<CalibrationIntent> = [.decodeSelf]
    @State private var toneMix: Double = 0.5

    private let totalPages = 3

    private var tone: CalibrationTone {
        CalibrationTone.from(mix: toneMix)
    }

    private var orderedIntents: [CalibrationIntent] {
        CalibrationIntent.allCases.filter { selectedIntents.contains($0) }
    }

    private var topBarTitle: String {
        page == 0 ? "START" : "CALIBRATION"
    }

    private var backgroundPage: Int {
        min(page, totalPages - 1)
    }

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: .onboarding(page: backgroundPage),
                pointCloud: nil,
                phase: .idle,
                eventToken: page
            )

            Color.black.opacity(0.34).ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                Group {
                    switch page {
                    case 0:
                        QuickStartPage {
                            advance()
                        }
                    case 1:
                        IntentCalibrationPage(
                            selectedIntents: $selectedIntents,
                            onContinue: {
                                advance()
                            }
                        )
                    default:
                        ToneCalibrationPage(
                            toneMix: $toneMix,
                            intents: orderedIntents,
                            onComplete: {
                                CalibrationProfileSnapshot.save(
                                    intents: orderedIntents,
                                    tone: tone
                                )
                                Haptics.shared.play(.heavy)
                                appState.completeOnboarding()
                            }
                        )
                    }
                }
                .padding(.top, 28)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            let snapshot = CalibrationProfileSnapshot.load()
            selectedIntents = Set(snapshot.intents)
            toneMix = snapshot.tone.mix
            SoundEngine.shared.startQuizAmbient()
        }
        .onDisappear {
            SoundEngine.shared.stopQuizAmbient()
        }
        .animation(.easeInOut(duration: 0.34), value: page)
    }

    private var topBar: some View {
        VStack(spacing: 16) {
            HStack {
                if page > 0 {
                    Button(action: retreat) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.theme.bone)
                            .frame(width: 42, height: 42)
                            .background(Color.theme.graphite.opacity(0.72))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(width: 42, height: 42)
                }

                Spacer()

                Text(topBarTitle)
                    .style(.monoData)
                    .foregroundColor(.theme.ember)

                Spacer()

                Color.clear.frame(width: 42, height: 42)
            }

            HStack(spacing: 10) {
                ForEach(0..<totalPages, id: \.self) { index in
                    Capsule()
                        .fill(index <= page ? Color.theme.ember : Color.theme.steel.opacity(0.82))
                        .frame(width: index == page ? 40 : 14, height: 6)
                }
            }
        }
        .padding(.top, 18)
    }

    private func advance() {
        CalibrationProfileSnapshot.save(
            intents: orderedIntents,
            tone: tone
        )
        QuizAudioDirector.shared.playOnboardingAdvance()
        Haptics.shared.play(.light)

        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            page = min(totalPages - 1, page + 1)
        }
    }

    private func retreat() {
        QuizAudioDirector.shared.playIntentToggle()
        Haptics.shared.play(.light)
        withAnimation(.easeOut(duration: 0.24)) {
            page = max(0, page - 1)
        }
    }
}

private struct QuickStartPage: View {
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                Text("15 questions. 1 selfie. About 2 minutes.")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)

                Text("We build your profile, then show the locked preview.")
                    .style(.headline)
                    .foregroundColor(.theme.ember)

                Text("Move quickly. Pick the card that fits better. No right answers, just cleaner signal.")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
                    .lineSpacing(4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer().frame(height: 28)

            VStack(spacing: 14) {
                QuickStartStep(index: "01", title: "Fast calibration", detail: "Three short setup choices before the sequence starts.")
                QuickStartStep(index: "02", title: "Binary questions", detail: "Tap left or right. The answer mechanic stays the same.")
                QuickStartStep(index: "03", title: "Locked preview", detail: "Your selfie and profile feed directly into the dossier paywall.")
            }

            Spacer()

            Button(action: onContinue) {
                Text("Start")
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background(
                        LinearGradient(
                            colors: [.theme.blood, .theme.ember],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .padding(.top, 24)
        }
    }
}

private struct QuickStartStep: View {
    let index: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text(index)
                .style(.monoData)
                .foregroundColor(.theme.gold)
                .frame(width: 42, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .style(.bodyEmphasis)
                    .foregroundColor(.theme.bone)

                Text(detail)
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
                    .lineSpacing(3)
            }

            Spacer()
        }
        .padding(18)
        .background(Color.theme.graphite.opacity(0.82))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.theme.steel.opacity(0.72), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }
}

private struct LegacyIntroPage: View {
    let onContinue: () -> Void

    @State private var showIllustration = false
    @State private var showHeadline = false
    @State private var showBody = false
    @State private var showButton = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(Color.theme.white.opacity(0.04))
                    .frame(width: 260, height: 260)
                    .blur(radius: 26)

                AnimatedFacePointCloudView(
                    pointCloud: nil,
                    mode: .observe,
                    accentColor: .theme.frost,
                    secondaryColor: .theme.gold,
                    intensity: 0.9,
                    showsConnections: true
                )
                .frame(width: 240, height: 280)
            }
            .frame(maxWidth: .infinity)
            .frame(height: UIScreen.main.bounds.height * 0.42)
            .scaleEffect(showIllustration ? 1.0 : 0.88)
            .opacity(showIllustration ? 1.0 : 0.0)

            VStack(alignment: .leading, spacing: 16) {
                Text("Society Labeled You")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)
                    .offset(y: showHeadline ? 0 : 20)
                    .opacity(showHeadline ? 1.0 : 0.0)

                Text("Depressed. Anxious. Difficult.")
                    .style(.headline)
                    .foregroundColor(.theme.ember)
                    .opacity(showHeadline ? 1.0 : 0.0)

                Text("What if they were measuring the wrong things entirely?")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
                    .opacity(showBody ? 1.0 : 0.0)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer()

            Button(action: onContinue) {
                Text("Continue")
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background(
                        LinearGradient(
                            colors: [.theme.blood, .theme.ember],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .padding(24)
            .offset(y: showButton ? 0 : 40)
            .opacity(showButton ? 1.0 : 0.0)
        }
        .onAppear {
            withAnimation(.dramaticEnter) { showIllustration = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.easeOut(duration: 0.55)) { showHeadline = true }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
                withAnimation(.easeIn(duration: 0.5)) { showBody = true }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.58) {
                withAnimation(.dramaticEnter) { showButton = true }
            }
        }
    }
}

private struct LegacyThreatPage: View {
    let onContinue: () -> Void

    @State private var threatLevel: Double = 0
    @State private var showContent = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(alignment: .leading, spacing: 18) {
                Text("We Don't Measure Happiness")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)

                Text("We Measure Threat Level")
                    .style(.headline)
                    .foregroundColor(.theme.blood)

                Text("Your profile contains useful signals other systems ignore. Answer honestly and the scene will adapt with you.")
                    .style(.body)
                    .foregroundColor(.theme.smoke)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("THREAT INDEX")
                            .style(.monoData)
                            .foregroundColor(.theme.ash)
                        Spacer()
                        Text("\(Int(threatLevel))")
                            .style(.displayScore)
                            .foregroundColor(.theme.bone)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.theme.graphite.opacity(0.75))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [.theme.frost, .theme.ember, .theme.blood],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geo.size.width * (threatLevel / 100))
                        }
                    }
                    .frame(height: 14)
                }
                .padding(.top, 18)
            }
            .padding(.horizontal, 24)
            .opacity(showContent ? 1.0 : 0.0)

            Spacer()

            Button(action: onContinue) {
                Text("Continue")
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background(
                        LinearGradient(
                            colors: [.theme.blood, .theme.ember],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .padding(24)
            .opacity(showContent ? 1.0 : 0.0)
        }
        .onAppear {
            withAnimation(.easeIn(duration: 0.45)) { showContent = true }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.easeOut(duration: 0.75)) {
                    threatLevel = 85
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) { Haptics.shared.play(.light) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.58) { Haptics.shared.play(.medium) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.82) { Haptics.shared.play(.heavy) }
            }
        }
    }
}

private struct LegacyProtocolPage: View {
    let onContinue: () -> Void

    @State private var showContent = false
    @State private var showItems = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 16) {
                Text("The Protocol")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)

                Text("What waits inside the system.")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
            }
            .padding(.horizontal, 24)
            .opacity(showContent ? 1.0 : 0.0)

            Spacer().frame(height: 40)

            VStack(alignment: .leading, spacing: 24) {
                BenefitRow(
                    icon: "brain.head.profile",
                    title: "Reactive Motion Scenes",
                    subtitle: "Each prompt now behaves like a different psychological environment."
                )
                BenefitRow(
                    icon: "list.bullet.clipboard",
                    title: "Adaptive Questions",
                    subtitle: "Cards enter, react, and collapse with your answer."
                )
                BenefitRow(
                    icon: "faceid",
                    title: "Face Reveal Sequence",
                    subtitle: "Your selfie becomes the visual center of the analysis sequence."
                )
            }
            .padding(.horizontal, 32)
            .opacity(showItems ? 1.0 : 0.0)
            .offset(y: showItems ? 0 : 18)

            Spacer()

            Button(action: onContinue) {
                Text("Continue")
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background(
                        LinearGradient(
                            colors: [.theme.blood, .theme.ember],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .padding(24)
            .opacity(showContent ? 1.0 : 0.0)
        }
        .onAppear {
            withAnimation(.dramaticEnter) { showContent = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.easeOut(duration: 0.55)) { showItems = true }
            }
        }
    }
}

private struct BenefitRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.theme.steel.opacity(0.55))
                    .frame(width: 48, height: 48)

                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(.theme.ember)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .style(.headline)
                    .foregroundColor(.theme.bone)

                Text(subtitle)
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
            }
        }
    }
}

private struct LegacyRarityPage: View {
    let onContinue: () -> Void

    @State private var showCard = false
    @State private var showText = false
    @State private var cardTilt: Double = -6

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                RoundedRectangle(cornerRadius: 22)
                    .stroke(Color.theme.gold, lineWidth: 1)
                    .background(Color.theme.obsidian)
                    .frame(width: 210, height: 270)
                    .overlay(
                        AnimatedFacePointCloudView(
                            pointCloud: nil,
                            mode: .reveal,
                            accentColor: .theme.gold,
                            secondaryColor: .theme.ember,
                            intensity: 0.6
                        )
                        .frame(width: 180, height: 220)
                        .opacity(0.48)
                    )
                    .overlay(
                        Text("???")
                            .style(.displayLarge)
                            .foregroundColor(.theme.gold)
                    )
                    .rotation3DEffect(.degrees(cardTilt), axis: (x: 1, y: 0, z: 0))
                    .shadow(color: .theme.gold.opacity(0.28), radius: 20)
            }
            .frame(height: UIScreen.main.bounds.height * 0.42)
            .offset(y: showCard ? 0 : 24)
            .opacity(showCard ? 1.0 : 0.0)

            VStack(alignment: .leading, spacing: 16) {
                Text("Most People Are Common")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)

                Text("Are You?")
                    .style(.headline)
                    .foregroundColor(.theme.gold)

                Text("Complete the audit. Let the app construct your shadow profile and turn your selfie into moving structure.")
                    .style(.body)
                    .foregroundColor(.theme.bone)
            }
            .padding(.horizontal, 24)
            .opacity(showText ? 1.0 : 0.0)

            Spacer()

            Button(action: onContinue) {
                Text("Continue to calibration")
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        LinearGradient(
                            colors: [.theme.blood, .theme.ember],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(14)
                    .shadow(color: .theme.ember.opacity(0.45), radius: 10)
            }
            .padding(24)
            .opacity(showText ? 1.0 : 0.0)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true)) {
                cardTilt = 6
            }

            withAnimation(.dramaticEnter) { showCard = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.easeIn(duration: 0.45)) { showText = true }
            }
        }
    }
}

private struct IntentCalibrationPage: View {
    @Binding var selectedIntents: Set<CalibrationIntent>
    let onContinue: () -> Void

    private var orderedIntents: [CalibrationIntent] {
        CalibrationIntent.allCases.filter { selectedIntents.contains($0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                Text("What do you want from this readout?")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)

                Text("Select one or more. This changes the framing of the dossier and the premium preview.")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
                    .lineSpacing(4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer().frame(height: 24)

            VStack(spacing: 14) {
                ForEach(CalibrationIntent.allCases) { intent in
                    Button(action: {
                        if selectedIntents.contains(intent) {
                            if selectedIntents.count > 1 {
                                selectedIntents.remove(intent)
                            }
                        } else {
                            selectedIntents.insert(intent)
                        }
                        QuizAudioDirector.shared.playIntentToggle()
                        Haptics.shared.play(.light)
                    }) {
                        HStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(selectedIntents.contains(intent) ? Color.theme.ember.opacity(0.18) : Color.theme.steel.opacity(0.75))
                                    .frame(width: 46, height: 46)

                                Image(systemName: intent.symbol)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(selectedIntents.contains(intent) ? .theme.ember : .theme.smoke)
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text(intent.title)
                                    .style(.bodyEmphasis)
                                    .foregroundColor(.theme.bone)

                                Text(intent.subtitle)
                                    .style(.caption)
                                    .foregroundColor(.theme.smoke)
                            }

                            Spacer()

                            Image(systemName: selectedIntents.contains(intent) ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20))
                                .foregroundColor(selectedIntents.contains(intent) ? .theme.gold : .theme.ash)
                        }
                        .padding(18)
                        .background(Color.theme.graphite.opacity(0.86))
                        .overlay(
                            RoundedRectangle(cornerRadius: 22)
                                .stroke(
                                    selectedIntents.contains(intent)
                                        ? Color.theme.ember.opacity(0.28)
                                        : Color.theme.steel.opacity(0.80),
                                    lineWidth: 1
                                )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer()

            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("CALIBRATION PREVIEW")
                        .style(.monoData)
                        .foregroundColor(.theme.ash)

                    Text(
                        orderedIntents.first?.previewHeadline
                            ?? CalibrationIntent.decodeSelf.previewHeadline
                    )
                    .style(.body)
                    .foregroundColor(.theme.bone)

                    Text("\(orderedIntents.count) focus \(orderedIntents.count == 1 ? "track" : "tracks") selected")
                        .style(.caption)
                        .foregroundColor(.theme.smoke)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: onContinue) {
                    Text("Continue")
                        .style(.bodyEmphasis)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 17)
                        .background(
                            LinearGradient(
                                colors: [.theme.blood, .theme.ember],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 24)
        }
    }
}

private struct ToneCalibrationPage: View {
    @Binding var toneMix: Double
    let intents: [CalibrationIntent]
    let onComplete: () -> Void

    private var tone: CalibrationTone {
        CalibrationTone.from(mix: toneMix)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Choose the voice of the system.")
                    .style(.displayLarge)
                    .foregroundColor(.theme.bone)

                Text("This does not change the result. It changes how the dossier speaks to you.")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
                    .lineSpacing(4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer().frame(height: 28)

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Clinical")
                        .style(.caption)
                        .foregroundColor(.theme.ash)

                    Spacer()

                    Text("Unfiltered")
                        .style(.caption)
                        .foregroundColor(.theme.ash)
                }

                Slider(
                    value: Binding(
                        get: { toneMix },
                        set: { newValue in
                            toneMix = newValue
                            QuizAudioDirector.shared.playToneScrub()
                        }
                    ),
                    in: 0...1
                )
                .tint(.theme.ember)

                HStack {
                    ForEach(CalibrationTone.allCases) { option in
                        VStack(spacing: 4) {
                            Text(option.label)
                                .style(.bodyEmphasis)
                                .foregroundColor(tone == option ? .theme.bone : .theme.ash)
                            Text(option.subtitle)
                                .style(.caption)
                                .foregroundColor(.theme.smoke)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(20)
            .background(Color.theme.graphite.opacity(0.86))
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(Color.theme.ember.opacity(0.22), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 22))

            Spacer().frame(height: 26)

            VStack(alignment: .leading, spacing: 12) {
                Text("PREVIEWED MODULES")
                    .style(.monoData)
                    .foregroundColor(.theme.ash)

                HStack(spacing: 14) {
                    CalibrationPreviewCard(
                        title: "Dominant Vector",
                        subtitle: intents.first?.compactTitle ?? "Self read",
                        tint: .theme.ember
                    )

                    CalibrationPreviewCard(
                        title: "Blind Spot",
                        subtitle: tone.label,
                        tint: .theme.gold
                    )

                    CalibrationPreviewCard(
                        title: "Daily Protocol",
                        subtitle: "Locked",
                        tint: .theme.frost
                    )
                }

                Text(
                    CalibrationProfileSnapshot(
                        intents: intents.isEmpty ? [.decodeSelf] : intents,
                        tone: tone
                    ).onboardingTease
                )
                .style(.body)
                .foregroundColor(.theme.bone)
                .lineSpacing(4)
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer()

            Button(action: onComplete) {
                Text("Start")
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background(
                        LinearGradient(
                            colors: [.theme.blood, .theme.ember],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .padding(.top, 18)
        }
    }
}

private struct CalibrationPreviewCard: View {
    let title: String
    let subtitle: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .style(.caption)
                .foregroundColor(tint)

            Spacer()

            Text(subtitle)
                .style(.bodyEmphasis)
                .foregroundColor(.theme.bone)
                .blur(radius: 1.2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .background(Color.theme.graphite.opacity(0.82))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(tint.opacity(0.20), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct HoldToBeginButton: View {
    let title: String
    let subtitle: String
    let action: () -> Void

    @State private var progress: CGFloat = 0

    var body: some View {
        VStack(spacing: 12) {
            Text(subtitle)
                .style(.caption)
                .foregroundColor(.theme.smoke)

            Text(title)
                .style(.bodyEmphasis)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .background(
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.theme.graphite.opacity(0.92))

                        RoundedRectangle(cornerRadius: 16)
                            .fill(
                                LinearGradient(
                                    colors: [.theme.blood, .theme.ember],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(maxWidth: .infinity)
                            .mask(
                                GeometryReader { geo in
                                    Rectangle()
                                        .frame(width: max(24, geo.size.width * progress))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            )
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.theme.ember.opacity(0.24), lineWidth: 1)
                )
                .onLongPressGesture(
                    minimumDuration: 0.58,
                    maximumDistance: 28,
                    pressing: { pressing in
                        if pressing {
                            QuizAudioDirector.shared.playHoldCharge()
                        }
                        withAnimation(pressing ? .linear(duration: 0.58) : .easeOut(duration: 0.18)) {
                            progress = pressing ? 1.0 : 0.0
                        }
                    },
                    perform: action
                )
        }
    }
}
