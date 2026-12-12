import Testing

@testable import Voxxloop

struct FocusedTextReaderTests {
    private func state(_ role: String, selection: Bool, in app: String) -> FocusState {
        FocusedTextReader.state(role: role, hasSelectedTextRange: selection, app: app)
    }

    @Test func textRolesTakeText() {
        #expect(state("AXTextField", selection: false, in: "com.apple.finder") == .textInput)
        #expect(state("AXTextArea", selection: true, in: "com.mitchellh.ghostty") == .textInput)
    }

    @Test func otherElementsWithASelectionTakeText() {
        #expect(state("AXWebArea", selection: true, in: "com.google.Chrome") == .textInput)
    }

    @Test func finderDesktopIsNoTextFieldDespiteItsSelection() {
        #expect(state("AXGroup", selection: true, in: "com.apple.finder") == .otherElement)
    }

    @Test func elementsWithoutTextAreNoTextField() {
        #expect(state("AXButton", selection: false, in: "com.apple.Safari") == .otherElement)
    }
}
