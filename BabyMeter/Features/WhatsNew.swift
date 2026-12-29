import SwiftUI

// MARK: - The notes for this version

/// What changed in this version, shown once after an update.
/// Each release routine rewrites `current`: one row per real feature, and small fixes folded into
/// a single "polishing" row.
struct ReleaseNotes {
    struct Item: Identifiable {
        let id = UUID()
        let symbol: String
        let tint: Color
        let title: LText
        let detail: LText
    }

    let version: String
    let items: [Item]

    static let current = ReleaseNotes(version: "2.2.2", items: [
        Item(symbol: "arrow.triangle.2.circlepath.icloud", tint: Palette.sage,
             title: LText("Family news, sooner", "جديد العائلة يصلك أسرع"),
             detail: LText("Photos keep sending after you leave the app, and iCloud alerts you even when BabyMeter is closed. Family & settings can check the sync.",
                           "الصور تكمل إرسالها بعد خروجك، ويصلك تنبيه من iCloud حتى والتطبيق مغلق. وفي العائلة والإعدادات فحص للمزامنة.")),
        Item(symbol: "ticket", tint: Palette.clay,
             title: LText("Codes open Plus right away", "الرمز يفعّل بلس فورًا"),
             detail: LText("Redeem a code and Plus is on at once. If yours didn't work before, it's active now.",
                           "استخدم الرمز ويتفعّل بلس في الحال. وإن لم يعمل رمزك من قبل، فهو مفعّل الآن.")),
    ] + (["2.2", "2.2.1"].contains(UserDefaults.standard.string(forKey: seenKey) ?? "") ? [] : featuresOf22) + [
        Item(symbol: "sparkles", tint: Palette.lilac,
             title: LText("Polishing up the app", "لمسات على التطبيق"),
             detail: LText("Small fixes and touches for the perfect experience.", "إصلاحات ولمسات صغيرة لتجربة مثالية.")),
    ])

    /// 2.2 was only out for a few days: people who skipped it still see what it brought.
    private static let featuresOf22 = [
        Item(symbol: "film.stack", tint: Palette.clay,
             title: LText("Your baby's film", "فيديو طفلك"),
             detail: LText("Your photos and videos become a short film with music. Four templates, your own words, in Memories.",
                           "صوركم وفيديوهاتكم تصبح فيلمًا قصيرًا مع موسيقى. أربعة قوالب وكلماتكم أنتم، في الذكريات.")),
        Item(symbol: "bell.badge", tint: Palette.butter,
             title: LText("Family updates", "جديد العائلة"),
             detail: LText("A notification with the photo when someone adds something, a number on the app's icon, and a bell on Today with everything you haven't seen.",
                           "إشعار مع الصورة عندما يضيف أحد شيئًا، ورقم على أيقونة التطبيق، وجرس في صفحة اليوم فيه كل ما لم تشاهده بعد.")),
        Item(symbol: "hare", tint: Palette.sage,
             title: LText("Lighter and smoother", "أخف وأسلس"),
             detail: LText("Pages open at once and scrolling follows your finger, even with hundreds of photos.",
                           "الصفحات تفتح فورًا والتمرير يتبع إصبعك، حتى مع مئات الصور.")),
    ]

    private static let seenKey = "whatsNew.seenVersion"

    /// Shown once per version to people who updated. New installs skip it: everything is new to them.
    @MainActor
    static func shouldShow(hasOnboarded: Bool) -> Bool {
        guard !ScreenshotMode.isActive else { return false }
        let defaults = UserDefaults.standard
        let seen = defaults.string(forKey: seenKey)
        if !hasOnboarded {
            defaults.set(current.version, forKey: seenKey)
            return false
        }
        return seen != current.version
    }

    static func markSeen() { UserDefaults.standard.set(current.version, forKey: seenKey) }
}

// MARK: - The sheet

struct WhatsNewView: View {
    var notes = ReleaseNotes.current
    @Environment(\.dismiss) private var dismiss
    @State private var shown = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(tr("What's new", "ما الجديد"))
                            .font(.serifSize(36, weight: .bold))
                            .foregroundStyle(Palette.ink)
                        Text(tr("Version \(notes.version)", "الإصدار \(notes.version)"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.clay)
                    }
                    .padding(.top, 34)

                    ForEach(Array(notes.items.enumerated()), id: \.element.id) { i, item in
                        HStack(alignment: .top, spacing: 16) {
                            Image(systemName: item.symbol)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(item.tint)
                                .frame(width: 48, height: 48)
                                .background(item.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title.text)
                                    .font(.headline)
                                    .foregroundStyle(Palette.ink)
                                Text(item.detail.text)
                                    .font(.subheadline)
                                    .foregroundStyle(Palette.inkSoft)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .opacity(shown ? 1 : 0)
                        .offset(y: shown ? 0 : 14)
                        .animation(.spring(response: 0.55, dampingFraction: 0.85).delay(0.12 + Double(i) * 0.08), value: shown)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 20)
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            Button(tr("Continue", "متابعة")) {
                Haptics.tap()
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 28)
            .padding(.bottom, 18)
            .frame(maxWidth: 560)
        }
        .background(PaperBackground())
        .onAppear { shown = true }
        .onDisappear { ReleaseNotes.markSeen() }
        .presentationDragIndicator(.visible)
    }
}
