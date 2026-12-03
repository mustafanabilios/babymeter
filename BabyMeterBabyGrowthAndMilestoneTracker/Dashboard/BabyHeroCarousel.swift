import SwiftUI
import PhotosUI
import SwiftData

/// Centered hero portrait with the baby's age badge. Swipe left/right to move between babies.
struct BabyHeroCarousel: View {
    var babies: [Baby]
    var activeBaby: Baby
    var onSelectBaby: (Baby) -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var pickerItem: PhotosPickerItem?
    @State private var photoTargetID: UUID?
    @State private var showPhotoPicker = false

    private var selection: Binding<UUID> {
        Binding(
            get: { activeBaby.id },
            set: { newID in
                guard newID != activeBaby.id,
                      let match = babies.first(where: { $0.id == newID }) else { return }
                onSelectBaby(match)
            }
        )
    }

    var body: some View {
        VStack(spacing: 12) {
            TabView(selection: selection) {
                ForEach(babies) { baby in
                    heroCircle(for: baby)
                        .padding(.bottom, 8)
                        .tag(baby.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 212)
            if babies.count > 1 {
                pageDots
            }
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            Task { await applyPickedPhoto(item) }
        }
    }

    private func heroCircle(for baby: Baby) -> some View {
        Button {
            photoTargetID = baby.id
            showPhotoPicker = true
        } label: {
            portrait(for: baby)
                .overlay(alignment: .bottomTrailing) { ageBadge(for: baby) }
                .overlay(alignment: .bottomLeading) { cameraBadge(for: baby) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Change \(baby.name)'s photo")
    }

    private func portrait(for baby: Baby) -> some View {
        ZStack {
            Circle()
                .fill(baby.theme.gradient)
                .frame(width: 184, height: 184)
                .shadow(color: baby.theme.accentColor.opacity(0.28), radius: 18, y: 10)
            if let data = baby.avatarImageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 172, height: 172)
                    .clipShape(Circle())
            } else {
                Image(systemName: baby.placeholderSymbolName)
                    .font(.system(size: 76))
                    .foregroundStyle(.white.opacity(0.95))
            }
        }
    }

    private func ageBadge(for baby: Baby) -> some View {
        let parts = baby.ageBadgeParts
        return VStack(spacing: -2) {
            Text("\(parts.months)")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(BMColor.textPrimary)
            Text(parts.months == 1 ? "month" : "months")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(BMColor.textSecondary)
            Text("\(parts.days) day\(parts.days == 1 ? "" : "s")")
                .font(.system(size: 9))
                .foregroundStyle(BMColor.textSecondary.opacity(0.9))
        }
        .frame(width: 72, height: 72)
        .background(Circle().fill(BMColor.cardBackground))
        .overlay(Circle().strokeBorder(baby.theme.accentColor.opacity(0.25), lineWidth: 1))
        .shadow(color: .black.opacity(0.10), radius: 8, y: 4)
        .offset(x: 6, y: -2)
    }

    private func cameraBadge(for baby: Baby) -> some View {
        Image(systemName: "camera.fill")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(baby.theme.accentColor)
            .frame(width: 34, height: 34)
            .background(Circle().fill(BMColor.cardBackground))
            .shadow(color: .black.opacity(0.10), radius: 6, y: 3)
            .offset(x: 2, y: -6)
    }

    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(babies) { baby in
                let isActive = baby.id == activeBaby.id
                Capsule()
                    .fill(isActive ? activeBaby.theme.accentColor : BMColor.textSecondary.opacity(0.25))
                    .frame(width: isActive ? 20 : 6, height: 6)
            }
        }
        .animation(.snappy(duration: 0.3), value: activeBaby.id)
        .accessibilityHidden(true)
    }

    private func applyPickedPhoto(_ item: PhotosPickerItem?) async {
        guard let item,
              let targetID = photoTargetID,
              let target = babies.first(where: { $0.id == targetID }),
              let data = try? await item.loadTransferable(type: Data.self) else { return }
        target.avatarImageData = data
        try? modelContext.save()
        pickerItem = nil
    }
}
