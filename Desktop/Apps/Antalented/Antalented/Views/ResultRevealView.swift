import SwiftUI

struct ResultRevealView: View {
    @EnvironmentObject var appState: AppState

    @State private var timeElapsed: Double = 0
    @State private var timer: Timer?
    @State private var displayScore: Int = 0

    @State private var showThreatLevel = false
    @State private var showLine = false
    @State private var showName = false
    @State private var nameText = ""
    @State private var showSubtitle = false
    @State private var subtitleText = ""
    @State private var showCard = false
    @State private var cardFill = false
    @State private var cardSymbol = false
    @State private var cardText = false
    @State private var showButtons = false
    @State private var canSkipSequence = false
    @State private var sequenceGeneration = 0

    var archetype: ArchetypeModel? {
        appState.calculatedArchetype
    }

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: .resultRevealBackdrop,
                pointCloud: appState.facePointCloud,
                phase: showButtons ? .answerSelected : .intro,
                eventToken: displayScore
            )
            .opacity(0.95)

            Color.black.opacity(0.16).ignoresSafeArea()

            AnimatedFacePointCloudView(
                pointCloud: appState.facePointCloud,
                mode: showCard ? .reveal : .observe,
                accentColor: .theme.gold,
                secondaryColor: .theme.ember,
                intensity: 0.9,
                eventToken: displayScore
            )
            .frame(width: 380, height: 480)
            .opacity(showCard ? 0.16 : 0.0)

            VStack {
                if showThreatLevel {
                    VStack(spacing: 8) {
                        Text("PROFILE SCORE")
                            .style(.caption)
                            .foregroundColor(.theme.ash)

                        Text("\(displayScore)")
                            .style(.displayScore)
                            .foregroundColor(.theme.bone)
                            .shadow(color: .theme.blood.opacity(Double(displayScore) / 100.0), radius: 10)
                    }
                    .padding(.top, 60)
                    .transition(.move(edge: .bottom))
                }

                Spacer()
            }

            VStack {
                Spacer()

                if showLine {
                    Rectangle()
                        .fill(Color.theme.ember)
                        .frame(width: UIScreen.main.bounds.width * 0.6, height: 2)
                        .transition(.scale(scale: 0.0, anchor: .center))
                }

                if showName {
                    Text(nameText)
                        .style(.displayHero)
                        .foregroundColor(.theme.bone)
                        .multilineTextAlignment(.center)
                        .padding(.top, 16)
                }

                if showSubtitle {
                    Text(subtitleText)
                        .style(.headline)
                        .foregroundColor(.theme.smoke)
                        .padding(.top, 8)
                }

                Spacer()
            }
            .offset(y: showCard ? -150 : 0)
            .animation(.easeInOut(duration: 0.5), value: showCard)

            if showCard {
                VStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.theme.steel, lineWidth: 2)
                            .background(
                                cardFill
                                ? LinearGradient(colors: archetype?.cardGradient ?? [.black, .gray], startPoint: .bottom, endPoint: .top)
                                : LinearGradient(colors: [.clear], startPoint: .top, endPoint: .bottom)
                            )
                            .frame(width: 300, height: 400)

                        if cardSymbol {
                            if let generatedImage = appState.generatedArchetypeImage {
                                Image(uiImage: generatedImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 300, height: 240)
                                    .clipped()
                                    .offset(y: -50)
                                    .mask(RoundedRectangle(cornerRadius: 20))
                                    .transition(.scale)
                            } else if let selfie = appState.userSelfie {
                                Image(uiImage: selfie)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 300, height: 240)
                                    .clipped()
                                    .offset(y: -50)
                                    .mask(RoundedRectangle(cornerRadius: 20))
                                    .saturation(0)
                                    .contrast(1.2)
                                    .transition(.scale)
                            } else {
                                Image(systemName: archetype?.symbolName ?? "person.fill")
                                    .font(.system(size: 80))
                                    .foregroundColor(.theme.bone)
                                    .shadow(color: .white.opacity(0.5), radius: 10)
                                    .transition(.scale)
                            }
                        }

                        if cardText {
                            VStack {
                                Text("ARCHETYPE")
                                    .style(.monoData)
                                    .foregroundColor(.theme.ash)
                                    .padding(.top, 32)

                                Spacer()

                                Text(archetype?.name ?? "")
                                    .style(.headline)
                                    .foregroundColor(.theme.bone)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal)

                                Spacer()

                                Text(archetype?.rarityPercentile ?? "Top 1%")
                                    .style(.caption)
                                    .foregroundColor(.theme.gold)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.black.opacity(0.5))
                                    .cornerRadius(8)
                                    .padding(.bottom, 32)
                            }
                            .frame(width: 300, height: 400)
                        }
                    }
                    .rotation3DEffect(.degrees(5), axis: (x: 0, y: 1, z: 0))
                    .padding(.bottom, 20)

                    if canSkipSequence && !showButtons {
                        Text("Tap anywhere to skip")
                            .style(.caption)
                            .foregroundColor(.theme.ash)
                            .padding(.bottom, 12)
                    }

                    if showButtons {
                        Button(action: { appState.finishReveal() }) {
                            Text("Open My Dossier")
                                .style(.bodyEmphasis)
                                .foregroundColor(.white)
                                .padding(.vertical, 16)
                                .padding(.horizontal, 24)
                                .background(
                                    LinearGradient(colors: [.theme.blood, .theme.ember], startPoint: .leading, endPoint: .trailing)
                                )
                                .cornerRadius(12)
                        }
                        .transition(.opacity)
                    }
                }
                .transition(.opacity)
            }
        }
        .onAppear {
            startSequence()
        }
        .onDisappear {
            timer?.invalidate()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard canSkipSequence, !showButtons else { return }
            completeSequence()
        }
    }

    private func startSequence() {
        timeElapsed = 0
        displayScore = 0
        nameText = ""
        subtitleText = ""
        showThreatLevel = false
        showLine = false
        showName = false
        showSubtitle = false
        showCard = false
        cardFill = false
        cardSymbol = false
        cardText = false
        showButtons = false
        canSkipSequence = false
        sequenceGeneration += 1

        Haptics.shared.notify(.success)

        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            timeElapsed += 0.1
            handleTimeline()
        }
    }

    private func handleTimeline() {
        if timeElapsed >= 0.8 && !canSkipSequence {
            canSkipSequence = true
        }

        if timeElapsed >= 0.45 && !showThreatLevel {
            withAnimation { showThreatLevel = true }
        }

        if timeElapsed >= 0.6 && timeElapsed <= 1.4 {
            let progress = (timeElapsed - 0.6) / 0.8
            let target = archetype?.threatLevel ?? 88
            let current = Int(Double(target) * progress)
            if current > displayScore {
                displayScore = current
                if displayScore == 50 { Haptics.shared.play(.medium) }
                if displayScore == 75 { Haptics.shared.play(.heavy) }
            }
        }

        if timeElapsed >= 1.45 && displayScore < (archetype?.threatLevel ?? 88) {
            displayScore = archetype?.threatLevel ?? 88
            Haptics.shared.dramaticRumble()
        }

        if timeElapsed >= 1.35 && !showLine {
            withAnimation { showLine = true }
        }

        if timeElapsed >= 1.55 && !showName {
            showName = true
            typewriterName()
        }

        if timeElapsed >= 1.82 && !showSubtitle {
            showSubtitle = true
            typewriterSubtitle()
        }

        if timeElapsed >= 1.95 && !showCard {
            withAnimation { showCard = true }
        }

        if timeElapsed >= 2.08 && !cardFill {
            withAnimation { cardFill = true }
        }

        if timeElapsed >= 2.22 && !cardSymbol {
            withAnimation { cardSymbol = true }
        }

        if timeElapsed >= 2.38 && !cardText {
            withAnimation { cardText = true }
        }

        if timeElapsed >= 2.6 && !showButtons {
            withAnimation { showButtons = true }
            timer?.invalidate()
        }
    }

    private func completeSequence() {
        timer?.invalidate()
        sequenceGeneration += 1
        displayScore = archetype?.threatLevel ?? 88
        showThreatLevel = true
        showLine = true
        showName = true
        nameText = archetype?.name.uppercased() ?? ""
        showSubtitle = true
        subtitleText = archetype?.subtitle ?? ""
        showCard = true
        cardFill = true
        cardSymbol = true
        cardText = true
        showButtons = true
    }

    private func typewriterName() {
        let name = archetype?.name.uppercased() ?? ""
        let generation = sequenceGeneration
        for (index, char) in name.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.018) {
                guard generation == sequenceGeneration else { return }
                nameText.append(char)
            }
        }
    }

    private func typewriterSubtitle() {
        let subtitle = archetype?.subtitle ?? ""
        let generation = sequenceGeneration
        for (index, char) in subtitle.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.012) {
                guard generation == sequenceGeneration else { return }
                subtitleText.append(char)
            }
        }
    }
}
