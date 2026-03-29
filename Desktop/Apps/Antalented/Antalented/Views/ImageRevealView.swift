import SwiftUI

struct ImageRevealView: View {
    @EnvironmentObject var appState: AppState

    @State private var imageOpacity: Double = 0
    @State private var textOpacity: Double = 0
    @State private var buttonOpacity: Double = 0
    @State private var didStartReveal = false

    private var isWaitingForGeneratedImage: Bool {
        appState.isGeneratingArchetypeImage && appState.generatedArchetypeImage == nil
    }

    var body: some View {
        ZStack {
            Color.theme.void.ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                VStack(spacing: 12) {
                    Text(isWaitingForGeneratedImage ? "GENERATING ARCHETYPE" : "YOUR ARCHETYPE REVEALED")
                        .style(.headline)
                        .foregroundColor(.theme.gold)
                        .opacity(isWaitingForGeneratedImage ? 1 : textOpacity)

                    Text(isWaitingForGeneratedImage ? "Rendering your visual overlay..." : "Psychological Profile Visualization")
                        .style(.caption)
                        .foregroundColor(.theme.ash)
                        .opacity(isWaitingForGeneratedImage ? 1 : textOpacity)
                }

                previewCard

                VStack(spacing: 8) {
                    if isWaitingForGeneratedImage {
                        HStack(spacing: 10) {
                            ProgressView()
                                .tint(.theme.gold)
                            Text("Hold on while the OpenRouter render completes.")
                                .style(.caption)
                        }
                        .foregroundColor(.theme.bone)
                    } else {
                        Text("Your psychological traits have been mapped")
                            .style(.body)
                            .foregroundColor(.theme.bone)
                            .multilineTextAlignment(.center)
                            .opacity(textOpacity)

                        HStack(spacing: 4) {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                            Text("Full analysis locked")
                                .style(.caption)
                        }
                        .foregroundColor(.theme.ash)
                        .opacity(textOpacity)
                    }
                }
                .padding(.horizontal, 40)

                Spacer()

                if !isWaitingForGeneratedImage {
                    Button(action: {
                        Haptics.shared.play(.medium)
                        appState.completeImageReveal()
                    }) {
                        Text("Unlock Full Dossier")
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
                    .padding(.horizontal, 40)
                    .opacity(buttonOpacity)
                    .padding(.bottom, 40)
                } else {
                    Color.clear
                        .frame(height: 56)
                        .padding(.horizontal, 40)
                        .padding(.bottom, 40)
                }
            }
        }
        .onAppear {
            startRevealSequenceIfReady()
        }
        .onChange(of: isWaitingForGeneratedImage) { _, waiting in
            if waiting {
                resetRevealSequence()
            } else {
                startRevealSequenceIfReady()
            }
        }
    }

    @ViewBuilder
    private var previewCard: some View {
        if isWaitingForGeneratedImage {
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.theme.graphite)
                    .shadow(color: .theme.gold.opacity(0.18), radius: 18)

                VStack(spacing: 16) {
                    ProgressView()
                        .scaleEffect(1.15)
                        .tint(.theme.gold)

                    Text("Rendering dossier image")
                        .style(.bodyEmphasis)
                        .foregroundColor(.theme.bone)

                    Text("The generated overlay will appear here as soon as it returns.")
                        .style(.caption)
                        .foregroundColor(.theme.smoke)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
            }
            .frame(maxWidth: 350, maxHeight: 500)
        } else if let generatedImage = appState.generatedArchetypeImage {
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.theme.graphite)
                    .shadow(color: .theme.gold.opacity(0.3), radius: 20)

                Image(uiImage: generatedImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .padding(8)
            }
            .frame(maxWidth: 350, maxHeight: 500)
            .opacity(imageOpacity)
            .scaleEffect(imageOpacity)
        } else if let selfie = appState.userSelfie {
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.theme.graphite)

                Image(uiImage: selfie)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .saturation(0)
                    .contrast(1.3)
                    .padding(8)
            }
            .frame(maxWidth: 350, maxHeight: 500)
            .opacity(imageOpacity)
            .scaleEffect(imageOpacity)
        }
    }

    private func startRevealSequenceIfReady() {
        guard !isWaitingForGeneratedImage, !didStartReveal else { return }
        didStartReveal = true
        startRevealSequence()
    }

    private func resetRevealSequence() {
        didStartReveal = false
        imageOpacity = 0
        textOpacity = 0
        buttonOpacity = 0
    }

    private func startRevealSequence() {
        Haptics.shared.play(.heavy)

        withAnimation(.easeOut(duration: 0.55)) {
            imageOpacity = 1
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.easeOut(duration: 0.35)) {
                textOpacity = 1
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.58) {
            withAnimation(.easeOut(duration: 0.28)) {
                buttonOpacity = 1
            }
        }
    }
}
