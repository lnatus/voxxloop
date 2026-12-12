/// A dictation that reached the user, for the history: the text that was inserted or
/// left on the clipboard, what was said, and the mode it ran in.
struct InsertedDictation: Equatable, Sendable {
    var text: String
    /// The transcript before cleanup; the same as `text` when cleanup did not run.
    var transcript: String
    var modeID: String?
    var modeName: String?

    init(text: String, transcript: String? = nil, modeID: String? = nil, modeName: String? = nil) {
        self.text = text
        self.transcript = transcript ?? text
        self.modeID = modeID
        self.modeName = modeName
    }
}
