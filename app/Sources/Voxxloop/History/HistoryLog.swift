import Foundation

/// The history on disk: one JSON object per line, oldest first, in the app's folder in
/// Application Support. A new dictation is appended, so the file is never rewritten
/// while dictating, however long the history grows.
struct HistoryLog: Sendable {
    let url: URL
    /// The file of earlier versions, a JSON array of the last 20 dictations, newest first.
    /// Moved into the log on the first read.
    let legacyURL: URL?

    static let standard = HistoryLog(
        url: folder.appending(path: "history.jsonl"), legacyURL: folder.appending(path: "history.json"))

    private static var folder: URL { URL.applicationSupportDirectory.appending(path: "voxxloop") }
    private static let newline = UInt8(ascii: "\n")

    /// Every entry once, oldest first. A line that cannot be read, such as one cut short
    /// when the Mac went off during a write, is skipped, and so is a repeated entry.
    func read() -> [HistoryEntry] {
        moveLegacyFile()
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        var skipped = 0
        var seen: Set<UUID> = []
        let entries = data.split(separator: Self.newline).compactMap { line -> HistoryEntry? in
            guard let entry = try? decoder.decode(HistoryEntry.self, from: line) else {
                skipped += 1
                return nil
            }
            return seen.insert(entry.id).inserted ? entry : nil
        }
        if skipped > 0 {
            Log.settings.error("Skipped \(skipped, privacy: .public) unreadable history lines")
        }
        return entries.sorted { $0.date < $1.date }
    }

    func append(_ entry: HistoryEntry) {
        append([entry])
    }

    func delete() {
        for file in [url, legacyURL].compactMap(\.self) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func append(_ entries: [HistoryEntry]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        do {
            var data = Data()
            for entry in entries {
                // JSON escapes line breaks inside strings, so an entry is always one line.
                data.append(try encoder.encode(entry))
                data.append(Self.newline)
            }
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard FileManager.default.fileExists(atPath: url.path) else {
                try data.write(to: url, options: .atomic)
                return
            }
            let handle = try FileHandle(forUpdating: url)
            defer { try? handle.close() }
            let end = try handle.seekToEnd()
            // A line cut short must not swallow the next one.
            if end > 0 {
                try handle.seek(toOffset: end - 1)
                if try handle.read(upToCount: 1) != Data([Self.newline]) {
                    data.insert(Self.newline, at: 0)
                }
                try handle.seekToEnd()
            }
            try handle.write(contentsOf: data)
        } catch {
            Log.settings.error("Could not write the history: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func moveLegacyFile() {
        guard let legacyURL, let data = try? Data(contentsOf: legacyURL) else { return }
        guard let old = try? JSONDecoder().decode([HistoryEntry].self, from: data) else {
            Log.settings.error("Could not read the old history file; it stays in place")
            return
        }
        append(old.reversed())
        try? FileManager.default.removeItem(at: legacyURL)
        Log.settings.info("Moved \(old.count, privacy: .public) history entries into the log")
    }
}
