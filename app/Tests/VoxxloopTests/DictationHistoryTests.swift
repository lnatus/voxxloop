import Foundation
import Testing

@testable import Voxxloop

@MainActor
struct DictationHistoryTests {
    /// A history on a log in a fresh temporary folder, which `defer` removes.
    private struct Setup {
        let defaults = UserDefaults(suiteName: "DictationHistoryTests-\(UUID())") ?? .standard
        let folder = FileManager.default.temporaryDirectory.appending(path: "DictationHistoryTests-\(UUID())")
        var log: HistoryLog {
            HistoryLog(url: folder.appending(path: "history.jsonl"), legacyURL: folder.appending(path: "history.json"))
        }

        @MainActor func history() -> DictationHistory {
            DictationHistory(defaults: defaults, log: log)
        }

        func remove() {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    private func makeHistoryInMemory() -> DictationHistory {
        DictationHistory(defaults: UserDefaults(suiteName: "DictationHistoryTests-\(UUID())") ?? .standard, log: nil)
    }

    @Test func offByDefaultAndKeepsNothing() {
        let setup = Setup()
        defer { setup.remove() }
        let history = setup.history()
        history.record(InsertedDictation(text: "Hello"))

        #expect(!history.isEnabled)
        #expect(history.entries.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: setup.log.url.path))
    }

    @Test func keepsEveryDictationNewestFirst() {
        let setup = Setup()
        defer { setup.remove() }
        let history = setup.history()
        history.isEnabled = true
        for number in 1...250 {
            history.record(InsertedDictation(text: "Dictation \(number)"))
        }

        #expect(history.entries.count == 250)
        #expect(history.entries.first?.text == "Dictation 250")
        #expect(setup.history().entries == history.entries)
    }

    @Test func switchingOffStopsRecordingAndKeepsWhatWasKept() {
        let setup = Setup()
        defer { setup.remove() }
        let history = setup.history()
        history.isEnabled = true
        history.record(InsertedDictation(text: "Hello"))
        history.isEnabled = false
        history.record(InsertedDictation(text: "Not kept"))

        #expect(history.entries.map(\.text) == ["Hello"])
        #expect(setup.history().entries == history.entries)
    }

    @Test func clearDeletesWhatWasKept() {
        let setup = Setup()
        defer { setup.remove() }
        let history = setup.history()
        history.isEnabled = true
        history.record(InsertedDictation(text: "Hello"))
        history.clear()

        #expect(history.entries.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: setup.log.url.path))
        #expect(setup.history().entries.isEmpty)
    }

    @Test func movesTheOldFileIntoTheLog() throws {
        let setup = Setup()
        defer { setup.remove() }
        try FileManager.default.createDirectory(at: setup.folder, withIntermediateDirectories: true)
        let old = #"""
            [{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"Newer","date":786000100},
             {"id":"7F9619FF-8B86-D011-B42D-00C04FC964FF","text":"Older","date":786000000}]
            """#
        try Data(old.utf8).write(to: try #require(setup.log.legacyURL))

        let history = setup.history()
        history.isEnabled = true
        history.record(InsertedDictation(text: "Newest"))

        #expect(history.entries.map(\.text) == ["Newest", "Newer", "Older"])
        #expect(history.entries.allSatisfy { !$0.wasCleanedUp })
        #expect(!FileManager.default.fileExists(atPath: try #require(setup.log.legacyURL).path))
        #expect(setup.history().entries == history.entries)
    }

    @Test func skipsALineCutShortAndKeepsTheNextOne() throws {
        let setup = Setup()
        defer { setup.remove() }
        let history = setup.history()
        history.isEnabled = true
        history.record(InsertedDictation(text: "First"))
        let handle = try FileHandle(forWritingTo: setup.log.url)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(#"{"id":"6F9619FF-8B86"#.utf8))
        try handle.close()

        let reopened = setup.history()
        reopened.record(InsertedDictation(text: "Second"))

        #expect(setup.history().entries.map(\.text) == ["Second", "First"])
    }

    @Test func keepsLineBreaksInsideOneEntry() {
        let setup = Setup()
        defer { setup.remove() }
        let history = setup.history()
        history.isEnabled = true
        history.record(InsertedDictation(text: "Line one\nLine two", transcript: "line one\nline two"))

        #expect(setup.history().entries == history.entries)
    }

    @Test func filtersByDateInterval() {
        let history = makeHistoryInMemory()
        history.isEnabled = true
        let day: TimeInterval = 86_400
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        history.record(InsertedDictation(text: "Before"), at: start - 1)
        history.record(InsertedDictation(text: "Inside"), at: start + day / 2)
        history.record(InsertedDictation(text: "At the end"), at: start + day)

        let interval = DateInterval(start: start, duration: day)
        #expect(history.entries(matching: "", filter: .all, in: interval).map(\.text) == ["Inside"])
        #expect(history.entries(matching: "", filter: .all, in: nil).count == 3)
    }

    @Test func keepsWhatWasSaidOnlyWhenCleanupChangedIt() {
        let history = makeHistoryInMemory()
        history.isEnabled = true
        history.record(
            InsertedDictation(text: "Hello, world.", transcript: "hello world", modeID: "email", modeName: "Email"))
        history.record(
            InsertedDictation(text: "ls -la", transcript: "ls -la", modeID: "terminal", modeName: "Terminal"))

        #expect(history.entries.map(\.transcript) == [nil, "hello world"])
        #expect(history.entries.map(\.modeName) == ["Terminal", "Email"])
    }

    @Test func searchFindsWhatWasSaidAndWhatWasInsertedIgnoringCaseAndAccents() {
        let history = makeHistoryInMemory()
        history.isEnabled = true
        history.record(InsertedDictation(text: "Das Café öffnet um neun.", transcript: "das cafe oeffnet um neun"))
        history.record(InsertedDictation(text: "Release notes are done."))

        #expect(history.entries(matching: "CAFE", filter: .all).count == 1)
        #expect(history.entries(matching: "oeffnet", filter: .all).count == 1)
        #expect(history.entries(matching: "  release ", filter: .all).map(\.text) == ["Release notes are done."])
        #expect(history.entries(matching: "", filter: .all).count == 2)
        #expect(history.entries(matching: "nothing like this", filter: .all).isEmpty)
    }

    @Test func filtersByCleanupAndMode() {
        let history = makeHistoryInMemory()
        history.isEnabled = true
        history.record(InsertedDictation(text: "Hi, Anna.", transcript: "hi anna", modeID: "email", modeName: "Mail"))
        history.record(InsertedDictation(text: "git status", modeID: "terminal", modeName: "Terminal"))
        history.record(InsertedDictation(text: "Thanks.", transcript: "thanks", modeID: "email", modeName: "Email"))

        #expect(
            history.filters == [
                .all, .cleanedUp, .mode(id: "email", name: "Email"), .mode(id: "terminal", name: "Terminal"),
            ])
        #expect(history.entries(matching: "", filter: .cleanedUp).map(\.text) == ["Thanks.", "Hi, Anna."])
        #expect(
            history.entries(matching: "", filter: .mode(id: "terminal", name: "Terminal")).map(\.text) == ["git status"]
        )
        #expect(
            history.entries(matching: "anna", filter: .mode(id: "email", name: "Email")).map(\.text) == ["Hi, Anna."])
    }

    @Test func readsAnEntryOnceEvenIfItWasMovedTwice() throws {
        let setup = Setup()
        defer { setup.remove() }
        let legacyURL = try #require(setup.log.legacyURL)
        try FileManager.default.createDirectory(at: setup.folder, withIntermediateDirectories: true)
        let old = #"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"Hello","date":786000000}]"#
        try Data(old.utf8).write(to: legacyURL)
        _ = setup.log.read()
        try Data(old.utf8).write(to: legacyURL)

        #expect(setup.history().entries.map(\.text) == ["Hello"])
    }
}
