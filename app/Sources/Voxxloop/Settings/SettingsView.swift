import SwiftUI

/// The settings window: a sidebar with the brand header and the pages, and the selected
/// page on the right, as planned in docs/UI.md.
struct SettingsView: View {
    let hotkey: HotkeyMonitor
    let controller: DictationController
    let general: GeneralSettings
    let loginItem: LoginItem
    let microphone: MicrophoneSettings
    let speechModels: SpeechModelSettings
    let sounds: DictationSounds
    let updater: AppUpdater
    let modes: ModeStore
    let vocabulary: VocabularyStore
    let cleanup: CleanupSettings
    let apiKeys: any APIKeyStore
    let polisher: ClaudePolisher
    let context: ContextSettings
    let history: DictationHistory

    @State private var tab: SettingsTab = .general

    /// The height of the page title, which sits level with the window buttons.
    private static let titleHeight: CGFloat = 52

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(
                selection: $tab, status: controller.transcriberStatus, modelName: speechModels.selected.name)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                Text(tab.title)
                    .font(.title2.weight(.semibold))
                    .padding(.horizontal, 28)
                    .frame(height: Self.titleHeight, alignment: .bottom)
                page
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .ignoresSafeArea(edges: .top)
        .frame(height: SettingsPage.height + Self.titleHeight)
        .tint(Color(nsColor: BrandColor.blue))
        .background(SettingsWindowChrome())
    }

    @ViewBuilder private var page: some View {
        switch tab {
        case .general:
            GeneralSettingsTab(
                hotkey: hotkey, general: general, loginItem: loginItem, microphone: microphone, sounds: sounds,
                updater: updater)
        case .modes:
            ModesSettingsTab(store: modes)
        case .vocabulary:
            VocabularySettingsTab(store: vocabulary)
        case .claude:
            ClaudeSettingsTab(cleanup: cleanup, apiKeys: apiKeys, polisher: polisher, context: context)
        case .speechModel:
            SpeechModelSettingsTab(models: speechModels, controller: controller)
        case .history:
            HistorySettingsTab(history: history)
        }
    }
}
