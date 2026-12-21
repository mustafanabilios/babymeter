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

    static let current = ReleaseNotes(version: "2.1", items: [
        Item(symbol: "stethoscope", tint: Palette.sky,
             title: LText("Doctor visit", "زيارة الطبيب"),
             detail: LText("Your next check-up, your questions for the doctor, and a one-page report to share or print.",
                           "فحصك القادم، أسئلتك للطبيب، وتقرير من صفحة واحدة تشاركه أو تطبعه.")),
        Item(symbol: "thermometer.medium", tint: Palette.alert,
             title: LText("A sick-day log for both parents", "سجل مرض للوالدين معًا"),
             detail: LText("Temperatures, medicines and symptoms in one place, with who gave what and when. When to call about a fever, by age.",
                           "الحرارة والأدوية والأعراض في مكان واحد، مع من أعطى ماذا ومتى. ومتى تتصل بالطبيب بسبب الحرارة حسب العمر.")),
        Item(symbol: "bell.badge", tint: Palette.butter,
             title: LText("Check-up reminders", "تذكير قبل الفحص"),
             detail: LText("A nudge three days before each check-up to write your questions down.",
                           "تنبيه قبل كل فحص بثلاثة أيام لتكتب أسئلتك.")),
        Item(symbol: "sparkles", tint: Palette.clay,
             title: LText("Polishing up the app", "لمسات على التطبيق"),
             detail: LText("Small fixes and touches for the perfect experience.", "إصلاحات ولمسات صغيرة لتجربة مثالية.")),
    ])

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
