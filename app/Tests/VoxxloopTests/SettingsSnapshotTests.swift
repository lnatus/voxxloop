import AppKit
import SwiftUI
import Testing

@testable import Voxxloop

/// Renders each settings tab off-screen to PNG files for a visual check, in light and
/// dark mode. Runs only with `make snapshots`, which sets SNAPSHOT_DIR.
@MainActor
struct SettingsSnapshotTests {
    private nonisolated static let directory = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"]

    private enum Tab: String, CaseIterable {
        case window, general, modes, emailMode, agentMode, vocabulary, claude, speechModel, history
    }

    @Test(.enabled(if: directory != nil), arguments: [NSAppearance.Name.aqua, .darkAqua])
    func rendersSettings(_ appearance: NSAppearance.Name) async throws {
        let directory = try #require(Self.directory)
        let controller = DictationController(
            recorder: FakeAudioRecorder(),
            transcriber: FakeTranscriber(),
            inserter: FakeTextInserter(),
            modeResolver: FakeModeResolver(),
            polisher: FakePolisher(availability: .disabled),
            contextCapture: FakeContextCapture()
        )
        await controller.prepare()
        let defaults = UserDefaults(suiteName: "SettingsSnapshotTests") ?? .standard

        for tab in Tab.allCases {
            let view: AnyView
            switch tab {
            case .window:
                let history = DictationHistory(defaults: defaults, log: nil)
                view = AnyView(
                    SettingsView(
                        hotkey: HotkeyMonitor(), controller: controller, general: GeneralSettings(defaults: defaults),
                        loginItem: LoginItem(), microphone: MicrophoneSettings(defaults: defaults),
                        speechModels: SpeechModelSettings(defaults: defaults, storageDirectory: URL.temporaryDirectory),
                        sounds: DictationSounds(defaults: defaults), updater: AppUpdater(),
                        modes: ModeStore(file: nil), vocabulary: VocabularyStore(file: nil),
                        cleanup: CleanupSettings(defaults: defaults), apiKeys: FakeAPIKeyStore(),
                        polisher: ClaudePolisher(keyStore: FakeAPIKeyStore(), settings: CleanupSettings()),
                        context: ContextSettings(defaults: defaults), history: history))
            case .general:
                view = AnyView(
                    GeneralSettingsTab(
                        hotkey: HotkeyMonitor(), general: GeneralSettings(defaults: defaults),
                        loginItem: LoginItem(), microphone: MicrophoneSettings(defaults: defaults),
                        sounds: DictationSounds(defaults: defaults), updater: AppUpdater()))
            case .modes:
                view = AnyView(ModesSettingsTab(store: ModeStore(file: nil)))
            case .emailMode:
                view = AnyView(ModeDetailView(mode: .constant(.email)).frame(width: 480, height: 1300))
            case .agentMode:
                view = AnyView(ModeDetailView(mode: .constant(.agentPrompt)).frame(width: 480, height: 700))
            case .vocabulary:
                let store = VocabularyStore(file: nil)
                store.vocabulary.replacements = [Replacement(spoken: "voks loop", written: "voxxloop")]
                view = AnyView(VocabularySettingsTab(store: store))
            case .claude:
                view = AnyView(
                    ClaudeSettingsTab(
                        cleanup: CleanupSettings(defaults: defaults), apiKeys: FakeAPIKeyStore(),
                        polisher: ClaudePolisher(keyStore: FakeAPIKeyStore(), settings: CleanupSettings()),
                        context: ContextSettings(defaults: defaults)))
            case .speechModel:
                let models = SpeechModelSettings(defaults: defaults, storageDirectory: URL.temporaryDirectory)
                view = AnyView(SpeechModelSettingsTab(models: models, controller: controller))
            case .history:
                let history = DictationHistory(defaults: defaults, log: nil)
                history.isEnabled = true
                history.record(
                    InsertedDictation(
                        text: "Bitte schick mir die Unterlagen bis Freitag, dann schaue ich sie mir am Wochenende an.",
                        transcript:
                            "äh bitte schick mir die unterlagen bis freitag dann schau ich sie mir am wochenende an",
                        modeID: "email", modeName: "Email"))
                history.record(
                    InsertedDictation(
                        text: "The build fails because the signing identity is missing on the CI runner.",
                        modeID: "terminal", modeName: "Terminal"))
                view = AnyView(HistorySettingsTab(history: history))
            }
            try await render(view, appearance: appearance, to: directory, name: "settings-\(tab.rawValue)")
        }
    }

    private func render(_ view: AnyView, appearance: NSAppearance.Name, to directory: String, name: String) async throws
    {
        let hosting = NSHostingView(rootView: view)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 300), styleMask: [.titled], backing: .buffered,
            defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = hosting
        window.setContentSize(hosting.fittingSize)
        hosting.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(600))

        let rep = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        let png = try #require(rep.representation(using: .png, properties: [:]))
        let suffix = appearance == .darkAqua ? "dark" : "light"
        try png.write(to: URL(filePath: directory).appending(path: "\(name)-\(suffix).png"))
    }
}
