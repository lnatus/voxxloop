import Foundation
import Observation

/// The last dictations, for the History settings tab and the Recent menu. Recording is
/// off by default; when on, entries are kept as a JSON file on this Mac only. Switching
/// it off stops recording and keeps what is there; only `clear()` deletes it.
@MainActor
@Observable
final class DictationHistory {
    static let limit = 20
    private static let enabledKey = "historyEnabled"

    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Self.enabledKey) }
    }

    /// Newest first.
    private(set) var entries: [HistoryEntry]

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let file: JSONFile<[HistoryEntry]>?

    init(defaults: UserDefaults = .standard, file: JSONFile<[HistoryEntry]>? = .named("history.json")) {
        self.defaults = defaults
        self.file = file
        self.isEnabled = defaults.bool(forKey: Self.enabledKey)
        self.entries = file?.read() ?? []
    }

    func record(_ text: String, at date: Date = .now) {
        guard isEnabled else { return }
        entries.insert(HistoryEntry(text: text, date: date), at: 0)
        if entries.count > Self.limit {
            entries.removeLast(entries.count - Self.limit)
        }
        file?.write(entries)
    }

    func clear() {
        entries = []
        file?.delete()
    }
}
