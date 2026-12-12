import AppKit
import Testing

@testable import Voxxloop

@MainActor
struct SystemTextInserterTests {
    /// Records what would have been pasted or typed, on a private pasteboard.
    private final class Recorder {
        var pasted: [String] = []
        var typed: [String] = []
    }

    private func withInserter(
        context: CursorContext = .atStart,
        focus: FocusState = .textInput,
        secureInput: Bool = false,
        focusedApp: String? = nil,
        accessibility: Bool = true,
        _ body: @MainActor (SystemTextInserter, Recorder, NSPasteboard) async throws -> Void
    ) async rethrows {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let recorder = Recorder()
        let paster = PasteboardTextInserter(
            pasteboard: pasteboard,
            restoreDelay: .zero,
            isAccessibilityGranted: { true },
            postPaste: {
                recorder.pasted.append(pasteboard.string(forType: .string) ?? "")
                return true
            }
        )
        let typer = KeystrokeTextInserter(
            pasteboard: pasteboard,
            chunkDelay: .zero,
            isAccessibilityGranted: { true },
            postChunk: {
                recorder.typed.append($0)
                return true
            }
        )
        let inserter = SystemTextInserter(
            paster: paster,
            typer: typer,
            pasteboard: pasteboard,
            cursorContext: { context },
            focusState: { focus },
            wakeTarget: {},
            isSecureInputEnabled: { secureInput },
            isAccessibilityGranted: { accessibility },
            focusedAppBundleID: { focusedApp }
        )
        try await body(inserter, recorder, pasteboard)
    }

    @Test func pastesInTheDefaultMode() async throws {
        try await withInserter { inserter, recorder, _ in
            try await inserter.insert("Hello", method: .paste)
            #expect(recorder.pasted == ["Hello"])
            #expect(recorder.typed.isEmpty)
        }
    }

    @Test func typesInTheTerminalMode() async throws {
        try await withInserter { inserter, recorder, _ in
            try await inserter.insert("Hello world", method: .type)
            #expect(recorder.typed == ["Hello world"])
            #expect(recorder.pasted.isEmpty)
        }
    }

    @Test func longTextPastedIntoATerminalHasNoLineBreaks() async throws {
        try await withInserter { inserter, recorder, _ in
            let line = String(repeating: "a", count: SystemTextInserter.maxTypedLength)
            try await inserter.insert(line + "\nrm -rf build\tx", method: .type)
            #expect(recorder.pasted == [line + " rm -rf build x"])
        }
    }

    @Test func pastesVeryLongTextEvenInTheTerminalMode() async throws {
        try await withInserter { inserter, recorder, _ in
            let text = String(repeating: "a", count: SystemTextInserter.maxTypedLength + 1)
            try await inserter.insert(text, method: .type)
            #expect(recorder.pasted == [text])
            #expect(recorder.typed.isEmpty)
        }
    }

    @Test func addsASpaceAfterASentence() async throws {
        try await withInserter(context: .after("word.")) { inserter, recorder, _ in
            try await inserter.insert("Hello", method: .paste)
            #expect(recorder.pasted == [" Hello"])
        }
    }

    @Test(.enabled(if: GermanTagging.isAvailable))
    func continuesASentenceInLowercase() async throws {
        try await withInserter(context: .after("Wir sehen uns")) { inserter, recorder, _ in
            try await inserter.insert("Aber nur kurz.", method: .paste)
            #expect(recorder.pasted == [" aber nur kurz."])
        }
    }

    @Test func addsASpaceInTerminalsThatDoNotReportTheCursor() async throws {
        try await withInserter(context: .unknown) { inserter, recorder, _ in
            try await inserter.insert("Hello", method: .type)
            try await inserter.insert("Hello", method: .paste)
            #expect(recorder.typed.joined() == " Hello")
            #expect(recorder.pasted == ["Hello"])
        }
    }

    @Test func secureInputLeavesTheTextOnTheClipboard() async throws {
        await withInserter(secureInput: true) { inserter, recorder, pasteboard in
            await #expect(throws: TextInserterError.secureInput) {
                try await inserter.insert("Hello", method: .type)
            }
            #expect(recorder.typed.isEmpty)
            #expect(recorder.pasted.isEmpty)
            #expect(pasteboard.string(forType: .string) == "Hello")
        }
    }

    @Test func typingWithoutAccessibilityLeavesTheTextOnTheClipboard() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let typer = KeystrokeTextInserter(
            pasteboard: pasteboard, chunkDelay: .zero, isAccessibilityGranted: { false }, postChunk: { _ in true })

        await #expect(throws: TextInserterError.accessibilityNotGranted) {
            try await typer.insert("Hello")
        }
        #expect(pasteboard.string(forType: .string) == "Hello")
    }

    @Test func pasteIntoATextFieldRestoresTheClipboard() async throws {
        try await withInserter { inserter, recorder, pasteboard in
            pasteboard.clearContents()
            pasteboard.setString("older", forType: .string)
            try await inserter.insert("Hello", method: .paste)
            #expect(recorder.pasted == ["Hello"])
            #expect(pasteboard.string(forType: .string) == "older")
        }
    }

    @Test(arguments: [FocusState.otherElement, .unknown])
    func pasteIntoAnUnconfirmedFieldKeepsTheTextOnTheClipboard(_ focus: FocusState) async throws {
        try await withInserter(focus: focus) { inserter, recorder, pasteboard in
            pasteboard.clearContents()
            pasteboard.setString("older", forType: .string)
            try await inserter.insert("Hello", method: .paste)
            #expect(recorder.pasted == ["Hello"])
            #expect(pasteboard.string(forType: .string) == "Hello")
        }
    }

    @Test func terminalsThatDoNotReportAFieldAreStillTyped() async throws {
        try await withInserter(context: .unknown, focus: .otherElement) { inserter, recorder, _ in
            try await inserter.insert("Hello", method: .type)
            #expect(recorder.typed.joined() == " Hello")
        }
    }

    @Test(arguments: [InsertionMethod.paste, .type])
    func nothingFocusedLeavesTheTextOnTheClipboard(_ method: InsertionMethod) async throws {
        await withInserter(focus: .nothing) { inserter, recorder, pasteboard in
            pasteboard.clearContents()
            pasteboard.setString("older", forType: .string)
            await #expect(throws: TextInserterError.noFocusedField) {
                try await inserter.insert("Hello", method: method)
            }
            #expect(recorder.pasted.isEmpty)
            #expect(recorder.typed.isEmpty)
            #expect(pasteboard.string(forType: .string) == "Hello")
        }
    }

    @Test(arguments: [FocusState.otherElement, .unknown])
    func finderOutsideATextFieldGetsNoPaste(_ focus: FocusState) async throws {
        await withInserter(focus: focus, focusedApp: "com.apple.finder") { inserter, recorder, pasteboard in
            await #expect(throws: TextInserterError.noFocusedField) {
                try await inserter.insert("Hello", method: .paste)
            }
            #expect(recorder.pasted.isEmpty)
            #expect(recorder.typed.isEmpty)
            #expect(pasteboard.string(forType: .string) == "Hello")
        }
    }

    @Test func finderWithoutAccessibilitySaysAccessibilityIsOff() async throws {
        await withInserter(focus: .unknown, focusedApp: "com.apple.finder", accessibility: false) {
            inserter, recorder, pasteboard in
            await #expect(throws: TextInserterError.accessibilityNotGranted) {
                try await inserter.insert("Hello", method: .paste)
            }
            #expect(recorder.pasted.isEmpty)
            #expect(pasteboard.string(forType: .string) == "Hello")
        }
    }

    @Test func finderTextFieldsStillGetTheText() async throws {
        try await withInserter(focus: .textInput, focusedApp: "com.apple.finder") { inserter, recorder, _ in
            try await inserter.insert("Hello", method: .paste)
            #expect(recorder.pasted == ["Hello"])
        }
    }

    @Test func anotherAppsPanelInFrontOfFinderStillGetsTheText() async throws {
        try await withInserter(focus: .otherElement, focusedApp: "com.mitchellh.ghostty") { inserter, recorder, _ in
            try await inserter.insert("Hello", method: .paste)
            #expect(recorder.pasted == ["Hello"])
        }
    }
}
