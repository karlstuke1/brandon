import SwiftUI

struct PaywallView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var subscriptionStore: SubscriptionStore

    @State private var selectedPlan: SubscriptionStore.Plan = .annual

    private let privacyPolicyURL = URL(string: "https://preview--aurora-privacy-shield.lovable.app/privacy")!
    private let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    var body: some View {
        ZStack {
            paywallBackground

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    header
                    teaserCard
                    valueSection
                    planSection
                    actionSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 40)
            }

            if subscriptionStore.isPurchasing || subscriptionStore.isRestoring {
                loadingOverlay
            }
        }
        .task {
            await subscriptionStore.prepare()
        }
    }

    private var paywallBackground: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: .resultRevealBackdrop,
                pointCloud: appState.facePointCloud,
                phase: .idle,
                eventToken: selectedPlan.rawValue.hashValue
            )
            .opacity(0.64)

            LinearGradient(
                colors: [
                    Color.black.opacity(0.78),
                    Color.black.opacity(0.94)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Text("DOSSIER LOCKED")
                .style(.monoData)
                .foregroundColor(.theme.gold)

            Text("Your profile is ready. Subscribe to open the full read, the AI advisor, and your daily guidance.")
                .style(.body)
                .foregroundColor(.theme.bone)
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            if subscriptionStore.isLoadingProducts && subscriptionStore.availableProducts.isEmpty {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(.theme.gold)
                    Text("Connecting to the App Store…")
                        .style(.caption)
                        .foregroundColor(.theme.smoke)
                }
            }
        }
    }

    private var teaserCard: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let generatedImage = appState.generatedArchetypeImage {
                    Image(uiImage: generatedImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else if let selfie = appState.userSelfie {
                    Image(uiImage: selfie)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .saturation(0.12)
                        .contrast(1.08)
                } else {
                    LinearGradient(
                        colors: [.theme.graphite, .theme.obsidian, .theme.steel],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            .frame(height: 330)
            .frame(maxWidth: .infinity)
            .blur(radius: 12)
            .overlay(Color.black.opacity(0.38))
            .overlay(scanOverlay)
            .overlay(
                LinearGradient(
                    colors: [.clear, Color.black.opacity(0.82)],
                    startPoint: .center,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 28))

            VStack(alignment: .leading, spacing: 10) {
                lockPill

                Text("Preview only")
                    .style(.headline)
                    .foregroundColor(.theme.bone)

                Text("You've seen the opening snapshot. Subscribe to open the full profile, ask follow-up questions in the AI advisor, and unlock the full mission deck.")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
                    .lineSpacing(4)
            }
            .padding(22)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 28)
                .stroke(Color.theme.gold.opacity(0.18), lineWidth: 1)
        )
    }

    private var scanOverlay: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28)
                .stroke(Color.theme.ember.opacity(0.22), lineWidth: 1)

            VStack(spacing: 14) {
                HStack {
                    Text("PREVIEW ONLY")
                        .style(.monoData)
                        .foregroundColor(.theme.ember)
                    Spacer()
                    Text("LOCKED")
                        .style(.monoData)
                        .foregroundColor(.theme.gold)
                }

                Spacer()

                VStack(spacing: 8) {
                    RedactedLine(width: 0.74)
                    RedactedLine(width: 0.58)
                    RedactedLine(width: 0.82)
                }
            }
            .padding(20)
        }
        .padding(1)
    }

    private var lockPill: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.system(size: 11, weight: .bold))
            Text("SUBSCRIPTION REQUIRED")
                .style(.monoData)
        }
        .foregroundColor(.theme.gold)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.theme.graphite.opacity(0.84))
        .clipShape(Capsule())
    }

    private var valueSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("FULL ACCESS INCLUDES")
                .style(.monoData)
                .foregroundColor(.theme.ash)
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 12) {
                ValueTile(
                    icon: "brain.head.profile",
                    title: "Full insights",
                    message: "Unlock your core strength, growth edge, full narrative read, and deeper pattern breakdown."
                )

                ValueTile(
                    icon: "message.badge.waveform",
                    title: "AI advisor",
                    message: "Ask follow-up questions and get concise, practical guidance tied to your live profile."
                )

                ValueTile(
                    icon: "target",
                    title: "Daily guidance",
                    message: "Get missions, quote cards, and a premium home screen shaped by the same result."
                )
            }
        }
    }

    private var planSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("CHOOSE ACCESS")
                .style(.monoData)
                .foregroundColor(.theme.ash)
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(SubscriptionStore.Plan.allCases) { plan in
                PaywallPlanCard(
                    plan: plan,
                    headline: subscriptionStore.headline(for: plan),
                    detail: subscriptionStore.detailText(for: plan),
                    badge: plan.badge,
                    trial: subscriptionStore.trialText(for: plan),
                    savings: subscriptionStore.savingsText(for: plan),
                    isSelected: selectedPlan == plan
                ) {
                    selectedPlan = plan
                    Haptics.shared.play(.light)
                }
            }
        }
    }

    private var actionSection: some View {
        VStack(spacing: 14) {
            #if DEBUG
            VStack(spacing: 10) {
                Toggle(isOn: Binding(
                    get: { appState.skipPaywallForDevelopment },
                    set: { appState.setSkipPaywallForDevelopment($0) }
                )) {
                    Text("Auto-skip paywall on this device")
                        .style(.caption)
                        .foregroundColor(.theme.bone)
                }
                .toggleStyle(.switch)
                .tint(.theme.gold)

                Button(action: {
                    appState.debugSkipPaywallNow()
                }) {
                    Text("Skip now (Debug)")
                        .style(.bodyEmphasis)
                        .foregroundColor(.theme.void)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.theme.gold)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }

            if subscriptionStore.availableProducts.isEmpty {
                Text("Debug build: if App Store products are unavailable, Continue will unlock premium locally for testing.")
                    .style(.caption)
                    .foregroundColor(.theme.gold)
                    .multilineTextAlignment(.center)
            }
            #endif

            if let errorMessage = subscriptionStore.purchaseErrorMessage,
               !errorMessage.isEmpty {
                Text(errorMessage)
                    .style(.caption)
                    .foregroundColor(.theme.ember)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button(action: purchaseSelectedPlan) {
                Text(subscriptionStore.ctaTitle(for: selectedPlan))
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        LinearGradient(
                            colors: [.theme.blood, .theme.ember],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .shadow(color: .theme.ember.opacity(0.22), radius: 14, y: 10)
            }
            .buttonStyle(.plain)
            .disabled(subscriptionStore.isPurchasing || subscriptionStore.isRestoring)
            .opacity(subscriptionStore.isPurchasing || subscriptionStore.isRestoring ? 0.7 : 1)

            Text(subscriptionStore.detailText(for: selectedPlan))
                .style(.caption)
                .foregroundColor(.theme.smoke)
                .multilineTextAlignment(.center)

            Button(action: restorePurchases) {
                Text("Restore Purchases")
                    .style(.bodyEmphasis)
                    .foregroundColor(.theme.bone)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Color.theme.graphite.opacity(0.88))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(Color.theme.steel.opacity(0.9), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .disabled(subscriptionStore.isPurchasing || subscriptionStore.isRestoring)
            .opacity(subscriptionStore.isPurchasing || subscriptionStore.isRestoring ? 0.7 : 1)

            VStack(spacing: 6) {
                Text("Plans")
                    .style(.caption)
                    .foregroundColor(.theme.ash)

                Text("\(subscriptionStore.headline(for: .monthly)) or \(subscriptionStore.headline(for: .annual))")
                    .style(.bodyEmphasis)
                    .foregroundColor(.theme.bone)

                Text("7-day free trial applies to annual only. Pricing and trial eligibility are finalized by App Store Connect.")
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 4)

            VStack(spacing: 8) {
                Text("By subscribing, you agree to our")
                    .style(.caption)
                    .foregroundColor(.theme.smoke)

                HStack(spacing: 4) {
                    Link("Privacy Policy", destination: privacyPolicyURL)
                        .style(.caption)
                        .foregroundColor(.theme.gold)

                    Text("and")
                        .style(.caption)
                        .foregroundColor(.theme.smoke)

                    Link("Terms of Use", destination: termsURL)
                        .style(.caption)
                        .foregroundColor(.theme.gold)
                }
            }
        }
    }

    private var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()

            VStack(spacing: 12) {
                ProgressView()
                    .scaleEffect(1.1)
                    .tint(.theme.gold)

                Text(subscriptionStore.isRestoring ? "Restoring access…" : "Securing subscription…")
                    .style(.bodyEmphasis)
                    .foregroundColor(.theme.bone)
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 24)
            .background(Color.theme.graphite.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 20))
        }
    }

    private func purchaseSelectedPlan() {
        Haptics.shared.play(.heavy)

        Task {
            _ = await subscriptionStore.purchase(plan: selectedPlan)
        }
    }

    private func restorePurchases() {
        Haptics.shared.play(.medium)

        Task {
            _ = await subscriptionStore.restorePurchases()
        }
    }
}

private struct ValueTile: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.theme.gold)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .style(.bodyEmphasis)
                    .foregroundColor(.theme.bone)

                Text(message)
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
                    .lineSpacing(3)
            }

            Spacer()
        }
        .padding(18)
        .background(Color.theme.graphite.opacity(0.86))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.theme.steel.opacity(0.24), lineWidth: 1)
        )
    }
}

private struct PaywallPlanCard: View {
    let plan: SubscriptionStore.Plan
    let headline: String
    let detail: String
    let badge: String
    let trial: String?
    let savings: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(plan.title)
                            .style(.headline)
                            .foregroundColor(.theme.bone)

                        Text(headline)
                            .style(.bodyEmphasis)
                            .foregroundColor(.theme.gold)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        Text(badge)
                            .style(.caption)
                            .foregroundColor(isSelected ? .theme.void : .theme.gold)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.theme.gold : Color.theme.graphite)
                            )

                        if let savings {
                            Text(savings)
                                .style(.caption)
                                .foregroundColor(.theme.ember)
                        }
                    }
                }

                if let trial {
                    Text(trial.uppercased())
                        .style(.monoData)
                        .foregroundColor(.theme.ember)
                }

                Text(detail)
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
                    .multilineTextAlignment(.leading)

                HStack {
                    Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                        .foregroundColor(isSelected ? .theme.ember : .theme.ash)

                    Spacer()
                }
            }
            .padding(18)
            .background(Color.theme.graphite.opacity(0.9))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(
                        isSelected ? Color.theme.ember.opacity(0.32) : Color.theme.steel.opacity(0.8),
                        lineWidth: isSelected ? 1.6 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

private struct RedactedLine: View {
    let width: CGFloat

    var body: some View {
        Capsule()
            .fill(Color.theme.bone.opacity(0.18))
            .frame(width: 240 * width, height: 10)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
