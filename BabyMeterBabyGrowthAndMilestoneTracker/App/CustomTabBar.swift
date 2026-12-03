import SwiftUI

struct CustomTabBar: View {
    @Binding var selectedTab: MainTab
    @Binding var isAddMenuPresented: Bool
    let tint: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                tabButton(.home, symbol: "house.fill")
                tabButton(.timeline, symbol: "clock.fill")
                tabButton(.family, symbol: "person.2.fill")
            }
            .padding(6)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().stroke(BMColor.cardBackground.opacity(0.7), lineWidth: 1))

            Button {
                isAddMenuPresented = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(tint, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add")
            .accessibilityHint("Opens options to add a moment, check-in, diary entry, or milestone")
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
    }

    private func tabButton(_ tab: MainTab, symbol: String) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.82)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: dynamicTypeSize.isAccessibilitySize ? 1 : 3) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                if !dynamicTypeSize.isAccessibilitySize {
                    Text(tab.rawValue)
                        .font(.caption2.weight(isSelected ? .semibold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
            }
            .foregroundStyle(isSelected ? tint : BMColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 7)
            .background(isSelected ? tint.opacity(0.14) : .clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.rawValue)
        .accessibilityValue(isSelected ? "Selected" : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct AddActionMenu: View {
    let tint: Color
    let onAddMoment: () -> Void
    let onAddDailyCheckIn: () -> Void
    let onAddDiaryEntry: () -> Void
    let onAddMilestone: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                action("Add Moment", symbol: "sparkles", action: onAddMoment)
                action("Add Daily Check-in", symbol: "heart.text.clipboard", action: onAddDailyCheckIn)
                action("Add Diary Entry", symbol: "book.closed.fill", action: onAddDiaryEntry)
                action("Add Milestone", symbol: "flag.fill", action: onAddMilestone)
            }
            .padding(18)
            .navigationTitle("Add")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.height(390)])
        .presentationDragIndicator(.visible)
        .presentationBackground(BMColor.background)
    }

    private func action(_ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 42, height: 42)
                    .background(tint.opacity(0.12), in: Circle())
                Text(title)
                    .font(.bmBodyMedium(16))
                    .foregroundStyle(BMColor.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BMColor.textSecondary)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint("Opens the existing form")
    }
}
