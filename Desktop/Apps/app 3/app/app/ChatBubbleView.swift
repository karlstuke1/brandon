import SwiftUI

struct ChatBubbleView: View {
    let message: ChatMessage
    let isVoiceOnly: Bool  // Kept for compatibility but always false now
    @State private var isAnimating = false
    @State private var isPressed = false
    @State private var showReactionMenu = false
    @EnvironmentObject var viewModel: ChatViewModel

    var isUser: Bool {
        message.role == .user
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if isUser {
                Spacer(minLength: 60)
            } else {
                // For assistant messages, show the avatar image with animation
                Avatar(isAnimating: isAnimating)
                    .frame(width: DesignSystem.Dimensions.avatarSmall,
                           height: DesignSystem.Dimensions.avatarSmall)
                    .animation(DesignSystem.Animations.springBouncy, value: isAnimating)
            }
            
            VStack(alignment: isUser ? .trailing : .leading, spacing: 2) {
                ZStack(alignment: isUser ? .trailing : .leading) {
                    // Enhanced bubble shape with gradient background
                    if isUser {
                        LegacyBubbleShape(isUser: isUser)
                            .fill(DesignSystem.Colors.userGradient)
                            .overlay(
                                LegacyBubbleShape(isUser: isUser)
                                    .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                            )
                            .standardShadow(radius: isPressed ? 1 : 2)
                            .innerShadow(color: Color.white.opacity(0.4), radius: 4)
                            .scaleEffect(isPressed ? 0.95 : 1.0)
                    } else {
                        LegacyBubbleShape(isUser: isUser)
                            .fill(DesignSystem.Colors.assistantGradient)
                            .overlay(
                                LegacyBubbleShape(isUser: isUser)
                                    .stroke(Color.white.opacity(0.3), lineWidth: 0.5)
                            )
                            .standardShadow(radius: isPressed ? 1 : 2)
                            .innerShadow(color: Color.black.opacity(0.1), radius: 3)
                            .scaleEffect(isPressed ? 0.95 : 1.0)
                    }
                    
                    // Message content
                    VStack(alignment: isUser ? .trailing : .leading, spacing: 6) {
                        // Always show text content (voice mode toggle has been removed)
                        Text(message.content)
                            .font(DesignSystem.Typography.body)
                            .foregroundColor(isUser ? .white : DesignSystem.Colors.textPrimary)
                            .multilineTextAlignment(isUser ? .trailing : .leading)
                            .fixedSize(horizontal: false, vertical: true)
                        
                        // Show media attachment if present
                        if let mediaAttachment = message.mediaAttachment {
                            MediaView(attachment: mediaAttachment)
                                .environmentObject(viewModel)
                                .padding(.top, 4)
                        }
                        
                        // Voice messages are now automatically played for second chunks in split messages
                        // The play button is available in the context menu if needed
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .frame(maxWidth: UIScreen.main.bounds.width * 0.7,
                       alignment: isUser ? .trailing : .leading)
                .contentShape(LegacyBubbleShape(isUser: isUser))
                .onTapGesture(count: 2) {
                    withAnimation(DesignSystem.Animations.springBouncy) {
                        showReactionMenu.toggle()
                    }
                }
                .onLongPressGesture(minimumDuration: 0.2, pressing: { pressing in
                    withAnimation(DesignSystem.Animations.easeOut) {
                        isPressed = pressing
                    }
                }) {
                    // Long press completed
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()
                }
            }
            .scaleEffect(isAnimating ? 1.0 : 0.97)
            .opacity(isAnimating ? 1.0 : 0.0)
            .animation(DesignSystem.Animations.springBouncy, value: isAnimating)
            
            if !isUser {
                Spacer(minLength: 60)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .overlay(
            Group {
                if showReactionMenu {
                    reactionMenu
                        .transition(.scale.combined(with: .opacity))
                }
            }
        )
        .onAppear {
            // Trigger animation when the bubble appears
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isAnimating = true
            }
        }
    }
    
    // Reaction menu that appears on double tap
    private var reactionMenu: some View {
        HStack(spacing: 10) {
            ForEach(["❤️", "👍", "😂", "😮", "🙏"], id: \.self) { emoji in
                Button(action: {
                    // Apply reaction (placeholder for future functionality)
                    withAnimation {
                        showReactionMenu = false
                    }
                    
                    // Haptic feedback
                    let generator = UIImpactFeedbackGenerator(style: .light)
                    generator.impactOccurred()
                }) {
                    Text(emoji)
                        .font(.system(size: 22))
                        .padding(6)
                        .background(
                            Circle()
                                .fill(Color.white)
                                .standardShadow()
                        )
                }
                .buttonStyle(ScaleButtonStyle())
            }
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: DesignSystem.Dimensions.cornerRadiusMedium)
                .fill(Color.white.opacity(0.95))
                .standardShadow()
        )
        .position(x: isUser ? UIScreen.main.bounds.width * 0.7 : UIScreen.main.bounds.width * 0.3,
                  y: 0)
    }
    
    // formattedTime removed as timestamps no longer displayed
}

// Enhanced Avatar view
struct Avatar: View {
    var isAnimating: Bool

    var body: some View {
        // Avatar image
        Image("Screenshot 2025-02-09 at 16.16.49") // This must match the asset name you set
            .resizable()
            .scaledToFill()
            .scaleEffect(isAnimating ? 1.0 : 0.8)
            .opacity(isAnimating ? 1.0 : 0.0)
            .clipShape(Circle())
    }
}

// Enhanced bubble shape with industry-standard corners
struct LegacyBubbleShape: Shape {
    let isUser: Bool
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        // Use consistent corner radius for modern look
        let cornerRadius: CGFloat = 18
        let bubbleRect = rect
        
        // For user messages (right), use smaller radius on top-right
        // For assistant messages (left), use smaller radius on top-left
        let topLeadingRadius = isUser ? cornerRadius : cornerRadius * 0.5
        let topTrailingRadius = isUser ? cornerRadius * 0.5 : cornerRadius
        let bottomLeadingRadius = cornerRadius
        let bottomTrailingRadius = cornerRadius
        
        // Top leading corner
        path.move(to: CGPoint(x: bubbleRect.minX, y: bubbleRect.minY + topLeadingRadius))
        path.addArc(
            center: CGPoint(x: bubbleRect.minX + topLeadingRadius, y: bubbleRect.minY + topLeadingRadius),
            radius: topLeadingRadius,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        
        // Top edge
        path.addLine(to: CGPoint(x: bubbleRect.maxX - topTrailingRadius, y: bubbleRect.minY))
        
        // Top trailing corner
        path.addArc(
            center: CGPoint(x: bubbleRect.maxX - topTrailingRadius, y: bubbleRect.minY + topTrailingRadius),
            radius: topTrailingRadius,
            startAngle: .degrees(270),
            endAngle: .degrees(0),
            clockwise: false
        )
        
        // Right edge
        path.addLine(to: CGPoint(x: bubbleRect.maxX, y: bubbleRect.maxY - bottomTrailingRadius))
        
        // Bottom trailing corner
        path.addArc(
            center: CGPoint(x: bubbleRect.maxX - bottomTrailingRadius, y: bubbleRect.maxY - bottomTrailingRadius),
            radius: bottomTrailingRadius,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        
        // Bottom edge
        path.addLine(to: CGPoint(x: bubbleRect.minX + bottomLeadingRadius, y: bubbleRect.maxY))
        
        // Bottom leading corner
        path.addArc(
            center: CGPoint(x: bubbleRect.minX + bottomLeadingRadius, y: bubbleRect.maxY - bottomLeadingRadius),
            radius: bottomLeadingRadius,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        
        // Left edge
        path.addLine(to: CGPoint(x: bubbleRect.minX, y: bubbleRect.minY + topLeadingRadius))
        
        return path
    }
}

// Custom button style with scale animation
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? MicroInteractions.buttonPressScale : 1.0)
            .animation(DesignSystemV2.Animation.springSnappy, value: configuration.isPressed)
    }
}
