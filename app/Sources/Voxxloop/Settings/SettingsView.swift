import SwiftUI

/// The settings window: toolbar tabs as planned in docs/UI.md.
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

    var body: some View {
        TabView {
            GeneralSettingsTab(
                hotkey: hotkey, general: general, loginItem: loginItem, microphone: microphone, sounds: sounds,
                updater: updater
            )
            .tabItem { Label("General", systemImage: "gearshape") }
            ModesSettingsTab(store: modes)
                .tabItem { Label("Modes", systemImage: "rectangle.stack") }
            VocabularySettingsTab(store: vocabulary)
                .tabItem { Label("Vocabulary", systemImage: "character.book.closed") }
            ClaudeSettingsTab(cleanup: cleanup, apiKeys: apiKeys, polisher: polisher, context: context)
                .tabItem { Label("Claude", systemImage: "text.badge.checkmark") }
            SpeechModelSettingsTab(models: speechModels, controller: controller)
                .tabItem { Label("Speech Model", systemImage: "waveform") }
            HistorySettingsTab(history: history)
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
        }
    }
}
