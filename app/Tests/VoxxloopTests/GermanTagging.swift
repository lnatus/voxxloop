import NaturalLanguage

/// Whether this Mac has the German word classes `SentenceStart` needs. Without them,
/// as on GitHub's macOS runners, German words keep their capital, and the tests that
/// expect them in lowercase are skipped.
enum GermanTagging {
    static var isAvailable: Bool {
        NLTagger.availableTagSchemes(for: .word, language: .german).contains(.lexicalClass)
    }
}
