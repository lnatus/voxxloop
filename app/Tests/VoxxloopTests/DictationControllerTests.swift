import Foundation
import Testing

@testable import Voxxloop

@MainActor
struct DictationControllerTests {
    private func makeController(
        recorder: FakeAudioRecorder = FakeAudioRecorder(),
        transcriber: FakeTranscriber = FakeTranscriber(),
        inserter: FakeTextInserter = FakeTextInserter(),
        modeResolver: FakeModeResolver = FakeModeResolver(),
        polisher: FakePolisher = FakePolisher(availability: .disabled),
        contextCapture: FakeContextCapture = FakeContextCapture(),
        settings: DictationSettings = DictationSettings(),
        maxRecordingDuration: Duration = .seconds(600),
        polishTimeout: Duration = .seconds(4),
        writeTimeout: Duration = .seconds(15)
    ) async -> DictationController {
        let controller = DictationController(
            recorder: recorder,
            transcriber: transcriber,
            inserter: inserter,
            modeResolver: modeResolver,
            polisher: polisher,
            contextCapture: contextCapture,
            settings: { settings },
            maxRecordingDuration: maxRecordingDuration,
            polishTimeout: polishTimeout,
            writeTimeout: writeTimeout
        )
        await controller.prepare()
        return controller
    }

    // MARK: Preparing the model

    @Test func prepareMakesTheTranscriberReady() async {
        let controller = await makeController()
        #expect(controller.transcriberStatus == .ready)
    }

    @Test func prepareFailureIsShownAsMessage() async {
        let controller = DictationController(
            recorder: FakeAudioRecorder(),
            transcriber: FakeTranscriber(prepareError: TranscriberError.downloadFailed),
            inserter: FakeTextInserter(),
            modeResolver: FakeModeResolver(),
            polisher: FakePolisher(availability: .disabled),
            contextCapture: FakeContextCapture()
        )
        await controller.prepare()
        #expect(controller.transcriberStatus == .failed(TranscriberError.downloadFailed.errorDescription ?? ""))
    }

    @Test func startingBeforeTheModelIsReadyFails() async {
        let recorder = FakeAudioRecorder()
        let controller = DictationController(
            recorder: recorder,
            transcriber: FakeTranscriber(),
            inserter: FakeTextInserter(),
            modeResolver: FakeModeResolver(),
            polisher: FakePolisher(availability: .disabled),
            contextCapture: FakeContextCapture()
        )

        await controller.toggle()

        #expect(controller.state == .failed(DictationError.modelNotReady.errorDescription ?? ""))
        #expect(await recorder.startCount == 0)
    }

    // MARK: The happy path

    @Test func toggleTwiceRecordsTranscribesAndInserts() async {
        let recorder = FakeAudioRecorder()
        let transcriber = FakeTranscriber(result: .success(" Hello world.\n"))
        let inserter = FakeTextInserter()
        let controller = await makeController(
            recorder: recorder, transcriber: transcriber, inserter: inserter,
            settings: DictationSettings(language: .german))

        await controller.toggle()
        #expect(controller.state == .recording)

        await controller.toggle()
        #expect(controller.state == .idle)
        #expect(inserter.inserted == ["Hello world."])
        #expect(await recorder.stopCount == 1)
        #expect(await transcriber.lastLanguage == .german)
    }

    @Test func canDictateAgainAfterwards() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(inserter: inserter)

        for _ in 0..<2 {
            await controller.toggle()
            await controller.toggle()
        }

        #expect(inserter.inserted.count == 2)
    }

    // MARK: Nothing to insert

    @Test func silenceInsertsNothing() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(
            transcriber: FakeTranscriber(result: .success(" [BLANK_AUDIO] ")), inserter: inserter)

        await controller.toggle()
        await controller.toggle()

        #expect(inserter.inserted.isEmpty)
        #expect(controller.state == .failed(DictationError.nothingRecognized.errorDescription ?? ""))
    }

    @Test func tooShortRecordingIsNotTranscribed() async {
        let transcriber = FakeTranscriber()
        let inserter = FakeTextInserter()
        let controller = await makeController(
            recorder: FakeAudioRecorder(samples: Array(repeating: 0.1, count: 100)),
            transcriber: transcriber,
            inserter: inserter
        )

        await controller.toggle()
        await controller.toggle()

        #expect(await transcriber.transcribeCount == 0)
        #expect(inserter.inserted.isEmpty)
    }

    // MARK: Failures

    @Test func microphoneErrorFailsWithItsMessage() async {
        let controller = await makeController(
            recorder: FakeAudioRecorder(startError: AudioRecorderError.microphoneAccessDenied))

        await controller.toggle()

        #expect(controller.state == .failed(AudioRecorderError.microphoneAccessDenied.errorDescription ?? ""))
    }

    @Test func transcriptionErrorInsertsNothing() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(
            transcriber: FakeTranscriber(result: .failure(TranscriberError.transcriptionFailed)),
            inserter: inserter
        )

        await controller.toggle()
        await controller.toggle()

        #expect(inserter.inserted.isEmpty)
        #expect(controller.state == .failed(TranscriberError.transcriptionFailed.errorDescription ?? ""))
    }

    @Test func insertionErrorFailsWithItsMessage() async {
        let controller = await makeController(
            inserter: FakeTextInserter(error: TextInserterError.accessibilityNotGranted))

        await controller.toggle()
        await controller.toggle()

        #expect(controller.state == .failed(TextInserterError.accessibilityNotGranted.errorDescription ?? ""))
    }

    @Test func aNewDictationCanStartAfterAFailure() async {
        let recorder = FakeAudioRecorder()
        let controller = await makeController(
            recorder: recorder,
            transcriber: FakeTranscriber(result: .failure(TranscriberError.transcriptionFailed))
        )

        await controller.toggle()
        await controller.toggle()
        await controller.toggle()

        #expect(controller.state == .recording)
        #expect(await recorder.startCount == 2)
    }

    // MARK: Cancelling

    @Test func cancelWhileRecordingDiscardsTheAudio() async {
        let recorder = FakeAudioRecorder()
        let transcriber = FakeTranscriber()
        let controller = await makeController(recorder: recorder, transcriber: transcriber)

        await controller.toggle()
        await controller.cancel()

        #expect(controller.state == .cancelled)
        #expect(await recorder.cancelCount == 1)
        #expect(await transcriber.transcribeCount == 0)
    }

    @Test func cancelDuringTranscriptionInsertsNothing() async {
        let gate = Gate()
        let transcriber = FakeTranscriber(gate: gate)
        let inserter = FakeTextInserter()
        let controller = await makeController(transcriber: transcriber, inserter: inserter)

        await controller.toggle()
        let stopping = Task { await controller.toggle() }
        #expect(await eventually { await transcriber.transcribeCount == 1 })

        await controller.cancel()
        await gate.open()
        await stopping.value

        #expect(controller.state == .cancelled)
        #expect(inserter.inserted.isEmpty)
    }

    @Test func toggleWhileTranscribingIsIgnored() async {
        let gate = Gate()
        let recorder = FakeAudioRecorder()
        let transcriber = FakeTranscriber(gate: gate)
        let inserter = FakeTextInserter()
        let controller = await makeController(recorder: recorder, transcriber: transcriber, inserter: inserter)

        await controller.toggle()
        let stopping = Task { await controller.toggle() }
        #expect(await eventually { await transcriber.transcribeCount == 1 })

        await controller.toggle()
        #expect(controller.state == .transcribing)

        await gate.open()
        await stopping.value

        #expect(await recorder.startCount == 1)
        #expect(inserter.inserted == ["Hello world."])
    }

    // MARK: Recording limit

    @Test func recordingStopsAtTheLimit() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(inserter: inserter, maxRecordingDuration: .milliseconds(20))

        await controller.toggle()

        #expect(await eventually { controller.state == .idle })
        #expect(inserter.inserted == ["Hello world."])
    }

    // MARK: Modes and hotkey actions

    @Test func usesTheInsertionMethodOfTheModeChosenAtStart() async {
        let modes = FakeModeResolver(mode: .terminal)
        let inserter = FakeTextInserter()
        let controller = await makeController(inserter: inserter, modeResolver: modes)

        await controller.start()
        modes.mode = .standard  // the user switched apps while speaking
        await controller.stop()

        #expect(controller.mode == .terminal)
        #expect(inserter.methods == [.type])
    }

    @Test func discardDropsTheRecordingWithoutANotice() async {
        let recorder = FakeAudioRecorder()
        let inserter = FakeTextInserter()
        let controller = await makeController(recorder: recorder, inserter: inserter)

        await controller.start()
        await controller.discard()

        #expect(controller.state == .idle)
        #expect(await recorder.cancelCount == 1)
        #expect(inserter.inserted.isEmpty)
    }

    @Test func discardIsIgnoredOnceTheRecordingHasStopped() async {
        let gate = Gate()
        let controller = await makeController(transcriber: FakeTranscriber(gate: gate))

        await controller.start()
        let stopping = Task { await controller.stop() }
        #expect(await eventually { controller.state == .transcribing })
        await controller.discard()
        #expect(controller.state == .transcribing)

        await gate.open()
        await stopping.value
        #expect(controller.state == .idle)
    }

    // MARK: Cleanup

    @Test func cleansUpInTheDefaultMode() async {
        let inserter = FakeTextInserter()
        let polisher = FakePolisher(result: .success("Hello, world. Cleaned."))
        let controller = await makeController(inserter: inserter, polisher: polisher)

        await controller.start()
        await controller.stop()

        #expect(polisher.polished == ["Hello world."])
        #expect(inserter.inserted == ["Hello, world. Cleaned."])
        #expect(controller.notice == nil)
        #expect(controller.state == .idle)
    }

    @Test func terminalModeIsNeverCleanedUp() async {
        let inserter = FakeTextInserter()
        let polisher = FakePolisher()
        let controller = await makeController(
            inserter: inserter, modeResolver: FakeModeResolver(mode: .terminal), polisher: polisher)

        await controller.start()
        await controller.stop()

        #expect(polisher.polished.isEmpty)
        #expect(inserter.inserted == ["Hello world."])
    }

    @Test func switchedOffCleanupInsertsTheTranscript() async {
        let inserter = FakeTextInserter()
        let polisher = FakePolisher(availability: .disabled)
        let controller = await makeController(inserter: inserter, polisher: polisher)

        await controller.start()
        await controller.stop()

        #expect(polisher.polished.isEmpty)
        #expect(inserter.inserted == ["Hello world."])
        #expect(controller.notice == nil)
    }

    @Test func missingKeyIsMentionedOnce() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(inserter: inserter, polisher: FakePolisher(availability: .noAPIKey))

        await controller.start()
        await controller.stop()
        #expect(controller.notice == PolisherError.noAPIKey.errorDescription)

        await controller.start()
        await controller.stop()
        #expect(controller.notice == nil)
        #expect(inserter.inserted == ["Hello world.", "Hello world."])
    }

    @Test func answerInsteadOfCleanupIsDiscarded() async {
        let inserter = FakeTextInserter()
        let answer = String(repeating: "This is a long answer to the question. ", count: 5)
        let controller = await makeController(inserter: inserter, polisher: FakePolisher(result: .success(answer)))

        await controller.start()
        await controller.stop()

        #expect(inserter.inserted == ["Hello world."])
    }

    @Test func slowCleanupFallsBackToTheTranscript() async {
        let inserter = FakeTextInserter()
        let polisher = FakePolisher(delay: .seconds(5))
        let controller = await makeController(
            inserter: inserter, polisher: polisher, polishTimeout: .milliseconds(50))

        await controller.start()
        await controller.stop()

        #expect(inserter.inserted == ["Hello world."])
        #expect(controller.notice == PolisherError.timedOut.errorDescription)
    }

    @Test func failedCleanupFallsBackWithTheReason() async {
        let inserter = FakeTextInserter()
        let polisher = FakePolisher(result: .failure(PolisherError.invalidAPIKey))
        let controller = await makeController(inserter: inserter, polisher: polisher)

        await controller.start()
        await controller.stop()

        #expect(inserter.inserted == ["Hello world."])
        #expect(controller.notice == PolisherError.invalidAPIKey.errorDescription)
    }

    @Test func startLetsTheInserterPrepareTheTargetApp() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(inserter: inserter)
        await controller.start()
        #expect(inserter.preparedCount == 1)
    }

    @Test func escapeDuringCleanupInsertsNothing() async {
        let inserter = FakeTextInserter()
        let polisher = FakePolisher(delay: .seconds(1))
        let controller = await makeController(inserter: inserter, polisher: polisher)

        await controller.start()
        let stopping = Task { await controller.stop() }
        #expect(await eventually { controller.state == .polishing })
        await controller.cancel()
        await stopping.value

        #expect(controller.state == .cancelled)
        #expect(inserter.inserted.isEmpty)
    }

    // MARK: Vocabulary and history

    @Test func vocabularyReachesTheSpeechModelAndClaude() async {
        let transcriber = FakeTranscriber(result: .success("we use sharepoint and pnpm"))
        let polisher = FakePolisher(result: .success("We use SharePoint and pnpm."))
        let vocabulary = Vocabulary(hints: ["SharePoint", " ", "pnpm"], replacements: [])
        let controller = await makeController(
            transcriber: transcriber, polisher: polisher, settings: DictationSettings(vocabulary: vocabulary))

        await controller.start()
        await controller.stop()

        #expect(await transcriber.lastHints == ["SharePoint", "pnpm"])
        #expect(polisher.vocabularies == [["SharePoint", "pnpm"]])
    }

    @Test func replacementsApplyBeforeCleanupAndWithoutIt() async {
        let replacements = [Replacement(spoken: "base loop", written: "baseloop")]
        let settings = DictationSettings(vocabulary: Vocabulary(hints: [], replacements: replacements))
        let inserter = FakeTextInserter()
        let controller = await makeController(
            transcriber: FakeTranscriber(result: .success("Base Loop is live.")),
            inserter: inserter,
            modeResolver: FakeModeResolver(mode: .terminal),
            settings: settings)

        await controller.start()
        await controller.stop()

        #expect(inserter.inserted == ["baseloop is live."])
    }

    @Test func insertedTextIsReportedForTheHistory() async {
        let controller = await makeController()
        var reported: [InsertedDictation] = []
        controller.onInserted = { reported.append($0) }

        await controller.start()
        await controller.stop()

        #expect(reported == [InsertedDictation(text: "Hello world.", modeID: "default", modeName: Mode.standard.name)])
    }

    @Test func cleanedUpTextIsReportedWithWhatWasSaid() async {
        let controller = await makeController(polisher: FakePolisher())
        var reported: [InsertedDictation] = []
        controller.onInserted = { reported.append($0) }

        await controller.start()
        await controller.stop()

        #expect(reported.map(\.text) == ["Hello, world."])
        #expect(reported.map(\.transcript) == ["Hello world."])
    }

    // MARK: Context

    private static let email = CapturedContext.make(
        selection: "Hi Lars, can you do a workshop on 3 March?", clipboard: nil)
    private static let contextOn = DictationSettings(context: ContextOptions(useSelection: true, useClipboard: false))

    private func emailMode() -> Mode {
        var mode = Mode.email
        mode.contextUse = .instruction
        return mode
    }

    @Test func aReplyIsWrittenFromTheSelection() async {
        let reply = String(repeating: "Hi, thanks for asking, sadly we are fully booked until March. ", count: 4)
        let polisher = FakePolisher(result: .success(reply), delay: .milliseconds(50))
        let capture = FakeContextCapture(Self.email)
        let inserter = FakeTextInserter()
        let controller = await makeController(
            transcriber: FakeTranscriber(result: .success("answer this with a polite no")),
            inserter: inserter, modeResolver: FakeModeResolver(mode: emailMode()), polisher: polisher,
            contextCapture: capture, settings: Self.contextOn)

        await controller.start()
        #expect(capture.options == [Self.contextOn.context])
        let stopping = Task { await controller.stop() }
        try? await Task.sleep(for: .milliseconds(20))
        #expect(controller.state == .writing)
        await stopping.value

        #expect(polisher.requests.first?.context == Self.email)
        #expect(polisher.requests.first?.isWriting == true)
        // Much longer than what was said, and still inserted: no length guard for replies.
        #expect(inserter.inserted == [reply])
    }

    @Test func overlayShowsTheContextWhileRecording() async {
        let controller = await makeController(
            modeResolver: FakeModeResolver(mode: emailMode()), polisher: FakePolisher(),
            contextCapture: FakeContextCapture(Self.email), settings: Self.contextOn)

        await controller.start()
        await Task.yield()

        #expect(controller.context == Self.email)
        let label = OverlayLabel.text(for: controller.state, mode: controller.mode, context: controller.context)
        #expect(label?.contains(Mode.email.name) == true)
        #expect(label?.contains("\(Self.email.characterCount)") == true)
        await controller.cancel()
        #expect(controller.context == nil)
    }

    @Test func aFailedReplyInsertsNothingAndKeepsWhatWasSaid() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(
            transcriber: FakeTranscriber(result: .success("answer this with a polite no")),
            inserter: inserter, modeResolver: FakeModeResolver(mode: emailMode()),
            polisher: FakePolisher(result: .failure(PolisherError.network)),
            contextCapture: FakeContextCapture(Self.email), settings: Self.contextOn)

        await controller.start()
        await controller.stop()

        #expect(inserter.inserted.isEmpty)
        #expect(inserter.leftOnClipboard == ["answer this with a polite no"])
        #expect(controller.state == .failed(DictationError.writingFailed.errorDescription ?? ""))
    }

    @Test func writingHasItsOwnLongerTimeout() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(
            inserter: inserter, modeResolver: FakeModeResolver(mode: emailMode()),
            polisher: FakePolisher(delay: .milliseconds(100)), contextCapture: FakeContextCapture(Self.email),
            settings: Self.contextOn, polishTimeout: .milliseconds(10), writeTimeout: .seconds(2))

        await controller.start()
        await controller.stop()

        #expect(inserter.inserted == ["Hello, world."])
    }

    @Test func referenceModesUseContextOnlyForCleanup() async {
        let polisher = FakePolisher(
            result: .success(String(repeating: "An answer nobody asked for. ", count: 10)))
        let inserter = FakeTextInserter()
        var agent = Mode.agentPrompt
        agent.contextUse = .reference
        let controller = await makeController(
            transcriber: FakeTranscriber(result: .success("fix the build")),
            inserter: inserter, modeResolver: FakeModeResolver(mode: agent), polisher: polisher,
            contextCapture: FakeContextCapture(Self.email), settings: Self.contextOn)

        await controller.start()
        await controller.stop()

        #expect(polisher.requests.first?.context == Self.email)
        #expect(polisher.requests.first?.isWriting == false)
        // The length guard still applies.
        #expect(inserter.inserted == ["fix the build"])
    }

    @Test func instructionModeWithoutContextOnlyCleansUp() async {
        let polisher = FakePolisher()
        let controller = await makeController(
            modeResolver: FakeModeResolver(mode: emailMode()), polisher: polisher,
            contextCapture: FakeContextCapture(.empty), settings: Self.contextOn)

        await controller.start()
        await controller.stop()

        #expect(polisher.requests.first?.isWriting == false)
    }

    @Test(arguments: [
        ("terminal", PolisherAvailability.ready, true),
        ("default", .noAPIKey, true),
        ("default", .disabled, true),
        ("default", .ready, false),
    ])
    func contextIsReadOnlyWhenItWouldBeUsed(_ modeID: String, _ availability: PolisherAvailability, _ optionsOn: Bool)
        async
    {
        let capture = FakeContextCapture(Self.email)
        let mode = modeID == "terminal" ? Mode.terminal : Mode.standard
        let controller = await makeController(
            modeResolver: FakeModeResolver(mode: mode), polisher: FakePolisher(availability: availability),
            contextCapture: capture, settings: optionsOn ? Self.contextOn : DictationSettings())

        await controller.start()
        await controller.stop()

        #expect(capture.options.isEmpty)
    }

    @Test func escapeWhileWritingInsertsNothing() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(
            inserter: inserter, modeResolver: FakeModeResolver(mode: emailMode()),
            polisher: FakePolisher(delay: .milliseconds(200)), contextCapture: FakeContextCapture(Self.email),
            settings: Self.contextOn)

        await controller.start()
        let stopping = Task { await controller.stop() }
        try? await Task.sleep(for: .milliseconds(50))
        await controller.cancel()
        await stopping.value

        #expect(controller.state == .cancelled)
        #expect(inserter.inserted.isEmpty)
        #expect(inserter.leftOnClipboard.isEmpty)
    }

    @Test func aReplyNeverOverwritesTheEmailItAnswers() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(
            inserter: inserter, modeResolver: FakeModeResolver(mode: emailMode()),
            polisher: FakePolisher(result: .success("Hi, I will come."), kind: .newText),
            contextCapture: FakeContextCapture(Self.email, stillSelected: true), settings: Self.contextOn)

        await controller.start()
        await controller.stop()

        #expect(inserter.inserted.isEmpty)
        #expect(inserter.leftOnClipboard == ["Hi, I will come."])
        #expect(controller.state == .idle)
        #expect(controller.notice != nil)
    }

    @Test func aRewriteReplacesTheSelection() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(
            inserter: inserter, modeResolver: FakeModeResolver(mode: emailMode()),
            polisher: FakePolisher(result: .success("A politer version."), kind: .replacement),
            contextCapture: FakeContextCapture(Self.email, stillSelected: true), settings: Self.contextOn)

        await controller.start()
        await controller.stop()

        #expect(inserter.inserted == ["A politer version."])
        #expect(inserter.leftOnClipboard.isEmpty)
    }

    @Test func aReplyIsInsertedOnceTheUserClickedIntoTheReplyField() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(
            inserter: inserter, modeResolver: FakeModeResolver(mode: emailMode()),
            polisher: FakePolisher(result: .success("Hi, I will come."), kind: .newText),
            contextCapture: FakeContextCapture(Self.email, stillSelected: false), settings: Self.contextOn)

        await controller.start()
        await controller.stop()

        #expect(inserter.inserted == ["Hi, I will come."])
    }

    // MARK: Speech model

    @Test func theChosenSpeechModelIsLoaded() async {
        let transcriber = FakeTranscriber()
        _ = await makeController(transcriber: transcriber, settings: DictationSettings(speechModel: "small"))
        #expect(await transcriber.preparedModels == ["small"])
    }

    @Test func choosingAnotherModelLoadsIt() async {
        let transcriber = FakeTranscriber()
        var settings = DictationSettings()
        let controller = DictationController(
            recorder: FakeAudioRecorder(), transcriber: transcriber, inserter: FakeTextInserter(),
            modeResolver: FakeModeResolver(), polisher: FakePolisher(availability: .disabled),
            contextCapture: FakeContextCapture(), settings: { settings })
        await controller.prepare()

        settings.speechModel = SpeechModel.base.id
        await controller.loadSpeechModel()

        #expect(await transcriber.preparedModels == [SpeechModel.default.id, SpeechModel.base.id])
        #expect(controller.transcriberStatus == .ready)
    }

    // MARK: Microphone

    @Test func theChosenMicrophoneIsUsed() async {
        let recorder = FakeAudioRecorder()
        let controller = await makeController(recorder: recorder, settings: DictationSettings(microphone: "usb-mic"))
        #expect(await recorder.warmUpDevice == "usb-mic")

        await controller.start()

        #expect(await recorder.startDevices == ["usb-mic"])
    }

    @Test func losingTheMicrophoneStillInsertsWhatWasRecorded() async {
        let recorder = FakeAudioRecorder()
        let inserter = FakeTextInserter()
        let controller = await makeController(recorder: recorder, inserter: inserter)

        await controller.start()
        await recorder.loseMicrophone()
        for _ in 0..<50 where controller.state != .idle {
            try? await Task.sleep(for: .milliseconds(10))
        }

        #expect(inserter.inserted == ["Hello world."])
        #expect(controller.notice != nil)
    }

    @Test func losingTheMicrophoneWhileIdleDoesNothing() async {
        let recorder = FakeAudioRecorder()
        let controller = await makeController(recorder: recorder)

        await recorder.loseMicrophone()
        try? await Task.sleep(for: .milliseconds(50))

        #expect(controller.state == .idle)
        #expect(await recorder.stopCount == 0)
    }

    // MARK: Writing from an instruction

    @Test func theWriteShortcutWritesEvenInAModeWithoutCleanup() async {
        let polisher = FakePolisher(result: .success("Hallo Anna, ich komme am Donnerstag."))
        let inserter = FakeTextInserter()
        let controller = await makeController(
            transcriber: FakeTranscriber(result: .success("schreib Anna, dass ich Donnerstag komme")),
            inserter: inserter, modeResolver: FakeModeResolver(mode: .terminal), polisher: polisher)

        await controller.start(writing: true)
        await controller.stop()

        #expect(polisher.requests.first?.fromInstruction == true)
        #expect(polisher.requests.first?.isWriting == true)
        #expect(inserter.inserted == ["Hallo Anna, ich komme am Donnerstag."])
    }

    @Test func writingWithoutClaudeRecordsNothing() async {
        let recorder = FakeAudioRecorder()
        let controller = await makeController(recorder: recorder, polisher: FakePolisher(availability: .noAPIKey))

        await controller.start(writing: true)

        #expect(controller.state == .failed(DictationError.writingNeedsClaude.errorDescription ?? ""))
        #expect(await recorder.startCount == 0)
    }

    @Test func writingUsesTheSelectionAlsoInReferenceModes() async {
        let polisher = FakePolisher(result: .success("Kurzfassung."))
        let capture = FakeContextCapture(Self.email)
        let controller = await makeController(
            modeResolver: FakeModeResolver(mode: .agentPrompt), polisher: polisher, contextCapture: capture,
            settings: Self.contextOn)

        await controller.start(writing: true)
        await controller.stop()

        #expect(polisher.requests.first?.context == Self.email)
        #expect(polisher.requests.first?.fromInstruction == true)
    }

    @Test func aNormalDictationAfterWritingIsNotWriting() async {
        let polisher = FakePolisher()
        let controller = await makeController(polisher: polisher)

        await controller.start(writing: true)
        await controller.stop()
        await controller.start()
        await controller.stop()

        #expect(polisher.requests.map(\.fromInstruction) == [true, false])
    }

    // MARK: Insert the last dictation again

    @Test func theLastDictationCanBeInsertedAgain() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(inserter: inserter, modeResolver: FakeModeResolver(mode: .terminal))
        await controller.insertLast()
        #expect(inserter.inserted.isEmpty)

        await controller.start()
        await controller.stop()
        await controller.insertLast()

        #expect(inserter.inserted == ["Hello world.", "Hello world."])
        #expect(controller.state == .idle)
    }

    // MARK: Push-to-talk on a slow microphone

    @Test func releasingBeforeTheMicrophoneStartedKeepsRecording() async throws {
        let recorder = FakeAudioRecorder(startDelay: .milliseconds(300))
        let controller = await makeController(recorder: recorder)
        let starting = Task { await controller.start() }
        try await Task.sleep(for: .milliseconds(50))
        #expect(controller.state == .recording)
        #expect(!controller.isMicrophoneLive)

        await controller.endHold()
        await starting.value

        #expect(controller.state == .recording)
        #expect(controller.isMicrophoneLive)
        #expect(await recorder.stopCount == 0)
    }

    @Test func releasingAfterTheMicrophoneStartedStops() async {
        let inserter = FakeTextInserter()
        let controller = await makeController(inserter: inserter)
        await controller.start()
        await controller.endHold()
        #expect(inserter.inserted == ["Hello world."])
        #expect(!controller.isMicrophoneLive)
    }
}
