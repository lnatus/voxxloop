import SwiftUI

/// One kept dictation in the History tab: when and in which mode, what was said if
/// cleanup changed it, the inserted text, and a copy button for that text.
struct HistoryEntryRow: View {
    let entry: HistoryEntry

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                    if let mode = entry.modeName {
                        Text(verbatim: "·")
                        Text(verbatim: mode)
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)

                if let transcript = entry.transcript {
                    labelled("Spoken", transcript)
                        .foregroundStyle(.secondary)
                    labelled("Cleaned Up", entry.text)
                } else {
                    Text(entry.text)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Button {
                ClipboardFallback.leave(entry.text, on: .general)
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .buttonStyle(.borderless)
            .help("Copy")
        }
    }

    private func labelled(_ label: LocalizedStringKey, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(text)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
