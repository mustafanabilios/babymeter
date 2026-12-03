import SwiftUI

/// A grid of joyful 5-color gradient swatches for picking a baby's own theme.
struct ThemePickerGrid: View {
    @Binding var selectedThemeID: String

    private var selectedTheme: BabyTheme { BabyTheme.theme(for: selectedThemeID) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 14)], spacing: 14) {
                ForEach(BabyTheme.all) { theme in
                    swatch(for: theme)
                }
            }
            Text(selectedTheme.name)
                .font(.bmBody(13))
                .foregroundStyle(BMColor.textSecondary)
        }
        .padding(.vertical, 4)
    }

    private func swatch(for theme: BabyTheme) -> some View {
        let isSelected = theme.id == selectedThemeID
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selectedThemeID = theme.id
            }
        } label: {
            ZStack {
                Circle()
                    .fill(theme.gradient)
                    .frame(width: 48, height: 48)
                Circle()
                    .strokeBorder(BMColor.textSecondary.opacity(0.15), lineWidth: 1)
                    .frame(width: 48, height: 48)
                if isSelected {
                    Circle()
                        .strokeBorder(.white, lineWidth: 3)
                        .frame(width: 48, height: 48)
                        .shadow(color: theme.accentColor.opacity(0.5), radius: 4)
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .scaleEffect(isSelected ? 1.08 : 1.0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
