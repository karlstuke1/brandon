import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState
    @State private var currentPage = 0

    private var descriptor: QuestionSceneDescriptor {
        .onboarding(page: currentPage)
    }

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: descriptor,
                pointCloud: nil,
                phase: .idle,
                eventToken: currentPage
            )

            Color.black.opacity(0.28).ignoresSafeArea()

            if currentPage == 0 {
                OnboardingPage1(onNext: nextPage, onSkip: skipToQuiz)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else if currentPage == 1 {
                OnboardingPage2(onNext: nextPage)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else if currentPage == 2 {
                OnboardingPage3(onNext: nextPage)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else if currentPage == 3 {
                OnboardingPage4(onStart: startQuiz)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
        }
        .animation(.easeInOut(duration: 0.4), value: currentPage)
    }

    private func nextPage() {
        Haptics.shared.play(.light)
        currentPage += 1
    }

    private func skipToQuiz() {
        startQuiz()
    }

    private func startQuiz() {
        Haptics.shared.play(.heavy)
        appState.completeOnboarding()
    }
}

struct OnboardingPage1: View {
    var onNext: () -> Void
    var onSkip: () -> Void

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

            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    Circle().fill(Color.theme.bone).frame(width: 8, height: 8)
                    Circle().stroke(Color.theme.steel).frame(width: 8, height: 8)
                    Circle().stroke(Color.theme.steel).frame(width: 8, height: 8)
                    Circle().stroke(Color.theme.steel).frame(width: 8, height: 8)
                }

                Button(action: onNext) {
                    Text("Continue")
                        .style(.body)
                        .foregroundColor(.theme.bone)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.theme.graphite.opacity(0.88))
                        .cornerRadius(14)
                }

                Button(action: onSkip) {
                    Text("Skip")
                        .style(.caption)
                        .foregroundColor(.theme.ash)
                }
            }
            .padding(24)
            .offset(y: showButton ? 0 : 40)
            .opacity(showButton ? 1.0 : 0.0)
        }
        .onAppear {
            withAnimation(.dramaticEnter) { showIllustration = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                withAnimation(.easeOut(duration: 0.55)) { showHeadline = true }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                withAnimation(.easeIn(duration: 0.5)) { showBody = true }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                withAnimation(.dramaticEnter) { showButton = true }
            }
        }
    }
}

struct OnboardingPage2: View {
    var onNext: () -> Void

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
                                .fill(LinearGradient(colors: [.theme.frost, .theme.ember, .theme.blood], startPoint: .leading, endPoint: .trailing))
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

            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    Circle().stroke(Color.theme.steel).frame(width: 8, height: 8)
                    Circle().fill(Color.theme.bone).frame(width: 8, height: 8)
                    Circle().stroke(Color.theme.steel).frame(width: 8, height: 8)
                    Circle().stroke(Color.theme.steel).frame(width: 8, height: 8)
                }

                Button(action: onNext) {
                    Text("Continue")
                        .style(.body)
                        .foregroundColor(.theme.bone)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.theme.graphite.opacity(0.88))
                        .cornerRadius(14)
                }
            }
            .padding(24)
            .opacity(showContent ? 1.0 : 0.0)
        }
        .onAppear {
            withAnimation(.easeIn(duration: 0.45)) { showContent = true }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                withAnimation(.easeOut(duration: 1.35)) {
                    threatLevel = 85
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { Haptics.shared.play(.light) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) { Haptics.shared.play(.medium) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) { Haptics.shared.play(.heavy) }
            }
        }
    }
}

struct OnboardingPage3: View {
    var onNext: () -> Void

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
                BenefitRow(icon: "brain.head.profile", title: "Reactive Motion Scenes", subtitle: "Each prompt now behaves like a different psychological environment.")
                BenefitRow(icon: "list.bullet.clipboard", title: "Adaptive Questions", subtitle: "Cards enter, react, and collapse with your answer.")
                BenefitRow(icon: "faceid", title: "Point-Cloud Face Reveal", subtitle: "Your selfie becomes live geometry for the analysis sequence.")
            }
            .padding(.horizontal, 32)
            .opacity(showItems ? 1.0 : 0.0)
            .offset(y: showItems ? 0 : 18)

            Spacer()

            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    Circle().stroke(Color.theme.steel).frame(width: 8, height: 8)
                    Circle().stroke(Color.theme.steel).frame(width: 8, height: 8)
                    Circle().fill(Color.theme.bone).frame(width: 8, height: 8)
                    Circle().stroke(Color.theme.steel).frame(width: 8, height: 8)
                }

                Button(action: onNext) {
                    Text("Continue")
                        .style(.body)
                        .foregroundColor(.theme.bone)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.theme.graphite.opacity(0.88))
                        .cornerRadius(14)
                }
            }
            .padding(24)
            .opacity(showContent ? 1.0 : 0.0)
        }
        .onAppear {
            withAnimation(.dramaticEnter) { showContent = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                withAnimation(.easeOut(duration: 0.8)) { showItems = true }
            }
        }
    }
}

struct BenefitRow: View {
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

struct OnboardingPage4: View {
    var onStart: () -> Void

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

            Button(action: onStart) {
                Text("Begin Analysis")
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        LinearGradient(colors: [.theme.blood, .theme.ember], startPoint: .leading, endPoint: .trailing)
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                withAnimation(.easeIn(duration: 0.45)) { showText = true }
            }
        }
    }
}
