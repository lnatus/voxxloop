import SwiftUI

/// The pages of the settings window, in sidebar order.
enum SettingsTab: String, CaseIterable, Identifiable, Sendable {
    case general, modes, vocabulary, claude, speechModel, history

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .general: "General"
        case .modes: "Modes"
        case .vocabulary: "Vocabulary"
        case .claude: "Claude"
        case .speechModel: "Speech Model"
        case .history: "History"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .modes: "rectangle.stack.fill"
        case .vocabulary: "character.book.closed.fill"
        case .claude: "text.badge.checkmark"
        case .speechModel: "waveform"
        case .history: "clock.arrow.circlepath"
        }
    }
}
