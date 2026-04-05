import SwiftUI
import AVKit

struct MediaView: View {
    let attachment: ChatMessage.MediaAttachment
    @State private var isLoading = true
    @EnvironmentObject var viewModel: ChatViewModel
    @StateObject private var subscriptionManager = SubscriptionManager.shared
    
    var body: some View {
        Group {
            if attachment.type == .image { imageView }
            else if attachment.type == .video { videoView }
        }
    }
    
    private var imageView: some View {
        ZStack {
            CachedAsyncImage(url: URL(string: attachment.url)) {
                ProgressView()
                    .frame(width: 200, height: 200)
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(12)
            }
            .aspectRatio(contentMode: .fill)
            .frame(maxWidth: 250, maxHeight: 250)
            .clipped()
            .cornerRadius(12)
            .onAppear { isLoading = false }
            
            // Accessible lock overlay
            if !subscriptionManager.isSubscriber {
                Button {
                    viewModel.isPaywallDismissible = true
                    viewModel.paywallPresentationCount += 1
                    viewModel.showPaywall = true
                } label: {
                    blurOverlay
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Locked premium image")
                .accessibilityHint("Double tap to unlock with subscription.")
            }
        }
    }
    
    private var videoView: some View {
        ZStack {
            if let thumbnailUrl = attachment.thumbnailUrl {
                CachedAsyncImage(url: URL(string: thumbnailUrl)) {
                    videoPlaceholder
                }
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: 250, maxHeight: 250)
                .clipped()
                .cornerRadius(12)
            } else {
                videoPlaceholder
            }
            
            // Play button
            Circle()
                .fill(Color.black.opacity(0.6))
                .frame(width: 60, height: 60)
                .overlay(
                    Image(systemName: "play.fill")
                        .font(.system(size: 25))
                        .foregroundColor(.white)
                )
                .accessibilityHidden(true)
            
            // Lock overlay for non-subscribers
            if !subscriptionManager.isSubscriber {
                Button {
                    viewModel.isPaywallDismissible = true
                    viewModel.paywallPresentationCount += 1
                    viewModel.showPaywall = true
                } label: { blurOverlay }
                .buttonStyle(.plain)
                .accessibilityLabel("Locked premium video")
                .accessibilityHint("Double tap to unlock with subscription.")
            } else {
                // Tappable area for subscribers to play
                Button {
                    if let url = URL(string: attachment.url) { playVideo(url: url) }
                } label: {
                    Color.clear
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Play video")
            }
        }
    }
    
    private var videoPlaceholder: some View {
        ZStack {
            Rectangle()
                .fill(Color.black)
                .frame(width: 250, height: 140)
                .cornerRadius(12)
            
            Image(systemName: "video.fill")
                .font(.system(size: 40))
                .foregroundColor(.white.opacity(0.7))
        }
    }
    
    private var blurOverlay: some View {
        ZStack {
            // More subtle blur that shows content hints
            Color.clear
                .background(.ultraThinMaterial)
                .blur(radius: 8)
                .cornerRadius(12)
            
            // Subtle dark overlay to ensure text is readable
            Color.black.opacity(0.2)
                .cornerRadius(12)
            
            // Lock icon and text with softer background
            VStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 24))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                
                Text("Tap to unlock")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.black.opacity(0.3))
                    .background(.ultraThinMaterial)
                    .cornerRadius(16)
            )
        }
    }
    
    private func playVideo(url: URL) {
        let player = AVPlayer(url: url)
        let controller = AVPlayerViewController()
        controller.player = player
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
            rootViewController.present(controller, animated: true) {
                player.play()
            }
        }
    }
}

// Extension to make MediaView easier to use in ChatBubbleView
extension ChatMessage.MediaAttachment {
    var isImage: Bool { type == .image }
    var isVideo: Bool { type == .video }
}