import SwiftUI

/// One page in the settings sidebar: its symbol and name, filled in brand blue with
/// white text when selected.
struct SettingsSidebarRow: View {
    let tab: SettingsTab
    let isSelected: Bool
    let select: () -> Void

    private static let blue = Color(nsColor: BrandColor.blue)

    var body: some View {
        Button(action: select) {
            HStack(spacing: 10) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 13))
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    .frame(width: 20)
                Text(tab.title)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Self.blue.opacity(isSelected ? 1 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
