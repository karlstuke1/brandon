import SwiftUI

/// Migration guide for implementing the new design system
/// This file provides examples of how to update existing views

// MARK: - Updated ContentView Example

struct ModernContentView: View {
    @EnvironmentObject var viewModel: ChatViewModel
    @StateObject private var relationshipManager = RelationshipManager.shared
    @StateObject private var designSystem = DesignSystemV2.shared
    @State private var inputText: String = ""
    @State private var isEditingMessage = false
    @FocusState private var isInputFocused: Bool
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        ZStack {
            // 1. Modern background (choose one style)
            BackgroundStyle.minimal.view
            
            VStack(spacing: 0) {
                // 2. Simplified header with better spacing
                modernHeader
                
                // 3. Chat messages with improved layout
                modernChatView
                
                // 4. Modern input area
                ModernInputArea(
                    text: $inputText,
                    isEditing: $isEditingMessage,
                    onSend: handleSend
                )
            }
        }
        .onAppear {
            // Initialize haptic engine
            Haptics.impact(.light)
        }
    }
    
    // MARK: - Modern Header
    
    private var modernHeader: some View {
        HStack(spacing: DesignSystemV2.Spacing.md) {
            // Relationship progress (now more subtle)
            RelationshipProgressBar(
                currentProgress: $relationshipManager.progressToNextLevel,
                isLevelingUp: $relationshipManager.isLevelingUp,
                currentLevel: relationshipManager.currentLevel.rawValue
            )
            
            Spacer()
            
            // AI status indicator
            aiStatusIndicator
            
            // Single menu button
            menuButton
        }
        .padding(.horizontal, DesignSystemV2.Spacing.md)
        .padding(.vertical, DesignSystemV2.Spacing.sm)
        .background(.ultraThinMaterial)
    }
    
    private var aiStatusIndicator: some View {
        HStack(spacing: DesignSystemV2.Spacing.xs) {
            Circle()
                .fill(Color.green)
                .frame(width: 8, height: 8)
            
            Text("Liora is happy")
                .font(DesignSystemV2.Typography.font(.caption))
                .foregroundColor(DesignSystemV2.Colors.text(scheme: colorScheme, level: .secondary))
        }
        .padding(.horizontal, DesignSystemV2.Spacing.sm)
        .padding(.vertical, DesignSystemV2.Spacing.xs)
        .background(
            Capsule()
                .fill(DesignSystemV2.Colors.surface(scheme: colorScheme))
                .modernShadow(DesignSystemV2.Dimensions.Shadow.sm)
        )
    }
    
    private var menuButton: some View {
        Menu {
            Button(action: { /* Phone call */ }) {
                Label("Call Liora", systemImage: "phone.fill")
            }
            
            Button(action: { /* Edit profile */ }) {
                Label("Edit Profile", systemImage: "person.fill")
            }
            
            Button(action: { /* Settings */ }) {
                Label("Settings", systemImage: "gear")
            }
        } label: {
            Image(systemName: "ellipsis.circle.fill")
                .font(.system(size: DesignSystemV2.Dimensions.Icon.md))
                .foregroundColor(DesignSystemV2.Colors.primary(scheme: colorScheme))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
    }
    
    // MARK: - Modern Chat View
    
    private var modernChatView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: DesignSystemV2.Spacing.xs) {
                    // Group messages by date
                    ForEach(viewModel.messages) { message in
                        ModernChatBubble(
                            message: message,
                            presentation: ChatRowPresentation(
                                id: message.id,
                                showsTimestamp: true,
                                formattedTimestamp: "",
                                shouldAnimateInsertion: false
                            )
                        )
                            .id(message.id)
                    }
                    
                    if viewModel.isLoading {
                        ModernTypingIndicator()
                            .padding(.leading, DesignSystemV2.Spacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, DesignSystemV2.Spacing.md)
            }
            .onChange(of: viewModel.messages.count) { _ in
                withAnimation(DesignSystemV2.Animation.springGentle) {
                    proxy.scrollTo(viewModel.messages.last?.id, anchor: .bottom)
                }
            }
        }
    }
    
    // MARK: - Actions
    
    private func handleSend() {
        let trimmedText = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }
        
        viewModel.sendMessage(trimmedText)
        relationshipManager.addPoints(for: viewModel.currentUserMessageCount)
        
        inputText = ""
        isEditingMessage = false
    }
}

// MARK: - Updated App Entry Point

struct ModernAppEntry: View {
    @StateObject private var designSystem = DesignSystemV2.shared
    
    var body: some View {
        ContentView()
            .environmentObject(designSystem)
            .preferredColorScheme(preferredColorScheme)
    }
    
    private var preferredColorScheme: ColorScheme? {
        switch designSystem.currentTheme {
        case .automatic:
            return nil
        case .light, .sunrise:
            return .light
        case .dark, .sunset:
            return .dark
        }
    }
}

// MARK: - Migration Checklist

/*
 MIGRATION STEPS:
 
 1. Replace DesignSystem with DesignSystemV2:
    - Update all color references
    - Update all font references
    - Update all spacing values
 
 2. Update Background:
    - Replace ChatBackgroundView with BackgroundStyle.minimal.view
    - Remove noise pattern and complex animations
 
 3. Update Spacing:
    - Replace hardcoded padding values with DesignSystemV2.Spacing
    - Use adaptivePadding() extension
 
 4. Update Typography:
    - Replace font multipliers (remove 1.2x)
    - Use DesignSystemV2.Typography.font()
 
 5. Update Input Area:
    - Replace inputAreaView with ModernInputArea
    - Add proper haptic feedback
 
 6. Update Chat Bubbles:
    - Replace ChatBubbleView with ModernChatBubble
    - Implement message grouping
 
 7. Add Haptics:
    - Add Haptics calls for all interactions
    - Test on physical device
 
 8. Update Shadows:
    - Replace standardShadow() with modernShadow()
    - Use consistent shadow styles
 
 9. Test Responsive Design:
    - Test on iPhone SE, iPhone 14, iPad
    - Verify spacing and layout adjustments
 
 10. Theme Testing:
     - Test all theme options
     - Verify color contrast ratios
*/

// MARK: - Common Patterns

extension View {
    /// Example of how to apply consistent styling
    func cardStyle() -> some View {
        self
            .background(DesignSystemV2.Colors.surface())
            .cornerRadius(DesignSystemV2.Dimensions.CornerRadius.lg)
            .modernShadow(DesignSystemV2.Dimensions.Shadow.md)
            .padding(.horizontal, DesignSystemV2.Spacing.md)
    }
    
    /// Consistent button styling
    func primaryButtonStyle() -> some View {
        self
            .font(DesignSystemV2.Typography.font(.headline))
            .foregroundColor(.white)
            .frame(height: DesignSystemV2.Dimensions.Button.heightStandard)
            .frame(maxWidth: .infinity)
            .background(DesignSystemV2.Colors.gradient(.primary))
            .cornerRadius(DesignSystemV2.Dimensions.CornerRadius.md)
            .modernShadow(DesignSystemV2.Dimensions.Shadow.md)
    }
}

// MARK: - Before/After Examples

struct BeforeAfterExamples: View {
    var body: some View {
        VStack(spacing: 40) {
            // Typography Example
            VStack(alignment: .leading, spacing: 20) {
                Text("Before: Font with 1.2x multiplier")
                    .font(.system(size: 16 * 1.2))
                
                Text("After: Clean typography system")
                    .font(DesignSystemV2.Typography.font(.body))
            }
            
            // Spacing Example
            VStack(alignment: .leading, spacing: 20) {
                Text("Before: Hardcoded padding")
                    .padding(16)
                    .background(Color.gray.opacity(0.1))
                
                Text("After: Consistent spacing")
                    .adaptivePadding()
                    .background(DesignSystemV2.Colors.surface())
                    .modernShadow()
            }
            
            // Button Example
            VStack(spacing: 20) {
                // Before
                Button("Old Button") { }
                    .padding()
                    .background(Color.purple)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                
                // After
                Button("Modern Button") {
                    Haptics.buttonTap()
                }
                .primaryButtonStyle()
            }
        }
        .padding()
    }
}
