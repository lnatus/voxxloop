import Foundation
import Observation

/// Every kept dictation, for the History settings tab and the Recent menu: what was
/// inserted and, when cleanup changed it, what was said. Recording is off by default;
/// when on, every dictation is kept, in a file on this Mac only (`HistoryLog`). Switching
/// it off stops recording and keeps what is there; only `clear()` deletes it.
@MainActor
@Observable
final class DictationHistory {
    private static let enabledKey = "historyEnabled"

    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Self.enabledKey) }
    }

    /// Newest first.
    private(set) var entries: [HistoryEntry]

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let log: HistoryLog?

    init(defaults: UserDefaults = .standard, log: HistoryLog? = .standard) {
        self.defaults = defaults
        self.log = log
        self.isEnabled = defaults.bool(forKey: Self.enabledKey)
        self.entries = (log?.read() ?? []).reversed()
    }

    func record(_ dictation: InsertedDictation, at date: Date = .now) {
        guard isEnabled else { return }
        let entry = HistoryEntry(
            text: dictation.text,
            transcript: dictation.transcript == dictation.text ? nil : dictation.transcript,
            modeID: dictation.modeID,
            modeName: dictation.modeName,
            date: date)
        entries.insert(entry, at: 0)
        log?.append(entry)
    }

    /// The kept entries from the interval that pass the filter and contain the query in
    /// what was said or in what was inserted, ignoring case and accents. Newest first.
    func entries(matching query: String, filter: HistoryFilter, in interval: DateInterval? = nil) -> [HistoryEntry] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.filter { entry in
            if let interval, entry.date < interval.start || entry.date >= interval.end { return false }
            guard filter.includes(entry) else { return false }
            guard !query.isEmpty else { return true }
            return entry.text.localizedStandardContains(query)
                || entry.transcript?.localizedStandardContains(query) == true
        }
    }

    /// The filters that fit the kept entries: all, cleaned up if any were, and each mode
    /// that occurs, by its newest name.
    var filters: [HistoryFilter] {
        var filters: [HistoryFilter] = [.all]
        if entries.contains(where: \.wasCleanedUp) {
            filters.append(.cleanedUp)
        }
        var seen: Set<String> = []
        for entry in entries {
            guard let id = entry.modeID, let name = entry.modeName, seen.insert(id).inserted else { continue }
            filters.append(.mode(id: id, name: name))
        }
        return filters
    }

    func clear() {
        entries = []
        log?.delete()
    }
}
