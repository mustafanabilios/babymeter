import SwiftUI

struct PaywallStepView: View {
    let onFinish: (_ startTrial: Bool) -> Void

    var body: some View {
        PaywallView(
            isMandatory: true,
            sourceEvent: "paywall_shown_after_onboarding",
            onEntitlementConfirmed: { onFinish(false) }
        )
    }
}
