import SwiftUI

/// One row in the paywall's feature list: an icon chip plus a title/subtitle pair.
struct PaywallFeature {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String
}

/// The five premium features, grounded in the app's actual modules — reused by every
/// paywall surface so the pitch stays consistent everywhere it's shown.
enum PaywallContent {
    static let features: [PaywallFeature] = [
        PaywallFeature(icon: "figure.play", tint: BMColor.coral, title: String(localized: "Activities"), subtitle: String(localized: "Play ideas for every stage")),
        PaywallFeature(icon: "photo.on.rectangle.angled", tint: BMColor.sage, title: String(localized: "Memories"), subtitle: String(localized: "Keep the moments you love")),
        PaywallFeature(icon: "lightbulb.fill", tint: BMColor.sunshine, title: String(localized: "Parent Tips"), subtitle: String(localized: "Gentle, timely everyday support")),
        PaywallFeature(icon: "book.closed.fill", tint: BMColor.lavender, title: String(localized: "Baby Diary"), subtitle: String(localized: "Notes and photos, kept privately"))
    ]
}

/// Warm illustrated hero — an SF Symbol "portrait" in a soft gradient blob with
/// leaf & sparkle accents, standing in for a photo without needing one.
struct PaywallHeroIllustration: View {
    var height: CGFloat = 168

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(backgroundGradient)
            Image(systemName: "leaf.fill")
                .font(.system(size: 28))
                .foregroundStyle(BMColor.sage.opacity(0.45))
                .rotationEffect(.degrees(16))
                .offset(x: 108, y: -46)
            Image(systemName: "sparkles")
                .font(.system(size: 16))
                .foregroundStyle(BMColor.sunshine.opacity(0.8))
                .offset(x: 128, y: -66)
            babyBadge
        }
        .frame(height: height)
    }

    private var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [BMColor.sunshine.opacity(0.30), BMColor.coral.opacity(0.16)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    private var babyBadge: some View {
        Circle()
            .fill(BMColor.heroGradient)
            .frame(width: 104, height: 104)
            .overlay(
                Image(systemName: "face.smiling.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.white)
            )
            .shadow(color: BMColor.coral.opacity(0.28), radius: 16, y: 8)
    }
}

/// The bordered card listing every premium feature as an icon-chip row.
struct PaywallFeatureCard: View {
    let features: [PaywallFeature]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(features.enumerated()), id: \.offset) { index, feature in
                PaywallFeatureRow(feature: feature)
                if index < features.count - 1 {
                    Divider().padding(.leading, 58)
                }
            }
        }
        .padding(.vertical, 6)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }
}

private struct PaywallFeatureRow: View {
    let feature: PaywallFeature

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(feature.tint.opacity(0.16))
                    .frame(width: 40, height: 40)
                Image(systemName: feature.icon)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(feature.tint)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(feature.title).font(.bmBodyMedium(15)).foregroundStyle(BMColor.textPrimary)
                Text(feature.subtitle).font(.bmBody(13)).foregroundStyle(BMColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

/// Reassuring "made with love" strip that sits above the CTA on every paywall.
struct PaywallLoveBanner: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "heart.fill").foregroundStyle(BMColor.sage)
            Text(String(localized: "Small moments today become memories you’ll always have."))
                .font(.bmBody(13))
                .foregroundStyle(BMColor.textSecondary)
            Spacer(minLength: 0)
            Image(systemName: "leaf.fill").foregroundStyle(BMColor.sage.opacity(0.45))
        }
        .padding(14)
        .background(BMColor.sage.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
    }
}

/// The deep-sage "Unlock Lifetime Access" pill — text centered, bag icon pinned trailing.
struct PaywallCTAButton: View {
    let title: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title)
                    .font(.bmBodyMedium(17))
                    .frame(maxWidth: .infinity)
                HStack {
                    Spacer()
                    Image(systemName: "bag.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(8)
                        .background(Color.white.opacity(0.18))
                        .clipShape(Circle())
                }
            }
            .foregroundStyle(.white)
            .padding(.vertical, 16)
            .padding(.horizontal, 6)
            .background(isEnabled ? BMColor.deepSage : Color.gray.opacity(0.4))
            .clipShape(Capsule())
        }
        .disabled(!isEnabled)
    }
}

/// A small reassurance line under the CTA, e.g. "One-time payment · Yours forever".
struct PaywallReassuranceCaption: View {
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 12))
                .foregroundStyle(BMColor.sage)
            Text(text)
                .font(.bmBody(12))
                .foregroundStyle(BMColor.textSecondary)
        }
    }
}

/// Outlined capsule used for the softer "Start trial instead" alternative action.
struct PaywallOutlinePillButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.bmBodyMedium(15))
                .foregroundStyle(BMColor.deepSage)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(BMColor.cardBackground)
                .overlay(Capsule().strokeBorder(BMColor.deepSage.opacity(0.3), lineWidth: 1))
                .clipShape(Capsule())
        }
    }
}
