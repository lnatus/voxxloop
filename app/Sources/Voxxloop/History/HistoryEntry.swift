import Foundation

/// One inserted dictation, kept only while history is on.
struct HistoryEntry: Codable, Equatable, Sendable, Identifiable {
    var id = UUID()
    /// The text that was inserted, after cleanup.
    var text: String
    /// What was said, kept only when cleanup changed it. Entries kept before there was
    /// a transcript have none.
    var transcript: String?
    /// The mode the dictation ran in, with its name at the time.
    var modeID: String?
    var modeName: String?
    var date: Date

    var wasCleanedUp: Bool { transcript != nil }
}
