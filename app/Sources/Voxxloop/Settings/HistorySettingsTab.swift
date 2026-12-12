import SwiftUI

struct HistorySettingsTab: View {
    /// How many matching entries are listed at first, and how many more each time.
    static let pageSize = 100

    let history: DictationHistory

    @State private var isConfirmingClear = false
    @State private var query = ""
    @State private var filter: HistoryFilter = .all
    @State private var period: HistoryPeriod = .anyTime
    @State private var from = Date.now
    @State private var to = Date.now
    @State private var visibleCount = HistorySettingsTab.pageSize
    @State private var isPickingRange = false

    var body: some View {
        @Bindable var history = history

        Form {
            Section {
                Toggle("Keep recent dictations", isOn: $history.isEnabled)
            } footer: {
                Text(
                    "Every dictation is kept, on this Mac only. Turning this off stops keeping new ones; the kept ones stay until you clear them."
                )
                .settingsFooter()
            }

            Section {
                if history.entries.isEmpty {
                    Text("No dictations kept.")
                        .foregroundStyle(.secondary)
                } else {
                    searchBar
                    let shown = history.entries(
                        matching: query, filter: filter, in: period.interval(from: from, to: to))
                    if shown.isEmpty {
                        Text("No matching dictations.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(shown.prefix(visibleCount)) { entry in
                        HistoryEntryRow(entry: entry)
                    }
                    if shown.count > visibleCount {
                        Button("Show More") { visibleCount += Self.pageSize }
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
        .onChange(of: history.filters) { _, filters in
            // A mode filter whose entries are gone would show nothing.
            if !filters.contains(filter) { filter = .all }
        }
        .onChange(of: query) { visibleCount = Self.pageSize }
        .onChange(of: filter) { visibleCount = Self.pageSize }
        .onChange(of: period) { visibleCount = Self.pageSize }
        .confirmationDialog("Clear the history?", isPresented: $isConfirmingClear) {
            Button("Clear History", role: .destructive) { history.clear() }
        } message: {
            Text("The kept dictations are deleted from this Mac.")
        }
    }

    /// The search field keeps its width: both menus next to it have a fixed one, and the
    /// date range opens in a popover instead of a row of its own.
    private var searchBar: some View {
        HStack {
            TextField("Search", text: $query, prompt: Text("Search"))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
            // Wide enough for "Gesamter Zeitraum" and a range across two months.
            periodMenu
                .frame(width: 210)
            Picker("Show", selection: $filter) {
                ForEach(history.filters, id: \.self) { filter in
                    switch filter {
                    case .all: Text("All Dictations").tag(filter)
                    case .cleanedUp: Text("Cleaned Up").tag(filter)
                    case .mode(_, let name): Text(verbatim: name).tag(filter)
                    }
                }
            }
            .labelsHidden()
            .frame(width: 150)
        }
    }

    private var periodMenu: some View {
        Menu {
            Picker("Period", selection: $period) {
                Text("Any Time").tag(HistoryPeriod.anyTime)
                Text("Today").tag(HistoryPeriod.today)
                Text("Last 7 Days").tag(HistoryPeriod.lastSevenDays)
                Text("Last 30 Days").tag(HistoryPeriod.lastThirtyDays)
            }
            .pickerStyle(.inline)
            .labelsHidden()
            Divider()
            Button("Date Range…") { isPickingRange = true }
        } label: {
            Text(periodTitle)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .popover(isPresented: $isPickingRange, arrowEdge: .bottom) {
            dateRange
        }
    }

    private var periodTitle: String {
        switch period {
        case .anyTime: String(localized: "Any Time")
        case .today: String(localized: "Today")
        case .lastSevenDays: String(localized: "Last 7 Days")
        case .lastThirtyDays: String(localized: "Last 30 Days")
        case .custom:
            if Calendar.current.isDate(from, inSameDayAs: to) {
                from.formatted(date: .abbreviated, time: .omitted)
            } else {
                (min(from, to)..<max(from, to)).formatted(date: .abbreviated, time: .omitted)
            }
        }
    }

    private var dateRange: some View {
        Form {
            DatePicker("From", selection: $from, displayedComponents: .date)
            DatePicker("To", selection: $to, displayedComponents: .date)
        }
        .padding(16)
        .frame(width: 260)
        .onAppear { period = .custom }
        .onChange(of: from) { period = .custom }
        .onChange(of: to) { period = .custom }
    }
}
