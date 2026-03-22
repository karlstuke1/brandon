import SwiftUI

struct PaywallView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedPlan: Plan = .weekly
    @State private var showDismissAlert = false
    
    enum Plan {
        case weekly
        case lifetime
    }
    
    var body: some View {
        ZStack {
            // Inherit Global Mystic Background, or use specific one
            // Color.theme.obsidian.ignoresSafeArea()
            // Using ultra thin material to show through underlying content (if any)
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            Color.black.opacity(0.8).ignoresSafeArea() // Darken it
            
            VStack(spacing: 24) {
                // Top Bar
                HStack {
                    Spacer()
                    Button(action: { showDismissAlert = true }) {
                        Image(systemName: "xmark")
                            .foregroundColor(.theme.ash)
                            .padding()
                    }
                }
                
                ScrollView {
                    VStack(spacing: 32) {
                        // Hook
                        VStack(spacing: 16) {
                            // Blurred Card Preview
                            ZStack {
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(LinearGradient(colors: [.theme.steel, .theme.graphite], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 160, height: 220)
                                    .overlay(
                                        Text("ENCRYPTED")
                                            .style(.monoData)
                                            .foregroundColor(.theme.ember)
                                            .rotationEffect(.degrees(-45))
                                    )
                                    .blur(radius: 10)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.theme.ember.opacity(0.5), lineWidth: 1)
                                    )
                            }
                            
                            VStack(spacing: 8) {
                                Text("Your Profile Is Ready")
                                    .style(.headline)
                                    .foregroundColor(.theme.bone)
                                
                                Text("Threat Level: CLASSIFIED")
                                    .style(.body)
                                    .foregroundColor(.theme.blood)
                                
                                Text("Archetype: [REDACTED]")
                                    .style(.body)
                                    .foregroundColor(.theme.ash)
                            }
                        }
                        
                        // Value Stack
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Full Dossier Includes:")
                                .style(.bodyEmphasis)
                                .foregroundColor(.theme.bone)
                            
                            FeatureRow(icon: "brain.head.profile", text: "Complete Psychological Threat Assessment")
                            FeatureRow(icon: "person.fill.questionmark", text: "Your Dominant Archetype Revealed")
                            FeatureRow(icon: "eye.trianglebadge.exclamationmark", text: "3 Hidden Weaknesses Analysis")
                            FeatureRow(icon: "target", text: "Daily Dominance Missions")
                            FeatureRow(icon: "moon.fill", text: "Shadow Work Integration Guide")
                        }
                        .padding(.horizontal)
                        
                        // Pricing
                        VStack(spacing: 16) {
                            Divider().background(Color.theme.steel)
                            
                            // Weekly
                            PlanCard(
                                isSelected: selectedPlan == .weekly,
                                title: "$6.99/week",
                                subtitle: "Cancel anytime",
                                badge: "MOST FLEXIBLE",
                                badgeColor: .theme.ember
                            ) {
                                selectedPlan = .weekly
                                Haptics.shared.play(.light)
                            }
                            
                            // Lifetime
                            PlanCard(
                                isSelected: selectedPlan == .lifetime,
                                title: "$29.99 once",
                                subtitle: "Pay once, own forever",
                                badge: "BEST VALUE",
                                badgeColor: .theme.gold,
                                savings: "Save 92%"
                            ) {
                                selectedPlan = .lifetime
                                Haptics.shared.play(.light)
                            }
                        }
                        .padding(.horizontal)
                        
                        // CTA
                        VStack(spacing: 16) {
                            Button(action: {
                                Haptics.shared.play(.heavy)
                                appState.completePurchase()
                            }) {
                                Text(selectedPlan == .weekly ? "Unlock for $6.99/week" : "Unlock for $29.99")
                                    .style(.bodyEmphasis)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(LinearGradient(colors: [.theme.blood, .theme.ember], startPoint: .leading, endPoint: .trailing))
                                    .cornerRadius(12)
                                    .shadow(color: .theme.ember.opacity(0.5), radius: 5)
                            }
                            
                            VStack(spacing: 4) {
                                Text("Subscription auto-renews. Cancel anytime in Settings.")
                                    .style(.caption)
                                    .foregroundColor(.theme.ash)
                                Text("Restore Purchases")
                                    .style(.caption)
                                    .foregroundColor(.theme.smoke)
                                    .underline()
                            }
                        }
                        .padding(.horizontal)
                        
                        // Trust
                        HStack(spacing: 16) {
                            Label("Secure", systemImage: "lock.fill")
                            Label("256-bit Encrypted", systemImage: "shield.fill")
                        }
                        .font(.caption) // Standard font for this small text
                        .foregroundColor(.theme.ash)
                        .padding(.bottom, 20)
                    }
                }
            }
        }
        .alert("Leave Your Results Behind?", isPresented: $showDismissAlert) {
            Button("Unlock My Profile", role: .cancel) {}
            Button("Discard Results", role: .destructive) {
                 // Logic to discard or go back to start
                 // For now, maybe just do nothing or reset state? 
                 // Spec says "Permanently lost". Let's assume it resets to start or exits.
            }
        } message: {
            Text("Your rare archetype profile will be permanently lost.")
        }
    }
}

struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark")
                .foregroundColor(.theme.ember)
                .font(.system(size: 14, weight: .bold))
            
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundColor(.theme.smoke)
                    .frame(width: 20)
                Text(text)
                    .style(.body)
                    .foregroundColor(.theme.bone)
            }
        }
    }
}

struct PlanCard: View {
    let isSelected: Bool
    let title: String
    let subtitle: String
    let badge: String
    let badgeColor: Color
    var savings: String? = nil
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .style(.headline)
                        .foregroundColor(.theme.bone)
                    Text(subtitle)
                        .style(.caption)
                        .foregroundColor(.theme.smoke)
                    if let savings = savings {
                        Text(savings)
                            .style(.caption)
                            .foregroundColor(.theme.gold)
                    }
                }
                
                Spacer()
                
                Text(badge)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(badgeColor)
                    .foregroundColor(isSelected ? .white : .black)
                    .cornerRadius(4)
            }
            .padding()
            .background(Color.theme.graphite)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.theme.ember : Color.theme.steel, lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

