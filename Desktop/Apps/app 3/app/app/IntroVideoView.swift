import SwiftUI
import AVKit
import UIKit
import Combine

/// Full-screen intro video displayed on first launch only.
struct IntroVideoView: View {
    /// Binding used by the presenting view to dismiss the full-screen cover.
    @Binding var isPresented: Bool
    @StateObject private var subManager = SubscriptionManager.shared
    @EnvironmentObject private var viewModel: ChatViewModel
    @StateObject private var introService = IntroContentService.shared
    
    @State private var player: AVPlayer? = nil
    @State private var showOverlay: Bool = false
    @State private var userName: String = ""
    @State private var showCaption: Bool = false
    @State private var captionText: String = ""
    
    @State private var player2: AVPlayer? = nil // Player for the second video
    @State private var showSecondVideo: Bool = false // Controls visibility of the second video
    // Combine cancellables for observers (auto-cleaned when set to nil)
    @State private var ttsCancellable: AnyCancellable? = nil
    @State private var endCancellable1: AnyCancellable? = nil
    @State private var endCancellable2: AnyCancellable? = nil
    @State private var endCancellable3: AnyCancellable? = nil
    @State private var fanLocation: String = ""            // Holds the typed location
    @State private var showSecondCaption: Bool = false     // To show the caption on the second video
    @State private var secondCaptionText: String = ""      // Text for the second video's caption
    @State private var player3: AVPlayer? = nil // Player for the third video
    @State private var showThirdVideo: Bool = false // Controls visibility of the third video
    @State private var hasStartedSecondVideo = false
    @State private var ttsTimeoutTask: DispatchWorkItem? = nil
    
    // Remote URLs if present (fetched from Supabase)
    @State private var remoteURL1: URL? = nil
    @State private var remoteURL2: URL? = nil
    @State private var remoteURL3: URL? = nil
    
    private let videoFileName = "Work (4)"  // name of the file without extension (adjust if renamed)
    private let videoFileExtension = "mp4"
    private let secondVideoFileName = "video2" // Name of the second video file
    private let secondVideoDataSetName = "Videos2" // Name of the data asset for the second video
    private let thirdVideoFileName = "video3" // Name of the third video file
    private let thirdVideoDataSetName = "Video3" // Name of the data asset for the third video
    
    var body: some View {
        ZStack {
            if showThirdVideo {
                ZStack {
                    if let player3 {
                        VideoPlayer(player: player3)
                            .ignoresSafeArea()
                            .onAppear {
                                // Observe end once, then advance
                                endCancellable3 = NotificationCenter.default
                                    .publisher(for: .AVPlayerItemDidPlayToEndTime, object: player3.currentItem)
                                    .first()
                                    .sink { _ in
                                        player3.pause()
                                        // Mark intro as seen
                                        UserDefaults.standard.set(true, forKey: "hasSeenIntroVideo")
                                        // SwiftUI-native paywall presentation
                                        if !ConfigurationService.shared.isMessagePaywallEnabled() {
                                            viewModel.isPaywallDismissible = false
                                            viewModel.showPaywall = true
                                        }
                                        dismiss()
                                    }
                            }
                    } else {
                        Color.black.ignoresSafeArea()
                    }
                }
            } else if showSecondVideo {
                ZStack {
                    // Second video player
                    if let player2 {
                        VideoPlayer(player: player2)
                            .ignoresSafeArea()
                            .onAppear {
                                // Pause on end but DO NOT dismiss automatically
                                if endCancellable2 == nil {
                                    endCancellable2 = NotificationCenter.default
                                        .publisher(for: .AVPlayerItemDidPlayToEndTime, object: player2.currentItem)
                                        .first()
                                        .sink { _ in player2.pause() }
                                }
                            }
                    } else {
                        Color.black.ignoresSafeArea()
                    }

                    // Overlay for location input
                    VStack(spacing: 20) {
                        TextField("Enter your location", text: $fanLocation)
                            .textFieldStyle(.roundedBorder)
                            .padding(.horizontal, 32)
                            .submitLabel(.done)

                        Button {
                            continueWithLocation()
                        } label: {
                            Text("Continue")
                                .font(.headline)
                                .foregroundColor(Color.black.opacity(0.8))
                                .padding(.horizontal, 32)
                                .padding(.vertical, 12)
                                .background(Color.white)
                                .cornerRadius(12)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .offset(y: UIScreen.main.bounds.height * 0.20)

                    // Caption for the second video
                    if showSecondCaption {
                        Text(secondCaptionText)
                            .font(.title2.weight(.semibold))
                            .foregroundColor(.white)
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(Color.black.opacity(0.7))
                            )
                            .padding(.horizontal)
                            .offset(y: UIScreen.main.bounds.height * 0.20 - 100)
                    }
                }
            } else {
                // Existing UI for the first video and inputs
                ZStack {
                    if let player {
                        VideoPlayer(player: player)
                            .ignoresSafeArea()
                            .onAppear {
                                guard !subManager.isSubscriber else {
                                    player.pause()
                                    print("IntroVideoView.VideoPlayer.onAppear: User is subscribed, preventing play and pausing.")
                                    return
                                }
                                player.play()
                                // Caption will be shown in full when playback ends; no animation needed here
                                // Observe for end of playback to trigger overlay
                                if endCancellable1 == nil {
                                    endCancellable1 = NotificationCenter.default
                                        .publisher(for: .AVPlayerItemDidPlayToEndTime, object: player.currentItem)
                                        .first()
                                        .sink { _ in
                                            player.pause() // freeze on last frame
                                            withAnimation(.easeInOut) {
                                                // Prefer remote caption for step 1 if provided
                                                captionText = introService.captionForStep(1)
                                                    ?? "Hey baby, I am so glad you are here. What's your name?"
                                                showCaption = true
                                                showOverlay = true
                                            }
                                        }
                                }
                            }
                    } else {
                        Color.black.ignoresSafeArea() // Fallback background
                    }


                    // Centered caption that types out and persists, with inputs appearing below later.
                    if showCaption {
                        VStack(spacing: 20) {
                            Text(captionText)
                                .font(.title2.weight(.semibold)) // More prominent for main prompt
                                .foregroundColor(.white)
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(Color.black.opacity(0.7))
                                )
                                .padding(.horizontal)

                            // Input fields appear here after video ends
                            if showOverlay {
                                TextField("Enter your name", text: $userName)
                                    .textFieldStyle(DS2TextFieldStyle())
                                    .padding(.horizontal, 32)
                                    .autocapitalization(.words)
                                    .disableAutocorrection(true)
                                    .submitLabel(.done)

                                Button {
                                    continueWithName()
                                } label: {
                                    Text("Continue")
                                        .font(.headline)
                                        .foregroundColor(Color.white)
                                        .padding(.horizontal, 32)
                                        .padding(.vertical, 12)
                                        .background(DesignSystemV2.Colors.gradient(.primary))
                                        .cornerRadius(12)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .transition(.opacity.animation(.easeInOut(duration: 0.5))) // Smooth fade-in for inputs
                    }



                    if showOverlay {
                        // Speech-bubble style overlay
                        // This block is now effectively merged with the `if showCaption` block above.
                        // The content (TextField and Button) is conditionally shown there.
                        // The background, frame, and transition are handled by the new combined block.
                        EmptyView() // Placeholder as the structure requires some content if `showOverlay` is true here.
                    }
                }
            }
        }
        .onAppear {
            Task { @MainActor in
                // Try to load remote config (safe no-op if it fails) then start first video
                await introService.fetchRemote()
                remoteURL1 = introService.urlForStep(1)
                remoteURL2 = introService.urlForStep(2)
                remoteURL3 = introService.urlForStep(3)
                preloadIntroMedia()
                loadVideo()
            }
        }
        .onReceive(subManager.$isSubscriber) { paid in
            if paid {
                print("IntroVideoView.onReceive: User is now subscribed. Pausing players and dismissing.")
                player?.pause()
                player2?.pause()
                player3?.pause()
                isPresented = false
            }
        }
        .onDisappear {
            print("IntroVideoView.onDisappear: Pausing all players.")
            player?.pause()
            player2?.pause()
            player3?.pause()
            // Release observers
            endCancellable1 = nil
            endCancellable2 = nil
            endCancellable3 = nil
            ttsCancellable?.cancel()
            ttsCancellable = nil
            ttsTimeoutTask?.cancel()
            ttsTimeoutTask = nil
        }
    }
    
    private func loadVideo() {
        guard !subManager.isSubscriber else {
            print("IntroVideoView.loadVideo: User is subscribed, skipping video load.")
            return
        }

        // Prefer remote URL if available; fall back to bundled asset(s)
        if let remote = remoteURL1 {
            print("IntroVideoView.loadVideo: Using remote step 1 video: \(remote)")
            player = AVPlayer(url: remote)
        } else if let url = Bundle.main.url(forResource: videoFileName, withExtension: videoFileExtension) {
            player = AVPlayer(url: url)
        } else if let dataAsset = NSDataAsset(name: "Videos"),
                  let tmpURL = writeDataToTemporaryFile(dataAsset.data, fileName: videoFileName) {
            player = AVPlayer(url: tmpURL)
        } else {
            print("⚠️ IntroVideoView: Failed to locate intro video asset (step 1)")
        }
    }

    private func preloadIntroMedia() {
        let urls = [remoteURL1, remoteURL2, remoteURL3].compactMap { $0 }
        for url in urls {
            var request = URLRequest(url: url)
            request.cachePolicy = .returnCacheDataElseLoad
            URLSession.shared.dataTask(with: request) { _, _, _ in }.resume()
        }

        if let dataAsset = NSDataAsset(name: secondVideoDataSetName) {
            _ = writeDataToTemporaryFile(dataAsset.data, fileName: secondVideoFileName)
        }
        if let dataAsset = NSDataAsset(name: thirdVideoDataSetName) {
            _ = writeDataToTemporaryFile(dataAsset.data, fileName: thirdVideoFileName)
        }
    }
    
    private func loadAndPlaySecondVideo() {
        var videoUrl: URL?

        if let remote = remoteURL2 {
            print("IntroVideoView.loadAndPlaySecondVideo: Using remote step 2 video: \(remote)")
            videoUrl = remote
        } else if let url = Bundle.main.url(forResource: secondVideoFileName, withExtension: videoFileExtension) {
            videoUrl = url
        } else if let dataAsset = NSDataAsset(name: secondVideoDataSetName), // fallback to Data asset for second video
                  let tmpURL = writeDataToTemporaryFile(dataAsset.data, fileName: secondVideoFileName) {
            videoUrl = tmpURL
        }

        if let finalURL = videoUrl {
            player2 = AVPlayer(url: finalURL)
            player2?.play()
        } else {
            print("⚠️ IntroVideoView: Failed to locate second intro video asset (remote or local)")
            // If the second video fails to load, dismiss immediately to not get stuck
            dismiss()
        }
    }
    
    private func writeDataToTemporaryFile(_ data: Data, fileName: String) -> URL? {
        let tmpURL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(fileName) // Use provided filename
            .appendingPathExtension(videoFileExtension)
        // If it already exists, reuse it to avoid extra I/O
        if FileManager.default.fileExists(atPath: tmpURL.path) {
            return tmpURL
        }
        do {
            try data.write(to: tmpURL, options: .atomic)
            return tmpURL
        } catch {
            print("⚠️ IntroVideoView: Error writing tmp video: \(error.localizedDescription)")
            return nil
        }
    }
    
    private func dismiss() {
        player?.pause(); player2?.pause(); player3?.pause()
        isPresented = false          // This hides the Intro & reveals ContentView
    }

    private func continueWithName() {
        // Persist the provided name into the fan profile so it pre-populates later.
        var profile = PreferenceStore.shared.loadFanProfile() ?? FanProfile.empty
        profile.name = userName.trimmingCharacters(in: .whitespacesAndNewlines)
        PreferenceStore.shared.saveFanProfile(profile)
        
        // 1. Construct text for TTS using the actual fan name we just saved (prefer remote template)
        let fanName = profile.name
        let ttsText = introService.ttsTextForStep(2, name: fanName)
            ?? "I really like this name.. where are you from \(fanName)?"
        self.secondCaptionText = ttsText // Prepare the caption for the second video
        
        // 2. Reset any prior observers or timers before issuing a new TTS request
        ttsCancellable?.cancel()
        ttsCancellable = nil
        ttsTimeoutTask?.cancel()
        ttsTimeoutTask = nil
        hasStartedSecondVideo = false

        // 3. Never block intro progression on TTS availability/credits.
        // Advance immediately and let TTS play opportunistically in the background.
        startSecondVideo()

        // 4. Do not call remote TTS in intro.
        // Intro must progress even when ElevenLabs credits are depleted.
    }

    private func startSecondVideo() {
        guard !hasStartedSecondVideo else { return }
        hasStartedSecondVideo = true

        // Remove observer and timeout to avoid duplicate triggers
        ttsCancellable?.cancel()
        ttsCancellable = nil
        ttsTimeoutTask?.cancel()
        ttsTimeoutTask = nil

        // Show and play second video
        withAnimation(.easeInOut) {
            showSecondVideo = true
            showSecondCaption = true // Show the caption along with the second video
            showThirdVideo = false
            showOverlay = false
        }
        loadAndPlaySecondVideo()
    }

    private func continueWithLocation() {
        // Persist the provided location into the fan profile
        var profile = PreferenceStore.shared.loadFanProfile() ?? FanProfile.empty
        profile.location = fanLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        PreferenceStore.shared.saveFanProfile(profile)

        // Play the third video instead of dismissing immediately
        startThirdVideo()
    }

    private func loadAndPlayThirdVideo() {
        var videoUrl: URL?

        if let remote = remoteURL3 {
            print("IntroVideoView.loadAndPlayThirdVideo: Using remote step 3 video: \(remote)")
            videoUrl = remote
        } else if let url = Bundle.main.url(forResource: thirdVideoFileName, withExtension: videoFileExtension) {
            videoUrl = url
        } else if let dataAsset = NSDataAsset(name: thirdVideoDataSetName),
                  let tmpURL = writeDataToTemporaryFile(dataAsset.data, fileName: thirdVideoFileName) {
            videoUrl = tmpURL
        }

        if let finalURL = videoUrl {
            player3 = AVPlayer(url: finalURL)
            player3?.play()
        } else {
            print("⚠️ IntroVideoView: Failed to locate third intro video asset ('\\(thirdVideoFileName).mp4' or Data Asset '\\(thirdVideoDataSetName)')")
            dismiss()
        }
    }

    private func startThirdVideo() {
        // Pause second video if still playing
        player2?.pause()

        withAnimation(.easeInOut) {
            showSecondVideo = false
            showSecondCaption = false
            showThirdVideo = true
        }

        loadAndPlayThirdVideo()
    }
}

#Preview {
    IntroVideoView(isPresented: .constant(true))
}

// MARK: - Local DS2 TextField Style (polish onboarding inputs)
private struct DS2TextFieldStyle: TextFieldStyle {
    @Environment(\.colorScheme) var scheme
    func _body(configuration: TextField<_Label>) -> some View {
        configuration
            .font(DesignSystemV2.Typography.font(.body, design: .rounded))
            .padding(.horizontal, DesignSystemV2.Spacing.md)
            .padding(.vertical, DesignSystemV2.Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: DesignSystemV2.Dimensions.CornerRadius.lg)
                    .fill(DesignSystemV2.Colors.surface(scheme: scheme).opacity(0.9))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DesignSystemV2.Dimensions.CornerRadius.lg)
                    .stroke(DesignSystemV2.Colors.primary(scheme: scheme).opacity(0.2), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
    }
} 
