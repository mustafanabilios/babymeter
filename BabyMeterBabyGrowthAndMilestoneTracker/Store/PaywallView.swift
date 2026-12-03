import StoreKit
import SwiftUI

struct PaywallView: View {
    var isMandatory = false
    var showsCurrentTrial = false
    var sourceEvent: String = "paywall_viewed"
    var onEntitlementConfirmed: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var store = StoreManager.shared
    @State private var selection: StorePlan = .lifetime
    @State private var confirmsLifetimeDuringTrial = false
    @State private var showsOfferCodeRedemption = false

    private var availablePlans: [StorePlan] { StorePlan.allCases.filter { store.package(for: $0) != nil } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    PaywallHeroIllustration(height: 72)
                    heroCopy
                    if showsCurrentTrial, store.isAppleTrialActive { currentTrialBanner }
                    PaywallFeatureCard(features: PaywallContent.features)
                    planPicker
                    statusArea
                    purchaseActions
                    PaywallLoveBanner()
                    offerCodeCard
                    policyLinks
                }.padding(20)
            }
            .background(BMColor.background)
            .navigationTitle(String(localized: "BabyMeter Premium"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { if !isMandatory { ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Close")) { dismiss() } } } }
            .interactiveDismissDisabled(isMandatory)
            .offerCodeRedemption(isPresented: $showsOfferCodeRedemption)
            .onChange(of: showsOfferCodeRedemption) { wasShowing, isShowing in
                guard wasShowing, !isShowing else { return }
                Task { await store.refreshEntitlements() }
            }
            .task {
                BillingEventRecorder.shared.record(sourceEvent)
                await store.refreshEntitlements(); await store.loadProducts()
                if !showsCurrentTrial, store.paidEntitlementActive { dismiss() }
                if !availablePlans.contains(selection), let first = availablePlans.first { selection = first }
            }
            .confirmationDialog(String(localized: "Keep your Apple subscription in mind"), isPresented: $confirmsLifetimeDuringTrial, titleVisibility: .visible) {
                Button(String(localized: "Buy Lifetime Access")) { purchase(.lifetime) }
                Button(String(localized: "Manage subscription")) { store.openSubscriptionManagement() }
                Button(String(localized: "Cancel"), role: .cancel) { }
            } message: {
                Text(String(localized: "Buying Lifetime Access does not automatically cancel your current Apple subscription trial. You can manage or cancel the subscription in Apple Subscriptions."))
            }
        }
    }

    private var heroCopy: some View {
        VStack(spacing: 8) {
            Text(PaywallModel.eyebrow).font(.bmBodyMedium(11)).tracking(1).foregroundStyle(BMColor.deepSage)
            Text(PaywallModel.headline).font(.bmHeading(28)).multilineTextAlignment(.center).foregroundStyle(BMColor.textPrimary)
            Text(PaywallModel.subtitle).font(.bmBody(15)).multilineTextAlignment(.center).foregroundStyle(BMColor.textSecondary)
        }
    }

    private var currentTrialBanner: some View {
        VStack(spacing: 5) {
            Text(String(localized: "Your 3-day trial is active")).font(.bmHeading(18))
            if let plan = store.currentPlan { Text(String(localized: "Current plan: \(PaywallModel.title(for: plan))")) }
            if let end = store.trialEndDate { Text(String(localized: "Trial ends \(end.formatted(date: .abbreviated, time: .omitted))")) }
        }.font(.bmBody(13)).multilineTextAlignment(.center).padding(14).frame(maxWidth: .infinity)
            .background(BMColor.deepSage.opacity(0.1), in: RoundedRectangle(cornerRadius: BMRadius.control))
    }

    private var planPicker: some View {
        VStack(spacing: 10) {
            ForEach(availablePlans) { plan in
                Button { selection = plan; BillingEventRecorder.shared.record("product_selected", plan: plan) } label: {
                    HStack(alignment: .top) {
                        Image(systemName: selection == plan ? "checkmark.circle.fill" : "circle").foregroundStyle(BMColor.deepSage)
                        VStack(alignment: .leading, spacing: 4) {
                            if plan == .lifetime { Text(String(localized: "LAUNCH OFFER")) }
                            if plan == .annual { Text(String(localized: "BEST VALUE")) }
                            Text(PaywallModel.title(for: plan)).font(.bmBodyMedium(16)).foregroundStyle(BMColor.textPrimary)
                            Text(PaywallModel.detail(for: plan, eligibility: store.trialEligibility(for: plan), price: store.price(for: plan)))
                                .font(.bmBody(12)).foregroundStyle(BMColor.textSecondary)
                            if showsCurrentTrial, store.currentPlan == plan, store.isAppleTrialActive { Text(String(localized: "Current trial")).font(.bmBodyMedium(12)).foregroundStyle(BMColor.deepSage) }
                            if plan == .annual, let saving = store.annualSavingsText { Text(saving).font(.bmBodyMedium(11)).foregroundStyle(BMColor.deepSage) }
                        }
                        Spacer()
                    }.padding(14).background(BMColor.cardBackground)
                        .overlay(RoundedRectangle(cornerRadius: BMRadius.control).stroke(selection == plan ? BMColor.deepSage : BMColor.textSecondary.opacity(0.2), lineWidth: selection == plan ? 2 : 1))
                        .clipShape(RoundedRectangle(cornerRadius: BMRadius.control))
                }.buttonStyle(.plain).accessibilityAddTraits(selection == plan ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private var statusArea: some View {
        if store.isLoadingProducts || store.isRefreshingCustomerInfo { ProgressView(String(localized: "Connecting to the App Store…")) }
        if let error = store.purchaseErrorMessage { Text(error).font(.bmBody(13)).foregroundStyle(BMColor.flagAmber).multilineTextAlignment(.center) }
    }

    private var purchaseActions: some View {
        VStack(spacing: 11) {
            if showsCurrentTrial, store.isAppleTrialActive {
                PaywallCTAButton(title: String(localized: "Continue with my trial"), isEnabled: !store.isProcessing) { dismiss() }
                if store.package(for: .lifetime) != nil { Button(String(localized: "Get Lifetime Access")) { confirmsLifetimeDuringTrial = true } }
                Button(String(localized: "Manage subscription")) { store.openSubscriptionManagement() }
            } else {
                PaywallCTAButton(title: PaywallModel.cta(plan: selection, eligibility: store.trialEligibility(for: selection), price: store.price(for: selection)), isEnabled: actionEnabled) { primaryAction() }
                PaywallReassuranceCaption(text: PaywallModel.billing(plan: selection, eligibility: store.trialEligibility(for: selection), price: store.price(for: selection)))
            }
            Button(String(localized: "Restore Purchases")) { Task { await store.restorePurchases(); if store.paidEntitlementActive { onEntitlementConfirmed?(); dismiss() } } }.disabled(store.isProcessing)
        }
    }

    private var actionEnabled: Bool {
        !store.isProcessing && store.package(for: selection) != nil && (selection == .lifetime || store.trialEligibility(for: selection) != .loading)
    }
    private func primaryAction() {
        if selection == .lifetime, store.isAppleTrialActive { confirmsLifetimeDuringTrial = true }
        else { purchase(selection) }
    }
    private func purchase(_ plan: StorePlan) { Task { await store.purchase(plan); if store.paidEntitlementActive { onEntitlementConfirmed?(); dismiss() } } }

    private var offerCodeCard: some View {
        Button { showsOfferCodeRedemption = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "ticket.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(BMColor.deepSage)
                    .frame(width: 38, height: 38)
                    .background(BMColor.deepSage.opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(localized: "Have an offer code?"))
                        .font(.bmBodyMedium(14))
                        .foregroundStyle(BMColor.textPrimary)
                    Text(String(localized: "Redeem securely with the App Store"))
                        .font(.bmBody(12))
                        .foregroundStyle(BMColor.textSecondary)
                }
                Spacer()
                Text(String(localized: "Redeem"))
                    .font(.bmBodyMedium(13))
                    .foregroundStyle(BMColor.deepSage)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BMColor.textSecondary)
            }
            .padding(14)
            .background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.control))
            .overlay {
                RoundedRectangle(cornerRadius: BMRadius.control)
                    .stroke(BMColor.deepSage.opacity(0.18), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(String(localized: "Opens Apple’s secure offer code redemption sheet"))
    }

    private var policyLinks: some View {
        HStack(spacing: 20) {
            Link(String(localized: "Privacy Policy"), destination: URL(string: "https://babymeter.superapp.now/privacy")!)
            Link(String(localized: "Terms of Use"), destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
        }.font(.bmBody(12)).foregroundStyle(BMColor.textSecondary)
    }
}
