import SwiftUI

/// The left side of the settings window: the brand header and the list of pages, on the
/// sidebar material, reaching up under the transparent title bar.
struct SettingsSidebar: View {
    static let width: CGFloat = 220

    @Binding var selection: SettingsTab
    let status: TranscriberStatus
    let modelName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsBrandHeader(status: status, modelName: modelName)
                .padding(.top, 52)
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            VStack(spacing: 2) {
                ForEach(SettingsTab.allCases) { tab in
                    SettingsSidebarRow(tab: tab, isSelected: selection == tab) { selection = tab }
                }
            }
            .padding(.horizontal, 10)
            Spacer(minLength: 0)
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(SidebarMaterial())
    }
}
