import AppKit
import Observation

/// Owns the long-lived objects and starts them once the app has launched.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let cleanup = CleanupSettings()
    let contextSettings = ContextSettings()
    let microphone = MicrophoneSettings()
    let speechModels = SpeechModelSettings()
    let sounds = DictationSounds()
    let updater = AppUpdater()
    let general = GeneralSettings()
    let modes = ModeStore()
    let vocabulary = VocabularyStore()
    let history = DictationHistory()
    let loginItem = LoginItem()
    let apiKeys = KeychainAPIKeyStore()
    let polisher: ClaudePolisher
    let modeResolver: FrontmostAppModeResolver
    let controller: DictationController
    private var onboarding: OnboardingWindow?
    let permissions = PermissionMonitor()
    let hotkey = HotkeyMonitor()
    lazy var menuBarPulse = MenuBarPulse(levelMeter: controller.levelMeter)
    private let cancelKey = CancelKeyMonitor()
    private var overlay: OverlayPresenter?

    override init() {
        polisher = ClaudePolisher(keyStore: apiKeys, settings: cleanup)
        modeResolver = FrontmostAppModeResolver(store: modes)
        controller = DictationController.live(
            polisher: polisher,
            modeResolver: modeResolver,
            settings: { [general, vocabulary, contextSettings, microphone, speechModels] in
                DictationSettings(
                    language: general.language, vocabulary: vocabulary.vocabulary, context: contextSettings.options,
                    microphone: microphone.preferredUID, speechModel: speechModels.selectedID)
            }
        )
        super.init()
        controller.onInserted = { [history] dictation in history.record(dictation) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !TestEnvironment.isActive else { return }

        hotkey.start(isRecording: { [controller] in controller.state == .recording }) { [controller] action in
            // Not awaited, so later key presses still arrive while a dictation runs.
            Task {
                switch action {
                case .start: await controller.start()
                case .startWriting: await controller.start(writing: true)
                case .insertLast: await controller.insertLast()
                case .stop: await controller.stop()
                case .endHold: await controller.endHold()
                case .discard: await controller.discard()
                }
            }
        }
        permissions.startMonitoring()
        modeResolver.startObservingFrontmostApp()
        microphone.startObservingDevices()
        updater.start()
        observeState()

        let overlay = OverlayPresenter(controller: controller)
        overlay.start()
        self.overlay = overlay

        if !general.hasCompletedOnboarding {
            showOnboarding()
        }

        Task { [controller, speechModels] in
            await controller.prepare()
            speechModels.refresh()
        }
    }

    /// Escape cancels only while there is something to cancel, and the menu bar loop
    /// pulses only while a dictation runs.
    private func observeState() {
        withObservationTracking {
            sounds.follow(controller.state, microphoneLive: controller.isMicrophoneLive)
            switch controller.state {
            case .recording:
                cancelKey.activate { [controller] in await controller.cancel() }
                menuBarPulse.run(followsVoice: true)
            case .transcribing, .polishing, .writing:
                cancelKey.activate { [controller] in await controller.cancel() }
                menuBarPulse.run(followsVoice: false)
            case .inserting:
                cancelKey.deactivate()
            case .idle, .cancelled, .failed:
                cancelKey.deactivate()
                menuBarPulse.stop()
            }
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeState() }
        }
    }

    /// The first-launch guide; also opened from the menu.
    func showOnboarding() {
        if onboarding == nil {
            onboarding = OnboardingWindow(
                makeView: { [unowned self] finish in
                    OnboardingView(
                        controller: controller, permissions: permissions, hotkey: hotkey, cleanup: cleanup,
                        apiKeys: apiKeys, polisher: polisher, loginItem: loginItem, onFinish: finish)
                },
                onFinish: { [general] in general.hasCompletedOnboarding = true }
            )
        }
        onboarding?.show()
    }
}
