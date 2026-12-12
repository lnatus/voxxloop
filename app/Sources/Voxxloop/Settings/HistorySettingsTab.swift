import SwiftUI

struct HistorySettingsTab: View {
    let history: DictationHistory

    @State private var isConfirmingClear = false

    var body: some View {
        @Bindable var history = history

        Form {
            Section {
                Toggle("Keep recent dictations", isOn: $history.isEnabled)
            } footer: {
                Text(
                    "Kept on this Mac only, the last \(DictationHistory.limit). Turning this off stops keeping new ones; the kept ones stay until you clear them."
                )
                .settingsFooter()
            }

            Section {
                if history.entries.isEmpty {
                    Text("No dictations kept.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(history.entries) { entry in
                        HistoryEntryRow(entry: entry)
                    }
                }
            } header: {
                Text("Recent Dictations")
            }

            Section {
                Button("Clear History…", role: .destructive) { isConfirmingClear = true }
                    .disabled(history.entries.isEmpty)
            }
        }
        .formStyle(.grouped)
        .settingsPage()
        .confirmationDialog("Clear the history?", isPresented: $isConfirmingClear) {
            Button("Clear History", role: .destructive) { history.clear() }
        } message: {
            Text("The kept dictations are deleted from this Mac.")
        }
    }
}
