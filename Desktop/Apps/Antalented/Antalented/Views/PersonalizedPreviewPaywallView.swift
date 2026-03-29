import SwiftUI

enum PreviewPaywallMode {
    case postAnalysis
    case standalone
}

struct PersonalizedPreviewPaywallView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var subscriptionStore: SubscriptionStore

    let mode: PreviewPaywallMode

    @State private var selectedPlan: PreviewPlan = .annual
    @State private var showHero = false
    @State private var showModules = false
    @State private var showPlans = false
    @State private var isUnlocking = false

    private var calibration: CalibrationProfileSnapshot {
        CalibrationProfileSnapshot.load()
    }

    private var profile: PsychologyProfileModel? {
        appState.psychologyProfile
    }

    private var sampleMission: MissionCardModel? {
        if let first = appState.missionDeck.first {
            return first
        }

        if let profile {
            return LocalAdvisorFallback.missions(for: profile).first
        }

        return nil
    }

    private var ctaTitle: String {
        if isUnlocking || subscriptionStore.isPurchasing {
            return "Processing..."
        }
        return subscriptionStore.ctaTitle(for: selectedPlan.storePlan)
    }

    var body: some View {
        ZStack {
            QuestionSceneBackgroundView(
                descriptor: .resultRevealBackdrop,
                pointCloud: appState.facePointCloud,
                phase: .idle,
                eventToken: selectedPlan.rawValue.hashValue
            )
            .opacity(0.74)

            Color.black.opacity(0.46).ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    header
                    heroCard
                    profileSnapshotCard
                    lockedModules
                    planStack
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 220)
            }
        }
        .onAppear {
            QuizAudioDirector.shared.playPreviewEntrance()

            withAnimation(.easeOut(duration: 0.45)) {
                showHero = true
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.easeOut(duration: 0.38)) {
                    showModules = true
                }
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
                withAnimation(.easeOut(duration: 0.38)) {
                    showPlans = true
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            purchaseDock
        }
    }

    private var header: some View {
        HStack {
            if mode == .standalone {
                Button(action: {
                    withAnimation {
                        appState.currentScreen = .home
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.theme.bone)
                        .frame(width: 38, height: 38)
                        .background(Color.theme.graphite.opacity(0.78))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            } else {
                Color.clear.frame(width: 38, height: 38)
            }

            Spacer()

            VStack(spacing: 4) {
                Text(mode == .postAnalysis ? "DOSSIER PREVIEW" : "PROFILE PREVIEW")
                    .style(.monoData)
                    .foregroundColor(.theme.gold)

                Text(mode == .postAnalysis ? "Open the full dossier" : "Open the full dossier")
                    .style(.caption)
                    .foregroundColor(.theme.smoke)
            }

            Spacer()

            Color.clear.frame(width: 38, height: 38)
        }
    }

    private var heroCard: some View {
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
                        .saturation(0.2)
                        .contrast(1.08)
                } else {
                    LinearGradient(
                        colors: [.theme.graphite, .theme.obsidian, .theme.steel],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            .frame(height: 344)
            .frame(maxWidth: .infinity)
            .clipped()
            .overlay(ScanlineOverlay().opacity(0.22))
            .overlay(
                LinearGradient(
                    colors: [.clear, Color.black.opacity(0.72)],
                    startPoint: .center,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 28))

            VStack(alignment: .leading, spacing: 12) {
                SignalPill(label: calibration.primaryBadge, tint: .theme.gold)

                Text(calibration.primaryIntent.previewHeadline)
                    .style(.headline)
                    .foregroundColor(.theme.bone)

                Text(calibration.promiseLine)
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
        .opacity(showHero ? 1 : 0)
        .scaleEffect(showHero ? 1 : 0.97)
    }

    private var profileSnapshotCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                PreviewSignalBadge(
                    title: "Intensity",
                    value: "\(profile?.threatLevel ?? appState.threatLevel)",
                    tint: .theme.ember
                )

                PreviewSignalBadge(
                    title: "Strength",
                    value: profile?.dominantVector ?? "Calibrating",
                    tint: .theme.frost
                )

                PreviewSignalBadge(
                    title: "Mode",
                    value: calibration.toneLabel,
                    tint: .theme.gold
                )
            }

            Text("PROFILE SNAPSHOT")
                .style(.monoData)
                .foregroundColor(.theme.ember)

            if let profile {
                VStack(alignment: .leading, spacing: 10) {
                    UnlockRow(
                        label: "Core strength",
                        value: profile.dominantVector
                    )

                    UnlockRow(
                        label: "Growth edge",
                        value: profile.pressurePoint
                    )

                    Text(profile.narrativeSummary)
                        .style(.body)
                        .foregroundColor(.theme.bone)
                        .lineSpacing(4)
                        .padding(.top, 4)
                }
            } else {
                Text("Your live signal will appear here after the calibration pass.")
                    .style(.body)
                    .foregroundColor(.theme.smoke)
            }

            if let mission = sampleMission {
                VStack(alignment: .leading, spacing: 8) {
                    Text("MISSION PREVIEW")
                        .style(.caption)
                        .foregroundColor(.theme.gold)

                    Text(mission.title)
                        .style(.bodyEmphasis)
                        .foregroundColor(.theme.bone)

                    Text(mission.instruction)
                        .style(.caption)
                        .foregroundColor(.theme.smoke)
                        .lineSpacing(3)
                }
                .padding(16)
                .background(Color.theme.obsidian.opacity(0.72))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.theme.gold.opacity(0.16), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 18))
            }
        }
        .padding(22)
        .background(Color.theme.graphite.opacity(0.88))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.theme.ember.opacity(0.18), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .opacity(showModules ? 1 : 0)
        .offset(y: showModules ? 0 : 10)
    }

    private var lockedModules: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("INCLUDED WITH PREMIUM")
                .style(.monoData)
                .foregroundColor(.theme.ash)

            VStack(alignment: .leading, spacing: 14) {
                LockedUtilityRow(
                    title: "Blind Spot",
                    description: "See the pattern that costs you influence when you are tired or rushed.",
                    tint: .theme.ember
                )

                LockedUtilityRow(
                    title: "Social Decoder",
                    description: "Read how your silence, force, and restraint get interpreted by other people.",
                    tint: .theme.frost
                )

                LockedUtilityRow(
                    title: "Daily Protocol",
                    description: "Get one clear mission deck plus an advisor that turns pressure into language.",
                    tint: .theme.gold
                )
            }
            .padding(18)
            .background(Color.theme.graphite.opacity(0.82))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.theme.steel.opacity(0.22), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 20))
        }
        .opacity(showModules ? 1 : 0)
        .offset(y: showModules ? 0 : 12)
    }

    private var planStack: some View {
        VStack(spacing: 14) {
            Text("CHOOSE ACCESS")
                .style(.monoData)
                .foregroundColor(.theme.ash)
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(PreviewPlan.allCases) { plan in
                PreviewPlanCard(
                    plan: plan,
                    isSelected: selectedPlan == plan
                ) {
                    selectedPlan = plan
                    QuizAudioDirector.shared.playPlanSelect()
                    Haptics.shared.play(.light)
                }
            }
        }
        .opacity(showPlans ? 1 : 0)
        .offset(y: showPlans ? 0 : 14)
    }

    private var purchaseDock: some View {
        VStack(spacing: 12) {
            if let purchaseErrorMessage = subscriptionStore.purchaseErrorMessage, !purchaseErrorMessage.isEmpty {
                Text(purchaseErrorMessage)
                    .style(.caption)
                    .foregroundColor(.theme.ember)
                    .multilineTextAlignment(.center)
            }

            Button(action: unlock) {
                Text(ctaTitle)
                    .style(.bodyEmphasis)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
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
            .disabled(isUnlocking || subscriptionStore.isPurchasing || subscriptionStore.isRestoring)

            HStack(spacing: 18) {
                Button(action: restorePurchases) {
                    Text(subscriptionStore.isRestoring ? "Restoring..." : "Restore Purchases")
                        .style(.caption)
                        .foregroundColor(.theme.bone)
                }
                .buttonStyle(.plain)
                .disabled(isUnlocking || subscriptionStore.isPurchasing || subscriptionStore.isRestoring)

                Text("Private by design")
                    .style(.caption)
                    .foregroundColor(.theme.ash)
            }

#if DEBUG
            VStack(spacing: 10) {
                Toggle("Auto-skip paywall on this device", isOn: Binding(
                    get: { appState.skipPaywallForDevelopment },
                    set: { appState.setSkipPaywallForDevelopment($0) }
                ))
                .tint(.theme.ember)
                .foregroundColor(.theme.smoke)

                Button(action: {
                    appState.debugSkipPaywallNow()
                }) {
                    Text("Skip now (Debug)")
                        .style(.caption)
                        .foregroundColor(.theme.gold)
                }
                .buttonStyle(.plain)
            }
#endif
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.0), Color.black.opacity(0.86), Color.black.opacity(0.94)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private func unlock() {
        QuizAudioDirector.shared.playPurchaseLift()
        Haptics.shared.play(.heavy)

        Task {
            isUnlocking = true
            defer { isUnlocking = false }
            _ = await subscriptionStore.purchase(plan: selectedPlan.storePlan)
        }
    }

    private func restorePurchases() {
        Task {
            _ = await subscriptionStore.restorePurchases()
        }
    }
}

private enum PreviewPlan: String, CaseIterable, Identifiable {
    case monthly
    case annual

    var id: String { rawValue }

    var storePlan: SubscriptionStore.Plan {
        switch self {
        case .monthly:
            return .monthly
        case .annual:
            return .annual
        }
    }

    var title: String {
        switch self {
        case .monthly:
            return "Monthly Access"
        case .annual:
            return "Annual Access"
        }
    }

    var price: String {
        switch self {
        case .monthly:
            return "$9.99 / month"
        case .annual:
            return "$39.99 / year"
        }
    }

    var badge: String {
        switch self {
        case .monthly:
            return "MOST FLEXIBLE"
        case .annual:
            return "BEST VALUE"
        }
    }

    var benefit: String {
        switch self {
        case .monthly:
            return "Full dossier, advisor, and daily guidance with monthly access."
        case .annual:
            return "Best value. Includes a 7-day trial when eligible, then full annual access."
        }
    }

    func ctaTitle(primaryIntent: CalibrationIntent) -> String {
        switch primaryIntent {
        case .decodeSelf:
            return self == .monthly ? "Unlock full dossier" : "Start trial for full dossier"
        case .socialRead:
            return self == .monthly ? "Unlock social readout" : "Start trial for social readout"
        case .clearerMoves:
            return self == .monthly ? "Unlock next-move plan" : "Start trial for next-move plan"
        case .shadowPattern:
            return self == .monthly ? "Unlock pattern read" : "Start trial for pattern read"
        }
    }
}

private struct PreviewPlanCard: View {
    @EnvironmentObject private var subscriptionStore: SubscriptionStore

    let plan: PreviewPlan
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Text(plan.title)
                            .style(.headline)
                            .foregroundColor(.theme.bone)

                        Text(plan.badge)
                            .style(.caption)
                            .foregroundColor(isSelected ? .theme.void : .theme.gold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.theme.gold : Color.theme.graphite)
                            )
                    }

                    Text(subscriptionStore.headline(for: plan.storePlan))
                        .style(.bodyEmphasis)
                        .foregroundColor(.theme.gold)

                    VStack(alignment: .leading, spacing: 4) {
                        if let savingsText = subscriptionStore.savingsText(for: plan.storePlan) {
                            Text(savingsText)
                                .style(.caption)
                                .foregroundColor(.theme.gold)
                        }

                        Text(subscriptionStore.detailText(for: plan.storePlan))
                            .style(.caption)
                            .foregroundColor(.theme.smoke)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer()

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(isSelected ? .theme.ember : .theme.ash)
            }
            .padding(20)
            .background(Color.theme.graphite.opacity(0.86))
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(
                        isSelected
                            ? Color.theme.ember.opacity(0.28)
                            : Color.theme.steel.opacity(0.8),
                        lineWidth: 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
    }
}

private struct PreviewSignalBadge: View {
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(spacing: 6) {
            Text(title.uppercased())
                .style(.caption)
                .foregroundColor(tint)

            Text(value)
                .style(.bodyEmphasis)
                .foregroundColor(.theme.bone)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Color.theme.graphite.opacity(0.82))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(tint.opacity(0.18), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct UnlockRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label.uppercased())
                .style(.caption)
                .foregroundColor(.theme.ash)
                .frame(width: 118, alignment: .leading)

            Text(value)
                .style(.bodyEmphasis)
                .foregroundColor(.theme.bone)

            Spacer(minLength: 0)
        }
    }
}

private struct LockedUtilityRow: View {
    let title: String
    let description: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title.uppercased())
                    .style(.monoData)
                    .foregroundColor(tint)

                Spacer()

                Image(systemName: "lock.fill")
                    .foregroundColor(.theme.ash)
            }

            Text(description)
                .style(.caption)
                .foregroundColor(.theme.smoke)
                .lineSpacing(3)
        }
    }
}

private struct ScanlineOverlay: View {
    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 7) {
                ForEach(0..<max(1, Int(geo.size.height / 8)), id: \.self) { _ in
                    Rectangle()
                        .fill(Color.white.opacity(0.045))
                        .frame(height: 1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
