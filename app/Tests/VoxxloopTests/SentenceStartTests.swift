import Testing

@testable import Voxxloop

struct SentenceStartTests {
    @Test(
        .enabled(if: GermanTagging.isAvailable),
        arguments: [
            ("Wir sehen uns ", "Aber nur kurz.", "aber nur kurz."),
            ("Hallo Anna, ", "Ich komme morgen.", "ich komme morgen."),
            ("Ich komme ", "Morgen um zehn.", "morgen um zehn."),
            ("we met at noon", "And then we left.", "and then we left."),
            ("Liste; ", "Weil es regnet.", "weil es regnet."),
        ])
    func lowercasesAWordThatContinuesTheSentence(_ before: String, _ text: String, _ expected: String) {
        #expect(SentenceStart.adjust(text, after: .after(before)) == expected)
    }

    @Test(arguments: [
        ("Das passt. ", "Ich komme."),
        ("Wirklich? ", "Ich komme."),
        ("Liebe Grüße\n", "Ich komme."),
        ("Hinweis: ", "Bitte bis Freitag."),
        ("Hallo ", "Anna kommt auch."),
        ("Ich wohne in ", "Berlin seit Jahren."),
        ("Bitte bringen ", "Sie die Unterlagen mit."),
        ("and then ", "I will come."),
        ("we flew to the ", "USA last week."),
        ("Er sagte (", "Ich komme)."),
    ])
    func keepsTheCapitalWhereItBelongs(_ before: String, _ text: String) {
        #expect(SentenceStart.adjust(text, after: .after(before)) == text)
    }

    @Test(arguments: [CursorContext.atStart, .unknown])
    func leavesTextAloneWithoutKnownTextBefore(_ context: CursorContext) {
        #expect(SentenceStart.adjust("Aber nur kurz.", after: context) == "Aber nur kurz.")
    }
}
