import AppKit
import ApplicationServices

/// Reads what is before the cursor in the focused text field of the frontmost app,
/// through the Accessibility API.
enum FocusedTextReader {
    /// How long to wait for an app that does not answer.
    private static let timeout: Float = 0.15

    /// Roles that take typed text.
    private static let textRoles: Set<String> = [
        kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole, "AXSearchField",
    ]

    /// The bundle ID of the app that owns the focused element. That is not always the
    /// frontmost app: a non-activating panel of another app can have keyboard focus.
    /// Falls back to the frontmost app when no focused element can be read.
    @MainActor
    static func focusedAppBundleID() -> String? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, timeout)
        var pid: pid_t = 0
        if let focused = copyAttribute(kAXFocusedUIElementAttribute, of: systemWide),
            CFGetTypeID(focused) == AXUIElementGetTypeID(),
            AXUIElementGetPid(unsafeDowncast(focused, to: AXUIElement.self), &pid) == .success,
            let app = NSRunningApplication(processIdentifier: pid)
        {
            return app.bundleIdentifier
        }
        return NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }

    @MainActor
    static func focusState() -> FocusState {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, timeout)

        var focused: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focused)
        switch error {
        case .success:
            break
        case .noValue:
            Log.insertion.info("Nothing focused")
            return .nothing
        default:
            Log.insertion.info("Focus unknown: AX error \(error.rawValue, privacy: .public)")
            return .unknown
        }
        guard let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return .nothing }
        let element = unsafeDowncast(focused, to: AXUIElement.self)

        let role = copyAttribute(kAXRoleAttribute, of: element) as? String ?? ""
        var pid: pid_t = 0
        AXUIElementGetPid(element, &pid)
        let app = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
        let hasSelection = copyAttribute(kAXSelectedTextRangeAttribute, of: element) != nil
        let state = state(role: role, hasSelectedTextRange: hasSelection, app: app)
        let kind = state == .textInput ? "text field" : "no text field"
        Log.insertion.info(
            "Focused \(kind, privacy: .public): \(role, privacy: .public) in \(app ?? "unknown", privacy: .public)")
        return state
    }

    /// Whether a focused element takes text. A text role always does. Any other element
    /// with a text selection does too, as terminals and web editors report one, except in
    /// the apps that only take text in real text fields: the Finder desktop reports a
    /// selection, and a paste there makes a file.
    static func state(role: String, hasSelectedTextRange: Bool, app: String?) -> FocusState {
        if textRoles.contains(role) { return .textInput }
        if hasSelectedTextRange, !SystemTextInserter.textFieldOnlyApps.contains(app ?? "") { return .textInput }
        return .otherElement
    }

    @MainActor
    static func cursorContext() -> CursorContext {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, timeout)

        guard
            let focused = copyAttribute(kAXFocusedUIElementAttribute, of: systemWide),
            CFGetTypeID(focused) == AXUIElementGetTypeID()
        else { return .unknown }
        let element = unsafeDowncast(focused, to: AXUIElement.self)

        guard
            let rangeValue = copyAttribute(kAXSelectedTextRangeAttribute, of: element),
            CFGetTypeID(rangeValue) == AXValueGetTypeID()
        else { return .unknown }
        var selection = CFRange()
        guard AXValueGetValue(unsafeDowncast(rangeValue, to: AXValue.self), .cfRange, &selection) else {
            return .unknown
        }
        guard selection.location > 0 else { return .atStart }

        if let before = textBefore(selection.location, in: element), !before.isEmpty {
            return .after(before)
        }
        return .unknown
    }

    /// How much of the text before the cursor is read: enough to see where the
    /// sentence stands, little enough to stay fast.
    static let contextLength = 40

    /// Up to `contextLength` UTF-16 units before the offset `location`.
    private static func textBefore(_ location: CFIndex, in element: AXUIElement) -> String? {
        let length = min(location, contextLength)
        var range = CFRange(location: location - length, length: length)
        if let rangeValue = AXValueCreate(.cfRange, &range) {
            var result: CFTypeRef?
            let error = AXUIElementCopyParameterizedAttributeValue(
                element, kAXStringForRangeParameterizedAttribute as CFString, rangeValue, &result)
            if error == .success, let string = result as? String, !string.isEmpty {
                return string
            }
        }

        // Not every app supports the parameterised attribute; fall back to the whole value.
        guard let value = copyAttribute(kAXValueAttribute, of: element) as? String else { return nil }
        let utf16 = value.utf16
        guard location <= utf16.count,
            let end = utf16.index(utf16.startIndex, offsetBy: location, limitedBy: utf16.endIndex),
            let start = utf16.index(end, offsetBy: -length, limitedBy: utf16.startIndex),
            let endIndex = String.Index(end, within: value)
        else { return nil }
        // A start inside a surrogate pair moves to the next whole character.
        let startIndex = String.Index(start, within: value) ?? value.index(after: start)
        return String(value[startIndex..<endIndex])
    }

    private static func copyAttribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }
}
