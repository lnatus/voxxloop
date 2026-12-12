import KeyboardShortcuts
import SwiftUI

/// The menu bar menu. Its planned final structure is in docs/UI.md.
struct MenuContent: View {
    let controller: DictationController
    let permissions: PermissionMonitor
    let hotkey: HotkeyMonitor
    let modeResolver: FrontmostAppModeResolver
    let history: DictationHistory
    let updater: AppUpdater
    let showOnboarding: () -> Void

    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Text(statusText)

        if controller.transcriberStatus == .loading {
            Text("The first start optimizes the model for this Mac and can take a few minutes.")
        }

        if controller.transcriberStatus == .ready {
            Button(controller.state == .recording ? "Stop Dictation" : "Start Dictation") {
                Task { await controller.toggle() }
            }
            .globalKeyboardShortcut(.dictation)
            .disabled(
                !controller.state.isFinished && controller.state != .recording)
            if controller.state.isFinished {
                Button("Write from Instruction") {
                    Task { await controller.start(writing: true) }
                }
                .globalKeyboardShortcut(.write)
                Button("Insert Last Dictation") {
                    Task { await controller.insertLast() }
                }
                .globalKeyboardShortcut(.insertLast)
                .disabled(controller.lastText == nil)
            }
        }

        if controller.transcriberStatus == .ready {
            modePicker
        }

        if !history.entries.isEmpty {
            Divider()
            Menu("Recent") {
                ForEach(history.entries.prefix(5)) { entry in
                    Button(Self.preview(of: entry.text)) {
                        ClipboardFallback.leave(entry.text, on: .general)
                    }
                }
            }
        }

        if !permissions.isAccessibilityGranted {
            Divider()
            Text("Accessibility access is needed to insert text.")
            Button("Allow Accessibility Access…") {
                AccessibilityPermission.request()
                permissions.startMonitoring()
            }
        }

        Divider()
        Button("Settings…") {
            // A menu bar app is not active, so its windows would open behind others.
            NSApplication.shared.activate()
            openSettings()
        }
        .keyboardShortcut(",")
        Button("Setup Guide…", action: showOnboarding)
        Button("About voxxloop") {
            NSApplication.shared.activate()
            NSApplication.shared.orderFrontStandardAboutPanel(nil)
        }
        if updater.isAvailable {
            Button("Check for Updates…", action: updater.checkForUpdates)
                .disabled(!updater.canCheckForUpdates)
        }
        Button("Quit voxxloop") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    /// The mode for the next dictation: automatic (the frontmost app's mode) or one
    /// chosen here.
    private var modePicker: some View {
        @Bindable var modeResolver = modeResolver
        return Picker("Mode", selection: $modeResolver.overrideID) {
            Text("Automatic (\(modeResolver.automaticMode().name))").tag(Mode.ID?.none)
            Divider()
            ForEach(modeResolver.store.modes) { mode in
                Text(mode.name).tag(Mode.ID?.some(mode.id))
            }
        }
    }

    /// The start of a dictation on one line, for the Recent menu.
    static func preview(of text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        return line.count > 50 ? line.prefix(50) + "…" : line
    }

    private var statusText: String {
        guard controller.transcriberStatus == .ready else {
            return controller.transcriberStatus.localizedDescription
        }

        switch controller.state {
        case .idle, .cancelled:
            if let shortcut = hotkey.shortcutDescription {
                return String(localized: "Ready · Press \(shortcut) to dictate")
            }
            return String(localized: "No dictation shortcut is set. Choose one in Settings.")
        case .recording:
            return String(localized: "Recording…")
        case .transcribing:
            return String(localized: "Transcribing…")
        case .polishing:
            return String(localized: "Cleaning up…")
        case .writing:
            return String(localized: "Writing…")
        case .inserting:
            return String(localized: "Inserting…")
        case .failed(let message):
            return message
        }
    }
}
