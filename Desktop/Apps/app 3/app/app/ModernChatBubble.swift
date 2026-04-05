import SwiftUI

/// Modern chat bubble with improved visual hierarchy and spacing
struct ModernChatBubble: View {
    let message: ChatMessage
    let presentation: ChatRowPresentation
    @EnvironmentObject var viewModel: ChatViewModel
    @Environment(\.colorScheme) var colorScheme
    @StateObject private var featureFlags = FeatureFlags.shared
    
    // Animation states
    @State private var isAnimating = false
    @State private var isPressed = false
    @State private var showReactions = false
    
    private var isUser: Bool {
        message.role == .user
    }
    
    var body: some View {
        HStack(alignment: .bottom, spacing: DesignSystemV2.Spacing.sm) {
            if isUser {
                Spacer(minLength: ResponsiveDesign.value(compact: 20, regular: 48, large: 80))
            } else {
                avatarView
            }
            
            VStack(alignment: isUser ? .trailing : .leading, spacing: DesignSystemV2.Spacing.xxs) {
                // Message content
                messageBubble
                
                // Timestamp (shown for last message in group)
                if presentation.showsTimestamp {
                    timestamp
                }
            }
            .scaleEffect(isAnimating ? 1.0 : 0.95)
            .opacity(isAnimating ? 1.0 : 0)
            
            if !isUser {
                Spacer(minLength: ResponsiveDesign.value(compact: 20, regular: 48, large: 80))
            }
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
        .padding(.horizontal, DesignSystemV2.Spacing.md)
        .padding(.vertical, DesignSystemV2.Spacing.xxs)
        .onAppear {
            guard presentation.shouldAnimateInsertion else {
                isAnimating = true
                return
            }
            withAnimation(
                Animation.spring(response: 0.45, dampingFraction: 0.8)
                    .delay(0.02)
            ) {
                isAnimating = true
            }
        }
    }
    
    // MARK: - Avatar View
    
    private var avatarView: some View {
        Image("Screenshot 2025-02-09 at 16.16.49")
            .resizable()
            .scaledToFill()
            .frame(width: 36, height: 36)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.white.opacity(0.92),
                                Color(hex: "D8E2F6").opacity(0.75)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color(hex: "90A3D4").opacity(avatarShadowOpacity), radius: avatarShadowRadius, y: avatarShadowRadius / 2)
            .opacity(isAnimating ? 1.0 : 0)
            .animation(DesignSystemV2.Animation.springGentle.delay(0.1), value: isAnimating)
    }
    
    // MARK: - Message Bubble
    
    private var messageBubble: some View {
        VStack(alignment: .leading, spacing: DesignSystemV2.Spacing.xs) {
            if let reply = message.replyTo {
                replyPreview(reply)
            }
            // Text content
            Text(message.content)
                .font(DesignSystemV2.Typography.font(.body))
                .dynamicTypeSize(...DynamicTypeSize.accessibility5)
                .foregroundColor(textColor)
                .lineSpacing(DesignSystemV2.Typography.TextStyle.body.lineSpacing)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            
            // Media attachment if present
            if let media = message.mediaAttachment {
                MediaView(attachment: media)
                    .environmentObject(viewModel)
                    .padding(.top, DesignSystemV2.Spacing.xxs)
            }
        }
        .padding(.horizontal, DesignSystemV2.Spacing.md)
        .padding(.vertical, DesignSystemV2.Spacing.sm)
        .background(bubbleBackground)
        .clipShape(BubbleShape(isUser: isUser))
        .modernShadow(bubbleShadowStyle)
        .scaleEffect(isPressed ? 0.97 : 1.0)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isUser ? "You said" : "Liora said")
        .onLongPressGesture(minimumDuration: 0.2, pressing: { pressing in
            withAnimation(DesignSystemV2.Animation.springSnappy) {
                isPressed = pressing
            }
            if pressing {
                Haptics.impact(.light)
            }
        }) {
            showReactions = true
            Haptics.selection()
        }
        .contextMenu {
            contextMenuItems
        }
    }

    // MARK: - Styling Properties

    private var textColor: Color {
        if isUser {
            return .white
        } else {
            return DesignSystemV2.Colors.text(scheme: colorScheme)
        }
    }

    private var bubbleShadowStyle: DesignSystemV2.Dimensions.ShadowStyle {
        switch featureFlags.visualEffectLevel {
        case .full:
            return isUser ? DesignSystemV2.Dimensions.Shadow.md : DesignSystemV2.Dimensions.Shadow.sm
        case .balanced:
            return DesignSystemV2.Dimensions.Shadow.sm
        case .minimal:
            return DesignSystemV2.Dimensions.Shadow.none
        }
    }

    private var avatarShadowOpacity: Double {
        switch featureFlags.visualEffectLevel {
        case .full: return 0.2
        case .balanced: return 0.12
        case .minimal: return 0.0
        }
    }

    private var avatarShadowRadius: CGFloat {
        switch featureFlags.visualEffectLevel {
        case .full: return 4
        case .balanced: return 2
        case .minimal: return 0
        }
    }

    private func replyPreview(_ reply: ChatMessage.ReplyReference) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(reply.author)
                .font(DesignSystemV2.Typography.font(.caption))
                .fontWeight(.semibold)
                .foregroundColor(replyTitleColor)
                .lineLimit(1)
            Text(reply.excerpt)
                .font(DesignSystemV2.Typography.font(.caption2))
                .foregroundColor(replyBodyColor)
                .lineLimit(2)
        }
        .padding(.horizontal, DesignSystemV2.Spacing.sm)
        .padding(.vertical, DesignSystemV2.Spacing.xs)
        .background(replyBackground)
        .clipShape(RoundedRectangle(cornerRadius: DesignSystemV2.Dimensions.CornerRadius.md))
    }
    
    private var replyBackground: some ShapeStyle {
        if isUser {
            return Color.white.opacity(0.15)
        } else {
            return Color(hex: "F5F0E7").opacity(0.72)
        }
    }
    
    private var replyTitleColor: Color {
        isUser ? .white.opacity(0.9) : Color(hex: "4A4A68")
    }
    
    private var replyBodyColor: Color {
        isUser ? .white.opacity(0.8) : Color(hex: "6C6C86")
    }
    
    @ViewBuilder
    private var bubbleBackground: some View {
        if isUser {
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(hex: "6F88BD").opacity(0.88),
                    Color(hex: "8AA0D0").opacity(0.88)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(hex: "FFFDF9").opacity(0.95),
                    Color(hex: "F6EFE5").opacity(0.94)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
    
    // MARK: - Timestamp
    
    private var timestamp: some View {
        Text(presentation.formattedTimestamp)
            .font(DesignSystemV2.Typography.font(.caption2))
            .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .tertiary))
            .padding(.horizontal, DesignSystemV2.Spacing.xxs)
    }
    
    // MARK: - Context Menu
    
    @ViewBuilder
    private var contextMenuItems: some View {
        Button(action: {
            UIPasteboard.general.string = message.content
            Haptics.impact(.light)
        }) {
            Label("Copy", systemImage: "doc.on.doc")
        }
        
        if message.role == .assistant {
            Button(action: {
                TextToSpeechService.shared.speak(messageId: message.id, text: message.content)
                Haptics.impact(.light)
            }) {
                Label("Play", systemImage: "play.circle")
            }
        }
        
        Button(role: .destructive, action: {
            viewModel.deleteMessage(id: message.id)
            Haptics.impact(.medium)
        }) {
            Label("Delete", systemImage: "trash")
        }
    }
}

// MARK: - Modern Bubble Shape

struct BubbleShape: Shape {
    let isUser: Bool
    
    func path(in rect: CGRect) -> Path {
        let cornerRadius = DesignSystemV2.Dimensions.CornerRadius.lg
        let tailSize: CGFloat = 8
        
        var path = Path()
        
        if isUser {
            // User bubble (right side)
            path.move(to: CGPoint(x: rect.minX + cornerRadius, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - cornerRadius - tailSize, y: rect.minY))
            path.addArc(
                center: CGPoint(x: rect.maxX - cornerRadius - tailSize, y: rect.minY + cornerRadius),
                radius: cornerRadius,
                startAngle: .degrees(-90),
                endAngle: .degrees(0),
                clockwise: false
            )
            
            // Tail
            path.addLine(to: CGPoint(x: rect.maxX - tailSize, y: rect.maxY - cornerRadius))
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX, y: rect.maxY),
                control: CGPoint(x: rect.maxX - tailSize, y: rect.maxY)
            )
            path.addLine(to: CGPoint(x: rect.maxX - tailSize - cornerRadius, y: rect.maxY))
            
            // Rest of bubble
            path.addArc(
                center: CGPoint(x: rect.minX + cornerRadius, y: rect.maxY - cornerRadius),
                radius: cornerRadius,
                startAngle: .degrees(90),
                endAngle: .degrees(180),
                clockwise: false
            )
            path.addArc(
                center: CGPoint(x: rect.minX + cornerRadius, y: rect.minY + cornerRadius),
                radius: cornerRadius,
                startAngle: .degrees(180),
                endAngle: .degrees(270),
                clockwise: false
            )
        } else {
            // Assistant bubble (left side)
            path = RoundedRectangle(cornerRadius: cornerRadius).path(in: rect)
        }
        
        return path
    }
}

// MARK: - Message Group View

struct MessageGroupView: View {
    let messages: [ChatMessage]
    let date: Date
    
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        VStack(spacing: DesignSystemV2.Spacing.xs) {
            // Date header
            dateHeader
            
            // Messages
            ForEach(messages) { message in
                ModernChatBubble(
                    message: message,
                    presentation: ChatRowPresentation(
                        id: message.id,
                        showsTimestamp: true,
                        formattedTimestamp: Date.now.formatted(date: .omitted, time: .shortened),
                        shouldAnimateInsertion: false
                    )
                )
            }
        }
        .padding(.vertical, DesignSystemV2.Spacing.sm)
    }
    
    private var dateHeader: some View {
        Text(formattedDate)
            .font(DesignSystemV2.Typography.font(.caption))
            .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .secondary))
            .padding(.horizontal, DesignSystemV2.Spacing.md)
            .padding(.vertical, DesignSystemV2.Spacing.xs)
            .background(
                Capsule()
                    .fill(DesignSystemV2.Colors.surface(scheme: colorScheme))
                    .modernShadow(DesignSystemV2.Dimensions.Shadow.sm)
            )
            .padding(.vertical, DesignSystemV2.Spacing.sm)
    }
    
    private var formattedDate: String {
        // Format date (simplified)
        "Today"
    }
}

// MARK: - Typing Indicator

struct ModernTypingIndicator: View {
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { timeline in
            let phase = Int(timeline.date.timeIntervalSinceReferenceDate / 0.25) % 3
            HStack(spacing: 6) {
                ForEach(0..<3) { index in
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(hex: "9370DB").opacity(0.65),
                                    Color(hex: "C71585").opacity(0.65)
                                ]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 8, height: 8)
                        .scaleEffect(phase == index ? 1.15 : 0.85)
                        .opacity(phase == index ? 1.0 : 0.55)
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.9))
                .shadow(color: Color(hex: "9370DB").opacity(0.15), radius: 6, y: 3)
        )
    }
}

// MARK: - Preview

struct ModernChatBubblePreviews: PreviewProvider {
    static var previews: some View {
        VStack {
            ModernChatBubble(
                message: ChatMessage(
                    role: .assistant,
                    content: "Hello! How can I help you today?"
                ),
                presentation: ChatRowPresentation(
                    id: UUID(),
                    showsTimestamp: true,
                    formattedTimestamp: "12:00 PM",
                    shouldAnimateInsertion: false
                )
            )
            
            ModernChatBubble(
                message: ChatMessage(
                    role: .user,
                    content: "I'd like to know more about the app features."
                ),
                presentation: ChatRowPresentation(
                    id: UUID(),
                    showsTimestamp: false,
                    formattedTimestamp: "",
                    shouldAnimateInsertion: false
                )
            )
            
            ModernTypingIndicator()
        }
        .padding()
        .background(DesignSystemV2.Colors.background())
        .environmentObject(ChatViewModel())
    }
}
