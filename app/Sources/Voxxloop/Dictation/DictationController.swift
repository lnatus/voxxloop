import Foundation
import Observation

/// Runs one dictation at a time through the pipeline:
/// `idle → recording → transcribing → polishing → inserting → idle`, with `cancelled`
/// and `failed` reachable from every active state. The only type that knows the whole
/// pipeline.
@MainActor
@Observable
final class DictationController {
    /// The hard limit for one recording (SPEC section 2).
    static let maxRecordingDuration: Duration = .seconds(600)

    /// Shorter recordings are not transcribed: Whisper tends to invent text for them.
    static let minimumSampleCount = 4_000  // 0.25 s at 16 kHz

    /// How long cleanup may take before the raw transcript is inserted (SPEC section 5).
    static let polishTimeout: Duration = .seconds(4)
    /// How long writing from context, such as a reply, may take (SPEC section 5).
    static let writeTimeout: Duration = .seconds(15)

    private(set) var state: DictationState = .idle {
        didSet {
            if state != .recording { isMicrophoneLive = false }
        }
    }
    /// Whether the microphone delivers audio. Some microphones take half a second to
    /// start, so the state is `.recording` a while before this is true.
    private(set) var isMicrophoneLive = false
    private(set) var transcriberStatus: TranscriberStatus = .notPrepared
    /// The mode of the current or last dictation, chosen when recording starts.
    private(set) var mode: Mode?
    /// A sentence about the last dictation that worked with a compromise, such as
    /// "Cleanup took too long. The text is unedited." Cleared when the next one starts.
    private(set) var notice: String?
    /// Whether the current or last dictation is an instruction to write a text, started
    /// with the write shortcut.
    private(set) var isWritingFromInstruction = false
    /// What the user had selected or copied when the current dictation started, once
    /// read. Never logged or stored.
    private(set) var context: CapturedContext?
    /// The text of the last dictation, for Insert Last Dictation. In memory only.
    private(set) var lastText: String?
    /// Called with every dictation that was inserted or left on the clipboard, for the
    /// history.
    @ObservationIgnored var onInserted: (@MainActor (InsertedDictation) -> Void)?

    /// The microphone loudness while recording, for the overlay.
    var levelMeter: AudioLevelMeter { recorder.levelMeter }

    @ObservationIgnored private let recorder: any AudioRecorder
    @ObservationIgnored private let transcriber: any Transcriber
    @ObservationIgnored private let inserter: any TextInserter
    @ObservationIgnored private let modeResolver: any ModeResolver
    @ObservationIgnored private let polisher: any Polisher
    @ObservationIgnored private let polishTimeout: Duration
    @ObservationIgnored private let contextCapture: any ContextCapture
    @ObservationIgnored private let writeTimeout: Duration
    @ObservationIgnored private var contextTask: Task<CapturedContext, Never>?
    /// The missing API key is mentioned once per launch, not after every dictation.
    @ObservationIgnored private var hasMentionedMissingKey = false
    @ObservationIgnored private let settings: @MainActor () -> DictationSettings
    /// The settings of the current dictation, read when it starts.
    @ObservationIgnored private var active = DictationSettings()
    @ObservationIgnored private let maxRecordingDuration: Duration

    /// Increases with every new dictation and every cancel, so that late results of an
    /// abandoned dictation are dropped.
    @ObservationIgnored private var session = 0
    @ObservationIgnored private var autoStopTask: Task<Void, Never>?
    /// Increases with every model load, so that an earlier one finishing late is ignored.
    @ObservationIgnored private var modelLoad = 0

    init(
        recorder: any AudioRecorder,
        transcriber: any Transcriber,
        inserter: any TextInserter,
        modeResolver: any ModeResolver,
        polisher: any Polisher,
        contextCapture: any ContextCapture,
        settings: @escaping @MainActor () -> DictationSettings = { DictationSettings() },
        maxRecordingDuration: Duration = DictationController.maxRecordingDuration,
        polishTimeout: Duration = DictationController.polishTimeout,
        writeTimeout: Duration = DictationController.writeTimeout
    ) {
        self.recorder = recorder
        self.transcriber = transcriber
        self.inserter = inserter
        self.modeResolver = modeResolver
        self.polisher = polisher
        self.polishTimeout = polishTimeout
        self.contextCapture = contextCapture
        self.writeTimeout = writeTimeout
        self.settings = settings
        self.maxRecordingDuration = maxRecordingDuration
    }

    /// Warms up the microphone and downloads and loads the speech model.
    func prepare() async {
        await recorder.warmUp(device: settings().microphone)
        await recorder.setInterruptionHandler { [weak self] in
            Task { @MainActor in await self?.microphoneLost() }
        }
        await loadSpeechModel()
    }

    /// Loads the speech model chosen in the settings, downloading it first if needed.
    /// Dictation waits until it is ready.
    func loadSpeechModel() async {
        modelLoad += 1
        let current = modelLoad
        let model = settings().speechModel
        transcriberStatus = .loading
        do {
            try await transcriber.prepare(model: model) { [weak self] status in
                Task { @MainActor in
                    guard self?.modelLoad == current else { return }
                    self?.applyProgress(status)
                }
            }
            guard current == modelLoad else { return }
            transcriberStatus = .ready
        } catch {
            guard current == modelLoad else { return }
            transcriberStatus = .failed(Self.message(for: error))
        }
    }

    /// Starts a dictation when none is running, stops the recording when one is.
    /// Ignored while a recording is being transcribed or inserted.
    func toggle() async {
        switch state {
        case .idle, .cancelled, .failed:
            await start()
        case .recording:
            await stop()
        case .transcribing, .polishing, .writing, .inserting:
            break
        }
    }

    /// - Parameter writing: What is said is an instruction to write a text (SPEC
    ///   section 2, Writing from an instruction), not text to be inserted.
    func start(writing: Bool = false) async {
        guard state.isFinished else { return }
        guard transcriberStatus == .ready else {
            state = .failed(Self.message(for: DictationError.modelNotReady))
            return
        }
        // Nothing is recorded that could not be used.
        guard !writing || polisher.availability == .ready else {
            fail(with: DictationError.writingNeedsClaude)
            return
        }

        session += 1
        let current = session
        let start = ContinuousClock.now
        // Woken first, so that a browser reports the page the mode may depend on.
        inserter.prepareTarget()
        mode = modeResolver.currentMode()
        active = settings()
        notice = nil
        context = nil
        isWritingFromInstruction = writing
        contextTask = startContextCapture(for: current)
        state = .recording
        Log.dictation.info("State: recording (mode \(self.mode?.id ?? "", privacy: .public))")

        do {
            try await recorder.start(device: active.microphone)
        } catch {
            guard current == session else { return }
            fail(with: error)
            return
        }

        guard current == session, state == .recording else {
            // Cancelled while the microphone was starting.
            await recorder.cancel()
            return
        }
        isMicrophoneLive = true
        Log.timing("key to recording", since: start)
        scheduleAutoStop()
    }

    /// The end of push-to-talk. Released before the microphone was live, the press was
    /// a tap on a slow microphone: nothing was recorded yet, so recording goes on until
    /// the next tap.
    func endHold() async {
        guard state == .recording else { return }
        guard isMicrophoneLive else {
            Log.dictation.info("Key released before the microphone started, recording goes on")
            return
        }
        await stop()
    }

    func stop() async {
        guard state == .recording else { return }
        autoStopTask?.cancel()
        autoStopTask = nil

        let current = session
        state = .transcribing
        Log.dictation.info("State: transcribing")
        let audio = await recorder.stop()
        guard current == session else { return }

        guard audio.count >= Self.minimumSampleCount else {
            fail(with: DictationError.nothingRecognized)
            return
        }

        let raw: String
        do {
            raw = try await transcriber.transcribe(
                audio, language: active.language, hints: active.vocabulary.cleanHints)
        } catch {
            guard current == session else { return }
            fail(with: error)
            return
        }
        guard current == session else { return }

        let transcript = ReplacementApplier.apply(
            active.vocabulary.replacements, to: TranscriptNormalizer.normalize(raw))
        guard !transcript.isEmpty else {
            fail(with: DictationError.nothingRecognized)
            return
        }

        let captured = await contextTask?.value ?? .empty
        contextTask = nil
        guard current == session else { return }

        // `nil`: writing from context failed and has already been reported.
        guard let result = await polishIfWanted(transcript, context: captured) else { return }
        guard current == session else { return }
        let text = result.text
        let dictation = InsertedDictation(text: text, transcript: transcript, modeID: mode?.id, modeName: mode?.name)

        // A reply pasted now would overwrite the email it answers, which is still
        // selected. The user puts it where it belongs.
        if result.kind == .newText, let selection = captured.selection, contextCapture.isStillSelected(selection) {
            inserter.leaveOnClipboard(text)
            notice = String(
                localized: "The text is on the clipboard so your selection stays. Click where it goes and press ⌘V.")
            state = .idle
            Log.dictation.info("State: idle (written text left on the clipboard, selection still active)")
            lastText = text
            onInserted?(dictation)
            return
        }

        state = .inserting
        Log.dictation.info("State: inserting \(text.count, privacy: .public) characters")
        do {
            try await inserter.insert(text, method: mode?.insertion ?? .paste)
        } catch {
            fail(with: error)
            return
        }
        state = .idle
        Log.dictation.info("State: idle")
        lastText = text
        onInserted?(dictation)
    }

    /// Inserts the last dictated text again at the cursor, the way the frontmost app's
    /// mode inserts text.
    func insertLast() async {
        guard state.isFinished, let text = lastText else { return }
        inserter.prepareTarget()
        let method = modeResolver.automaticMode().insertion
        notice = nil
        state = .inserting
        Log.dictation.info("State: inserting the last dictation again")
        do {
            try await inserter.insert(text, method: method)
        } catch {
            fail(with: error)
            return
        }
        state = .idle
    }

    /// The microphone went away mid-recording and no other is there: what was recorded
    /// is still transcribed and inserted.
    private func microphoneLost() async {
        guard state == .recording else { return }
        notice = String(localized: "The microphone was disconnected, so the recording stopped.")
        await stop()
    }

    /// Drops a recording without a trace, for a key press that turned out not to be
    /// meant for dictation (Fn used as a modifier). Unlike `cancel()`, nothing is shown.
    func discard() async {
        guard state == .recording else { return }
        autoStopTask?.cancel()
        autoStopTask = nil
        session += 1
        state = .idle
        contextTask = nil
        context = nil
        await recorder.cancel()
        Log.dictation.info("State: idle (discarded)")
    }

    /// Cancels a recording or a running transcription. Nothing is inserted.
    func cancel() async {
        switch state {
        case .recording:
            autoStopTask?.cancel()
            autoStopTask = nil
            session += 1
            state = .cancelled
            await recorder.cancel()
        case .transcribing, .polishing, .writing:
            session += 1
            state = .cancelled
        case .idle, .inserting, .cancelled, .failed:
            return
        }
        contextTask?.cancel()
        contextTask = nil
        context = nil
        Log.dictation.info("State: cancelled")
    }

    /// Cleans up the transcript if the mode asks for it and cleanup can run. Whatever
    /// goes wrong, the raw transcript comes back, with a notice saying why.
    /// Reads selection and clipboard while the microphone starts, only in modes whose
    /// text goes to Claude anyway. Recording does not wait for it.
    private func startContextCapture(for current: Int) -> Task<CapturedContext, Never>? {
        guard let mode, mode.polish || isWritingFromInstruction, !active.context.isOff,
            polisher.availability == .ready
        else { return nil }
        let capture = contextCapture
        let options = active.context
        return Task { [weak self] in
            let captured = await capture.capture(options)
            if let self, self.session == current, !captured.isEmpty {
                self.context = captured
            }
            return captured
        }
    }

    private func polishIfWanted(_ transcript: String, context: CapturedContext) async -> PolishResult? {
        let unchanged = PolishResult(text: transcript)
        guard let mode, mode.polish || isWritingFromInstruction else { return unchanged }
        switch polisher.availability {
        case .disabled:
            return unchanged
        case .noAPIKey:
            if !hasMentionedMissingKey {
                hasMentionedMissingKey = true
                notice = PolisherError.noAPIKey.errorDescription
            }
            return unchanged
        case .ready:
            break
        }

        let request = PolishRequest(
            transcript: transcript, mode: mode, vocabulary: active.vocabulary.cleanHints, context: context,
            fromInstruction: isWritingFromInstruction)
        let writing = request.isWriting
        state = writing ? .writing : .polishing
        Log.dictation.info("State: \(writing ? "writing" : "polishing", privacy: .public)")
        let polisher = polisher
        do {
            let result = try await Deadline.run(within: writing ? writeTimeout : polishTimeout) {
                try await polisher.polish(request)
            }
            // A reply is meant to be longer than what was said.
            guard writing || PolishGuard.accepts(result.text, for: transcript, hasStyle: mode.hasStyle) else {
                // Most likely an answer to a dictated question: insert what was said.
                Log.cleanup.info("Cleanup output rejected by the length guard")
                return unchanged
            }
            return result
        } catch {
            // Cancelled with Escape meanwhile: nothing is inserted, so nothing to explain.
            guard state == .polishing || state == .writing else { return unchanged }
            let reason = error is Deadline.Exceeded ? .timedOut : error as? PolisherError ?? .unusableResponse
            if writing {
                // What was said is an instruction, not text for the email: keep it for
                // the user instead of inserting it.
                Log.cleanup.info("Writing failed: \(String(describing: reason), privacy: .public)")
                inserter.leaveOnClipboard(transcript)
                fail(with: DictationError.writingFailed)
                return nil
            }
            Log.cleanup.info("Cleanup fell back to the transcript: \(String(describing: reason), privacy: .public)")
            notice = reason.errorDescription
            return unchanged
        }
    }

    private func scheduleAutoStop() {
        let limit = maxRecordingDuration
        autoStopTask = Task { [weak self] in
            try? await Task.sleep(for: limit)
            guard !Task.isCancelled else { return }
            Log.dictation.info("Recording limit reached")
            await self?.stop()
        }
    }

    private func applyProgress(_ status: TranscriberStatus) {
        // Progress may arrive after prepare() has finished; never step back from that.
        switch transcriberStatus {
        case .ready, .failed: return
        case .notPrepared, .downloading, .loading: break
        }
        // Download progress arrives many times a second. Whole percents are enough for
        // the menu bar and keep it from redrawing constantly.
        if case .downloading(let fraction) = status {
            let percent = (fraction * 100).rounded(.down) / 100
            guard transcriberStatus != .downloading(percent) else { return }
            transcriberStatus = .downloading(percent)
        } else {
            transcriberStatus = status
        }
    }

    private func fail(with error: any Error) {
        let message = Self.message(for: error)
        state = .failed(message)
        Log.dictation.error("State: failed (\(String(describing: type(of: error)), privacy: .public))")
    }

    private static func message(for error: any Error) -> String {
        (error as? any LocalizedError)?.errorDescription ?? String(localized: "Something went wrong.")
    }
}
