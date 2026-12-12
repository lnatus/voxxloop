/// Which kept dictations the History tab shows.
enum HistoryFilter: Hashable, Sendable {
    case all
    /// Only those that cleanup changed.
    case cleanedUp
    /// Only those from one mode; the name is the one it had in the newest entry.
    case mode(id: String, name: String)

    func includes(_ entry: HistoryEntry) -> Bool {
        switch self {
        case .all: true
        case .cleanedUp: entry.wasCleanedUp
        case .mode(let id, _): entry.modeID == id
        }
    }
}
