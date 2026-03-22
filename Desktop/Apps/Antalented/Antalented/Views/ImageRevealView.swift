import SwiftUI

struct ImageRevealView: View {
    @EnvironmentObject var appState: AppState
    @State private var imageOpacity: Double = 0.0
    @State private var textOpacity: Double = 0.0
    @State private var buttonOpacity: Double = 0.0
    
    var body: some View {
        ZStack {
            // Background
            Color.theme.void.ignoresSafeArea()
            
            VStack(spacing: 32) {
                Spacer()
                
                // Title
                VStack(spacing: 12) {
                    Text("YOUR ARCHETYPE REVEALED")
                        .style(.headline)
                        .foregroundColor(.theme.gold)
                        .opacity(textOpacity)
                    
                    Text("Psychological Profile Visualization")
                        .style(.caption)
                        .foregroundColor(.theme.ash)
                        .opacity(textOpacity)
                }
                
                // Generated Image Card
                if let generatedImage = appState.generatedArchetypeImage {
                    ZStack {
                        // Card Background
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.theme.graphite)
                            .shadow(color: .theme.gold.opacity(0.3), radius: 20)
                        
                        // Image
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
                    // Fallback to original selfie if generation failed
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
                
                // Description
                VStack(spacing: 8) {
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
                .padding(.horizontal, 40)
                
                Spacer()
                
                // Continue Button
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
            }
        }
        .onAppear {
            startRevealSequence()
        }
    }
    
    private func startRevealSequence() {
        // Haptic on appear
        Haptics.shared.play(.heavy)
        
        // Image fades in with scale
        withAnimation(.easeOut(duration: 1.0)) {
            imageOpacity = 1.0
        }
        
        // Text appears after image
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            withAnimation(.easeOut(duration: 0.6)) {
                textOpacity = 1.0
            }
        }
        
        // Button appears last
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.easeOut(duration: 0.5)) {
                buttonOpacity = 1.0
            }
        }
    }
}

