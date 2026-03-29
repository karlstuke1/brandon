import SwiftUI

struct PaywallView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var subscriptionStore: SubscriptionStore
    @State private var selectedPlan: SubscriptionStore.Plan = .annual

    var body: some View {
        ZStack {
            LinearGradient(colors: [.theme.void, .theme.obsidian, .theme.graphite], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    Text("DOSSIER LOCKED")
                        .style(.monoData)
                        .foregroundColor(.theme.gold)
                        .padding(.top, 28)

                    Text("Subscribe to unlock the full profile, the AI advisor, and daily guidance.")
                        .style(.headline)
                        .foregroundColor(.theme.bone)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)

                    ForEach(SubscriptionStore.Plan.allCases) { plan in
                        Button {
                            selectedPlan = plan
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(plan.title)
                                        .style(.headline)
                                        .foregroundColor(.theme.bone)
                                    Spacer()
                                    Text(plan.badge)
                                        .style(.monoData)
                                        .foregroundColor(.theme.gold)
                                }
                                Text(subscriptionStore.headline(for: plan))
                                    .style(.bodyEmphasis)
                                    .foregroundColor(selectedPlan == plan ? .theme.gold : .theme.smoke)
                                Text(subscriptionStore.detailText(for: plan))
                                    .style(.caption)
                                    .foregroundColor(.theme.ash)
                            }
                            .padding(18)
                            .background(Color.theme.graphite.opacity(0.86))
                            .overlay(RoundedRectangle(cornerRadius: 18).stroke((selectedPlan == plan ? Color.theme.gold : Color.theme.steel).opacity(0.6), lineWidth: 1))
                            .cornerRadius(18)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 20)
                    }

                    if let error = subscriptionStore.purchaseErrorMessage, !error.isEmpty {
                        Text(error)
                            .style(.caption)
                            .foregroundColor(.theme.ember)
                            .padding(.horizontal, 24)
                    }

                    Button(action: purchase) {
                        Text(subscriptionStore.ctaTitle(for: selectedPlan))
                            .style(.bodyEmphasis)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                            .background(LinearGradient(colors: [.theme.blood, .theme.ember], startPoint: .leading, endPoint: .trailing))
                            .cornerRadius(14)
                    }
                    .padding(.horizontal, 20)

                    Button("Restore Purchases") {
                        Task {
                            if await subscriptionStore.restorePurchases() {
                                appState.completePurchase()
                            }
                        }
                    }
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
                    .padding(.bottom, 40)
                }
            }
        }
        .task { await subscriptionStore.prepare() }
    }

    private func purchase() {
        Task {
            if await subscriptionStore.purchase(plan: selectedPlan) {
                appState.completePurchase()
            }
        }
    }
}
