import SwiftUI
import Combine

/// Sleek, minimal input area with semi-transparent design
struct ModernInputArea: View {
    @Binding var text: String
    @Binding var isEditing: Bool
    let onSend: () -> Void
    var onPhoneTap: (() -> Void)? = nil
    
    @FocusState private var isFocused: Bool
    @State private var sendButtonScale: CGFloat = 1.0
    @State private var phoneButtonScale: CGFloat = 1.0
    @Environment(\.colorScheme) var colorScheme

    private var composerBackground: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [
                Color.white.opacity(0.88),
                Color(hex: "F2F4F9").opacity(0.82)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // Phone button on the left
            phoneButton
            
            // Text input field with transparent background
            HStack(spacing: 8) {
                TextField("Talk to me", text: $text)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(Color(hex: "31405F"))
                    .accentColor(Color(hex: "6D82BA"))
                    .focused($isFocused)
                    .accessibilityIdentifier("chat.input")
                    .submitLabel(.send)
                    .onSubmit {
                        if !text.isEmpty {
                            handleSend()
                        }
                    }
                
                // Send button
                sendButton
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(composerBackground)
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.6), lineWidth: 0.8)
                    )
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.clear)
    }
    
    // MARK: - Phone Button
    
    private var phoneButton: some View {
        Button(action: {
            Haptics.impact(.light)
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                phoneButtonScale = 0.9
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    phoneButtonScale = 1.0
                }
            }
            onPhoneTap?()
        }) {
            Image(systemName: "phone.fill")
                .font(.system(size: 18, weight: .medium))
                .foregroundColor(Color(hex: "7388BE"))
                .frame(width: 40, height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(composerBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.55), lineWidth: 0.8)
                        )
                )
                .scaleEffect(phoneButtonScale)
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityIdentifier("chat.call")
    }
    
    // MARK: - Send Button
    
    private var sendButton: some View {
        Button(action: handleSend) {
            Image(systemName: "paperplane.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(text.isEmpty ? Color(hex: "A8B2C8") : Color.white)
                .frame(width: 32, height: 32)
                .background(
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? [
                                    Color(hex: "D9DFEB"),
                                    Color(hex: "E8EDF6")
                                ] : [
                                    Color(hex: "6F88BD"),
                                    Color(hex: "8FA5D6")
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .scaleEffect(sendButtonScale)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: sendButtonScale)
        .accessibilityIdentifier("chat.send")
    }
    
    // MARK: - Backgrounds and Styling (Simplified - now inline)
    
    // MARK: - Actions
    
    private func handleSend() {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        // Haptic feedback
        Haptics.messageSent()
        
        // Animate button
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            sendButtonScale = 0.85
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                sendButtonScale = 1.0
            }
        }
        
        // Call send action
        onSend()
    }
}

// Custom TextView removed - using simple TextField for cleaner, single-line input

// Compact input area removed - ModernInputArea is now sleek and compact by default

// MARK: - Preview

struct ModernInputAreaPreviews: PreviewProvider {
    static var previews: some View {
        VStack {
            Spacer()
            ModernInputArea(
                text: .constant(""),
                isEditing: .constant(false),
                onSend: {},
                onPhoneTap: {}
            )
        }
        .background(Color.gray.opacity(0.3))
        .previewLayout(.sizeThatFits)
    }
}
