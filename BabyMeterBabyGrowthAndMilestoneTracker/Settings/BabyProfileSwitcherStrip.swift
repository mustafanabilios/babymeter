import SwiftUI

/// A horizontal strip of baby avatars shown above the profile form in Settings,
/// letting a parent switch which baby's data is being viewed/edited, or add another.
struct BabyProfileSwitcherStrip: View {
    var babies: [Baby]
    var selectedBaby: Baby
    var onSelectBaby: (Baby) -> Void
    var onAddBaby: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 18) {
                ForEach(babies) { candidate in
                    BabyAvatarChip(
                        baby: candidate,
                        isSelected: candidate.id == selectedBaby.id,
                        action: { onSelectBaby(candidate) }
                    )
                }
                addBabyChip
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .background(BMColor.cardBackground)
    }

    private var addBabyChip: some View {
        Button(action: onAddBaby) {
            VStack(spacing: 6) {
                Circle()
                    .strokeBorder(BMColor.textSecondary.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                    .frame(width: 56, height: 56)
                    .overlay {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(BMColor.coral)
                    }
                Text("Add")
                    .font(.bmBody(12))
                    .foregroundStyle(BMColor.textSecondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add another baby")
    }
}

private struct BabyAvatarChip: View {
    let baby: Baby
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                avatar
                Text(baby.name)
                    .font(isSelected ? .bmBodyMedium(12) : .bmBody(12))
                    .foregroundStyle(isSelected ? BMColor.textPrimary : BMColor.textSecondary)
                    .lineLimit(1)
                    .frame(width: 64)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(baby.name)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    @ViewBuilder
    private var avatar: some View {
        ZStack {
            Circle()
                .fill(baby.theme.gradient)
                .frame(width: 56, height: 56)
            if let data = baby.avatarImageData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(Circle())
            } else {
                Image(systemName: baby.sex == "male" ? "figure.child" : "figure.child.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(.white)
            }
        }
        .overlay {
            Circle()
                .strokeBorder(isSelected ? baby.theme.accentColor : Color.clear, lineWidth: 3)
                .frame(width: 62, height: 62)
        }
    }
}
