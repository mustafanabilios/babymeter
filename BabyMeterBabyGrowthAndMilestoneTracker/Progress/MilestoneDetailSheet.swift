import SwiftUI
import SwiftData

/// Milestone detail: what it looks like, gentle guidance, and one tap to mark it achieved.
struct MilestoneDetailSheet: View {
    var baby: Baby
    var milestone: Milestone

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var attachments: [MediaAttachment] = []

    private var achievedEvent: MilestoneEvent? {
        baby.milestoneEvents.first { $0.milestoneId == milestone.id }
    }

    /// Grounded sub-signs: the dataset writes multi-part milestones with semicolons.
    private var signs: [String] {
        let parts = milestone.description
            .split(separator: ";")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if parts.count > 1 { return parts }
        return parts + ["Part of \(milestone.domain.displayName.lowercased()) development"]
    }

    private var reviewLabel: String {
        let months = milestone.ageMonths + 3
        if months < 24 { return "about \(Int(months.rounded())) months" }
        return "about \(Int((months / 12).rounded())) years"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    hero
                    agePill
                    titleBlock
                    if !attachments.isEmpty { milestoneMediaCard }
                    signsCard
                    guidanceCard
                }
                .padding(20)
            }
            .background(BMColor.background)
            .safeAreaInset(edge: .bottom) { actionBar }
            .task(id: achievedEvent?.id) {
                attachments = MediaAttachmentCodec.decode(achievedEvent?.mediaAttachmentsData ?? Data())
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.bmBodyMedium(15))
                }
            }
        }
    }

    private var hero: some View {
        ZStack {
            Circle()
                .fill(baby.theme.accentColor.opacity(0.16))
                .frame(width: 148, height: 148)
            Image(systemName: milestone.domain.symbolName)
                .font(.system(size: 54))
                .foregroundStyle(baby.theme.accentColor)
        }
        .overlay(alignment: .topLeading) { sparkle.offset(x: 8, y: 26) }
        .overlay(alignment: .topTrailing) { sparkle.offset(x: -6, y: 46) }
        .padding(.top, 4)
    }

    private var sparkle: some View {
        Image(systemName: "sparkle")
            .font(.system(size: 14))
            .foregroundStyle(BMColor.sunshine)
    }

    private var agePill: some View {
        Text("Typically \(milestone.ageLabel)")
            .font(.bmBodyMedium(12))
            .foregroundStyle(BMColor.textSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Capsule().fill(BMColor.cardBackground))
    }

    private var titleBlock: some View {
        VStack(spacing: 8) {
            Text(milestone.description)
                .font(.bmHeading(24))
                .foregroundStyle(BMColor.textPrimary)
                .multilineTextAlignment(.center)
            Text(milestone.explanation)
                .font(.bmBody(14))
                .foregroundStyle(BMColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var milestoneMediaCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Media")
                .font(.bmBodyMedium(15))
                .foregroundStyle(BMColor.textPrimary)
            BabyMeterMediaDisplay(mediaItems: attachments)
        }
        .padding(16)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private var signsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What it looks like")
                .font(.bmBodyMedium(15))
                .foregroundStyle(BMColor.textPrimary)
            ForEach(signs, id: \.self) { sign in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 15))
                        .foregroundStyle(BMColor.sage)
                    Text(sign)
                        .font(.bmBody(14))
                        .foregroundStyle(BMColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(16)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private var guidanceCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 15))
                .foregroundStyle(BMColor.sunshine)
            VStack(alignment: .leading, spacing: 5) {
                Text("Is this delayed?")
                    .font(.bmBodyMedium(14))
                    .foregroundStyle(BMColor.textPrimary)
                Text("Most babies reach this around \(milestone.ageLabel). If \(baby.name) isn't there by \(reviewLabel), it's worth mentioning at \(baby.possessivePronoun) next checkup — a very normal thing to ask about.")
                    .font(.bmBody(13))
                    .foregroundStyle(BMColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .background(BMColor.sunshine.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    @ViewBuilder
    private var actionBar: some View {
        if let event = achievedEvent {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(BMColor.sage)
                    Text("Achieved on \(event.achievedDate.formatted(date: .abbreviated, time: .omitted))")
                        .font(.bmBodyMedium(15))
                        .foregroundStyle(BMColor.textPrimary)
                }
                Button("Remove this milestone", role: .destructive) { remove(event) }
                    .font(.bmBody(13))
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(.bar)
        } else {
            Button(action: markAchieved) {
                HStack {
                    Text("Mark as Achieved")
                        .font(.bmBodyMedium(16))
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(BMColor.sage))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.bar)
        }
    }

    private func markAchieved() {
        let event = MilestoneEvent(milestoneId: milestone.id)
        baby.milestoneEvents.append(event)
        try? modelContext.save()
        dismiss()
    }

    private func remove(_ event: MilestoneEvent) {
        baby.milestoneEvents.removeAll { $0.id == event.id }
        modelContext.delete(event)
        try? modelContext.save()
        dismiss()
    }
}
