import StoreKit
import SwiftUI
import UIKit

@MainActor
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss

    let isDismissible: Bool

    @State private var selectedPlan: PaywallPlan = .yearly
    @State private var productsByPlan: [PaywallPlan: Product] = [:]
    @State private var isLoadingProducts = true
    @State private var isProcessingPurchase = false
    @State private var isRestoringPurchases = false
    @State private var errorMessage: String?
    @State private var purchaseMessage: String?

    private let privacyPolicyURL = URL(string: "https://preview--aurora-privacy-shield.lovable.app/privacy")!
    private let termsOfUseURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    private var preferredLanguage: PaywallLanguage {
        PaywallLanguage(from: PreferenceStore.shared.primaryLanguage)
    }

    private var copy: PaywallCopy {
        .init(language: preferredLanguage)
    }

    private var configuredPlanIDs: [PaywallPlan: String] {
        var ids: [PaywallPlan: String] = [
            .yearly: ConfigurationService.shared.getPaywallYearlyProductId()
        ]

        if let monthlyId = ConfigurationService.shared.getPaywallMonthlyProductId() {
            ids[.monthly] = monthlyId
        }

        return ids
    }

    private var availablePlans: [PaywallPlan] {
        let configured = PaywallPlan.allCases.filter { configuredPlanIDs[$0] != nil }
        return configured.isEmpty ? [.yearly] : configured
    }

    private var displayedPlans: [PaywallPlan] {
        let loadedPlans = availablePlans.filter { productsByPlan[$0] != nil }
        return loadedPlans.isEmpty ? availablePlans : loadedPlans
    }

    init(isDismissible: Bool = true) {
        self.isDismissible = isDismissible
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            backgroundLayer

            VStack(spacing: 0) {
                Spacer(minLength: 140)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        handleBar
                        header
                        heroCard
                        planSection
                        benefitsSection
                        footerSection
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 18)
                    .padding(.bottom, 22)
                }
                .frame(maxWidth: 560)
                .background(
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 34, style: .continuous)
                                .fill(Color.white.opacity(0.05))
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }

            if isProcessingPurchase || isRestoringPurchases {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()

                ProgressView(isRestoringPurchases ? copy.restoringPurchases : copy.processingPurchase)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .background(Color.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .foregroundStyle(.white)
            }
        }
        .task { await reloadProducts() }
    }

    private var backgroundLayer: some View {
        ZStack(alignment: .bottom) {
            Rectangle()
                .fill(Color.black.opacity(0.12))
                .ignoresSafeArea()

            LinearGradient(
                colors: [
                    Color.clear,
                    Color.black.opacity(0.10),
                    Color(red: 0.03, green: 0.03, blue: 0.05).opacity(0.58)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ZStack {
                Circle()
                    .fill(Color(red: 1.0, green: 0.49, blue: 0.42).opacity(0.18))
                    .frame(width: 280, height: 280)
                    .blur(radius: 80)
                    .offset(x: 150, y: -40)

                Circle()
                    .fill(Color(red: 0.42, green: 0.80, blue: 1.0).opacity(0.12))
                    .frame(width: 260, height: 260)
                    .blur(radius: 90)
                    .offset(x: -170, y: 120)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    private var handleBar: some View {
        Capsule()
            .fill(Color.white.opacity(0.28))
            .frame(width: 42, height: 5)
            .frame(maxWidth: .infinity)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(copy.headerBadge)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.08), in: Capsule())

                Text(copy.headerTitle)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }

            Spacer(minLength: 0)

            if isDismissible {
                Button {
                    Analytics.track(event: .paywallClosed)
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                badge(text: copy.offerBadge, tint: Color(red: 1.0, green: 0.72, blue: 0.40))

                if displayedPlans.contains(.yearly) {
                    badge(text: copy.trialBadge, tint: Color(red: 0.55, green: 0.88, blue: 1.0))
                }
            }

            Text(copy.heroTitle)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text(copy.heroSubtitle)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.76))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                metricPill(icon: "phone.fill", title: copy.metricCalls)
                metricPill(icon: "waveform", title: copy.metricLipSync)
                metricPill(icon: "sparkles", title: copy.metricUnlock)
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private var planSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.planSectionTitle)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)

            if isLoadingProducts {
                ProgressView(copy.loadingProducts)
                    .tint(.white)
                    .foregroundStyle(.white.opacity(0.84))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
            } else {
                VStack(spacing: 10) {
                    ForEach(displayedPlans) { plan in
                        planRow(for: plan)
                    }
                }

                Button(action: {
                    Task { await purchaseSelectedPlan() }
                }) {
                    VStack(spacing: 4) {
                        Text(isProcessingPurchase ? copy.processingPurchase : ctaTitle)
                            .font(.headline.weight(.semibold))
                        Text(ctaSubtitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.80))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 62)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.98, green: 0.48, blue: 0.44),
                                Color(red: 0.82, green: 0.23, blue: 0.42)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 24, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isProcessingPurchase || isLoadingProducts || product(for: selectedPlan) == nil)
                .opacity((isProcessingPurchase || isLoadingProducts || product(for: selectedPlan) == nil) ? 0.72 : 1)

                Text(renewalCopy(for: selectedPlan) ?? copy.defaultRenewalCopy)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)

                if let purchaseMessage {
                    Text(purchaseMessage)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(SubscriptionManager.shared.isSubscriber ? Color.green.opacity(0.94) : Color.orange.opacity(0.92))
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.orange.opacity(0.92))
                }

                Button(action: {
                    Task { await restorePurchases() }
                }) {
                    Text(isRestoringPurchases ? copy.restoringPurchases : copy.restorePurchases)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 50)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isProcessingPurchase || isRestoringPurchases)
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    private func planRow(for plan: PaywallPlan) -> some View {
        let isSelected = plan == selectedPlan

        return Button(action: { selectedPlan = plan }) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(copy.planTitle(for: plan))
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white)

                        if let badge = copy.planBadge(for: plan) {
                            Text(badge)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Color(red: 0.10, green: 0.11, blue: 0.15))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.90), in: Capsule())
                        }
                    }

                    Text(copy.planSubtitle(for: plan))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.68))

                    if plan == .yearly {
                        Text(copy.yearlyMicroCopy)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color(red: 0.63, green: 0.88, blue: 0.98))
                    } else if let equivalent = monthlyEquivalentText() {
                        Text(equivalent)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.56))
                    }
                }

                Spacer(minLength: 0)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(displayPrice(for: plan) ?? copy.planFallbackPrice(for: plan))
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)

                    if let detail = copy.planPriceDetail(for: plan) {
                        Text(detail)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.58))
                    }
                }

                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(isSelected ? 0.92 : 0.24), lineWidth: 2)
                        .frame(width: 24, height: 24)

                    if isSelected {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 12, height: 12)
                    }
                }
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(isSelected ? Color.white.opacity(0.14) : Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(isSelected ? Color.white.opacity(0.30) : Color.white.opacity(0.10), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var benefitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(copy.benefitsTitle)
                .font(.headline)
                .foregroundStyle(.white)

            benefitRow(icon: "phone.connection.fill", title: copy.benefitCallTitle, subtitle: copy.benefitCallSubtitle)
            benefitRow(icon: "heart.text.square.fill", title: copy.benefitChatTitle, subtitle: copy.benefitChatSubtitle)
            benefitRow(icon: "sparkles", title: copy.benefitAvatarTitle, subtitle: copy.benefitAvatarSubtitle)
        }
        .padding(20)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    private var footerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(copy.footerDisclaimer)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                legalLink(title: copy.privacy, systemImage: "lock.shield.fill", destination: privacyPolicyURL)
                legalLink(title: copy.terms, systemImage: "doc.text.fill", destination: termsOfUseURL)
            }

            if #available(iOS 15.0, *) {
                Button(copy.manageSubscriptions) {
                    Task {
                        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                            try? await AppStore.showManageSubscriptions(in: scene)
                        }
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.88))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.08), in: Capsule())
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
    }

    private var ctaTitle: String {
        if selectedPlan == .yearly {
            return copy.ctaYearly
        }
        return copy.ctaMonthly
    }

    private var ctaSubtitle: String {
        displayPrice(for: selectedPlan) ?? copy.planFallbackPrice(for: selectedPlan)
    }

    private func badge(text: String, tint: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tint.opacity(0.10), in: Capsule())
            .overlay(
                Capsule()
                    .stroke(tint.opacity(0.28), lineWidth: 1)
            )
    }

    private func legalLink(title: String, systemImage: String, destination: URL) -> some View {
        Link(destination: destination) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.caption.weight(.bold))
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(.white.opacity(0.90))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.08), in: Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func metricPill(icon: String, title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
            Text(title)
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(.white.opacity(0.84))
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.white.opacity(0.08), in: Capsule())
    }

    private func benefitRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Color.white.opacity(0.08), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.66))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
    }

    private func product(for plan: PaywallPlan) -> Product? {
        productsByPlan[plan]
    }

    private func displayPrice(for plan: PaywallPlan) -> String? {
        product(for: plan)?.displayPrice
    }

    private func monthlyEquivalentText() -> String? {
        guard let yearlyProduct = product(for: .yearly) else { return nil }

        let monthlyEquivalent = yearlyProduct.price / Decimal(12)
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale.current
        guard let monthlyString = formatter.string(from: monthlyEquivalent as NSDecimalNumber) else {
            return nil
        }

        return copy.monthlyEquivalent(monthlyString)
    }

    private func renewalCopy(for plan: PaywallPlan) -> String? {
        guard let product = product(for: plan) else { return nil }

        switch product.subscription?.subscriptionPeriod.unit {
        case .year:
            return copy.yearlyRenewalCopy(product.displayPrice)
        case .month:
            return copy.monthlyRenewalCopy(product.displayPrice)
        case .week:
            return copy.weeklyRenewalCopy(product.displayPrice)
        case .day:
            return copy.dailyRenewalCopy(product.displayPrice)
        case .none:
            return nil
        @unknown default:
            return nil
        }
    }

    private func reloadProducts() async {
        purchaseMessage = nil
        errorMessage = nil

        do {
            let ids = Array(configuredPlanIDs.values)
            let products = try await Product.products(for: ids)
            productsByPlan = configuredPlanIDs.reduce(into: [:]) { partialResult, pair in
                partialResult[pair.key] = products.first(where: { $0.id == pair.value })
            }

            if productsByPlan[selectedPlan] == nil, let fallback = displayedPlans.first {
                selectedPlan = fallback
            }
        } catch {
            errorMessage = copy.priceLoadError
            Analytics.track(event: .paywallError(message: error.localizedDescription))
        }

        isLoadingProducts = false
    }

    private func purchaseSelectedPlan() async {
        guard let product = product(for: selectedPlan) else {
            errorMessage = copy.planLoadError
            return
        }

        isProcessingPurchase = true
        errorMessage = nil
        purchaseMessage = nil

        do {
            switch try await product.purchase() {
            case .success(let result):
                guard case .verified(let tx) = result else {
                    throw SimpleError(copy.purchaseVerificationFailed)
                }
                await tx.finish()
                await SubscriptionManager.shared.refreshStatusAfterPurchase()
                Analytics.track(event: .purchaseSuccess(price: product.displayPrice))
                dismiss()
            case .userCancelled:
                Analytics.track(event: .purchaseCancelled)
            case .pending:
                errorMessage = copy.purchasePending
            @unknown default:
                errorMessage = copy.purchaseUnknown
            }
        } catch {
            errorMessage = error.localizedDescription
            Analytics.track(event: .paywallError(message: error.localizedDescription))
        }

        isProcessingPurchase = false
    }

    private func restorePurchases() async {
        isRestoringPurchases = true
        errorMessage = nil
        purchaseMessage = nil

        do {
            try await AppStore.sync()
            await SubscriptionManager.shared.refreshStatusAfterPurchase()
            if SubscriptionManager.shared.isSubscriber {
                purchaseMessage = copy.restoreSuccess
                dismiss()
            } else {
                errorMessage = copy.restoreNoSubscription
            }
        } catch {
            errorMessage = copy.restoreFailed
            Analytics.track(event: .paywallError(message: error.localizedDescription))
        }

        isRestoringPurchases = false
    }
}

private enum PaywallPlan: String, CaseIterable, Identifiable {
    case yearly
    case monthly

    var id: String { rawValue }
}

private enum PaywallLanguage {
    case english
    case korean

    init(from language: AppPrimaryLanguage?) {
        switch language {
        case .korean:
            self = .korean
        default:
            self = .english
        }
    }
}

private struct PaywallCopy {
    let language: PaywallLanguage

    var headerBadge: String {
        localized(en: "LIORA PREMIUM", ko: "리오라 프리미엄")
    }

    var headerTitle: String {
        localized(en: "Start with 3 days free", ko: "3일 무료로 시작하기")
    }

    var offerBadge: String {
        localized(en: "LIMITED OFFER", ko: "한정 오퍼")
    }

    var trialBadge: String {
        localized(en: "3 DAYS FREE", ko: "3일 무료")
    }

    var heroTitle: String {
        localized(en: "Unlock the full Liora experience", ko: "리오라의 전체 경험을 잠금 해제하세요")
    }

    var heroSubtitle: String {
        localized(
            en: "Get uninterrupted voice calls, premium content, and the most natural live avatar experience without the free-tier limits.",
            ko: "무료 제한 없이 끊김 없는 음성 통화, 프리미엄 콘텐츠, 그리고 가장 자연스러운 라이브 아바타 경험을 이용하세요."
        )
    }

    var metricCalls: String {
        localized(en: "Unlimited calls", ko: "무제한 통화")
    }

    var metricLipSync: String {
        localized(en: "Live lip sync", ko: "실시간 립싱크")
    }

    var metricUnlock: String {
        localized(en: "All premium features", ko: "모든 프리미엄 기능")
    }

    var planSectionTitle: String {
        localized(en: "Choose your plan", ko: "플랜 선택")
    }

    var loadingProducts: String {
        localized(en: "Loading plans…", ko: "플랜을 불러오는 중…")
    }

    var processingPurchase: String {
        localized(en: "Preparing…", ko: "준비 중…")
    }

    var restoringPurchases: String {
        localized(en: "Restoring purchases…", ko: "구매 내역 복원 중…")
    }

    var defaultRenewalCopy: String {
        localized(
            en: "Your subscription renews automatically unless canceled in Apple ID settings.",
            ko: "구독은 Apple ID 설정에서 취소하지 않는 한 자동으로 갱신됩니다."
        )
    }

    var restorePurchases: String {
        localized(en: "Restore purchases", ko: "구매 복원")
    }

    var benefitsTitle: String {
        localized(en: "What premium includes", ko: "프리미엄 포함 혜택")
    }

    var benefitCallTitle: String {
        localized(en: "No call time limits", ko: "통화 시간 제한 없음")
    }

    var benefitCallSubtitle: String {
        localized(
            en: "Keep talking without the free call cap or early interruption.",
            ko: "무료 통화 제한이나 조기 종료 없이 계속 대화할 수 있습니다."
        )
    }

    var benefitChatTitle: String {
        localized(en: "Deeper conversations", ko: "더 깊은 대화")
    }

    var benefitChatSubtitle: String {
        localized(
            en: "Unlock longer chats, more intimate interactions, and future premium features.",
            ko: "더 긴 채팅, 더 친밀한 상호작용, 그리고 앞으로 추가될 프리미엄 기능을 이용하세요."
        )
    }

    var benefitAvatarTitle: String {
        localized(en: "Best live avatar quality", ko: "최고의 라이브 아바타 품질")
    }

    var benefitAvatarSubtitle: String {
        localized(
            en: "Enjoy the full live character presentation with the most natural on-screen experience.",
            ko: "가장 자연스러운 화면 연출로 전체 라이브 캐릭터 경험을 즐기세요."
        )
    }

    var footerDisclaimer: String {
        localized(
            en: "Subscriptions can be canceled anytime in Apple ID settings. Pricing and billing are handled by the App Store.",
            ko: "구독은 Apple ID 설정에서 언제든지 취소할 수 있습니다. 가격과 결제는 App Store에서 처리됩니다."
        )
    }

    var privacy: String {
        localized(en: "Privacy", ko: "개인정보")
    }

    var terms: String {
        localized(en: "Terms", ko: "이용약관")
    }

    var manageSubscriptions: String {
        localized(en: "Manage subscriptions", ko: "구독 관리")
    }

    var ctaYearly: String {
        localized(en: "Start 3-day free trial", ko: "3일 무료 체험 시작")
    }

    var ctaMonthly: String {
        localized(en: "Start now", ko: "지금 시작")
    }

    var yearlyMicroCopy: String {
        localized(en: "You will not be charged until the free trial ends", ko: "무료 체험 종료 전까지는 청구되지 않습니다")
    }

    var priceLoadError: String {
        localized(en: "Could not load pricing information.", ko: "가격 정보를 불러오지 못했습니다.")
    }

    var planLoadError: String {
        localized(en: "Could not load the selected plan. Please try again.", ko: "선택한 플랜을 불러오지 못했습니다. 다시 시도해 주세요.")
    }

    var purchaseVerificationFailed: String {
        localized(en: "Purchase could not be verified.", ko: "구매를 확인할 수 없습니다.")
    }

    var purchasePending: String {
        localized(en: "Purchase is pending approval.", ko: "구매가 승인 대기 중입니다.")
    }

    var purchaseUnknown: String {
        localized(en: "Could not confirm the purchase state.", ko: "구매 상태를 확인할 수 없습니다.")
    }

    var restoreSuccess: String {
        localized(en: "Purchases restored.", ko: "구매 내역을 복원했습니다.")
    }

    var restoreNoSubscription: String {
        localized(en: "No active subscription was found to restore.", ko: "복원할 활성 구독을 찾지 못했습니다.")
    }

    var restoreFailed: String {
        localized(en: "Could not restore purchases.", ko: "구매 내역을 복원하지 못했습니다.")
    }

    func planTitle(for plan: PaywallPlan) -> String {
        switch plan {
        case .yearly:
            return localized(en: "Yearly plan", ko: "연간 플랜")
        case .monthly:
            return localized(en: "Monthly plan", ko: "월간 플랜")
        }
    }

    func planSubtitle(for plan: PaywallPlan) -> String {
        switch plan {
        case .yearly:
            return localized(en: "3 days free, then cancel anytime.", ko: "3일 무료 체험 후 언제든지 취소할 수 있습니다.")
        case .monthly:
            return localized(en: "A flexible standard plan to get started.", ko: "가볍게 시작할 수 있는 유연한 기본 플랜입니다.")
        }
    }

    func planFallbackPrice(for plan: PaywallPlan) -> String {
        switch plan {
        case .yearly:
            return localized(en: "Yearly price", ko: "연간 요금")
        case .monthly:
            return localized(en: "Monthly price", ko: "월간 요금")
        }
    }

    func planBadge(for plan: PaywallPlan) -> String? {
        switch plan {
        case .yearly:
            return trialBadge
        case .monthly:
            return nil
        }
    }

    func planPriceDetail(for plan: PaywallPlan) -> String? {
        switch plan {
        case .yearly:
            return localized(en: "then yearly", ko: "이후 연간")
        case .monthly:
            return nil
        }
    }

    func monthlyEquivalent(_ value: String) -> String {
        localized(en: "Effective \(value) / month", ko: "실질적으로 월 \(value)")
    }

    func yearlyRenewalCopy(_ price: String) -> String {
        localized(
            en: "After the 3-day free trial, \(price) / year. Renews automatically until canceled.",
            ko: "3일 무료 체험 후 연 \(price)으로 자동 갱신되며, 언제든지 취소할 수 있습니다."
        )
    }

    func monthlyRenewalCopy(_ price: String) -> String {
        localized(
            en: "\(price) / month. Renews automatically until canceled.",
            ko: "월 \(price)으로 자동 갱신되며, 언제든지 취소할 수 있습니다."
        )
    }

    func weeklyRenewalCopy(_ price: String) -> String {
        localized(
            en: "\(price) / week. Renews automatically until canceled.",
            ko: "주 \(price)으로 자동 갱신되며, 언제든지 취소할 수 있습니다."
        )
    }

    func dailyRenewalCopy(_ price: String) -> String {
        localized(
            en: "\(price) / day. Renews automatically until canceled.",
            ko: "일 \(price)으로 자동 갱신되며, 언제든지 취소할 수 있습니다."
        )
    }

    private func localized(en: String, ko: String) -> String {
        switch language {
        case .english:
            return en
        case .korean:
            return ko
        }
    }
}

private struct SimpleError: LocalizedError {
    var errorDescription: String?
    init(_ desc: String) { self.errorDescription = desc }
}

enum Analytics {
    static func track(event: Event) {}

    enum Event {
        case paywallClosed
        case purchaseSuccess(price: String)
        case purchaseCancelled
        case paywallError(message: String)
    }
}
