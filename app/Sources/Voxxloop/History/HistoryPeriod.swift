import Foundation

/// The time span the History tab shows, in whole days of the user's calendar.
enum HistoryPeriod: Hashable, Sendable, CaseIterable {
    case anyTime
    case today
    case lastSevenDays
    case lastThirtyDays
    /// From the start of one day to the end of another, both included.
    case custom

    /// The span to show, or nil for all of it. `from` and `to` count only for `custom`,
    /// in either order.
    func interval(from: Date, to: Date, now: Date = .now, calendar: Calendar = .current) -> DateInterval? {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .anyTime:
            return nil
        case .today:
            return Self.days(from: today, to: today, calendar: calendar)
        case .lastSevenDays:
            return Self.days(
                from: calendar.date(byAdding: .day, value: -6, to: today) ?? today, to: today, calendar: calendar)
        case .lastThirtyDays:
            return Self.days(
                from: calendar.date(byAdding: .day, value: -29, to: today) ?? today, to: today, calendar: calendar)
        case .custom:
            let first = calendar.startOfDay(for: min(from, to))
            let last = calendar.startOfDay(for: max(from, to))
            return Self.days(from: first, to: last, calendar: calendar)
        }
    }

    /// From the start of `first` to the start of the day after `last`.
    private static func days(from first: Date, to last: Date, calendar: Calendar) -> DateInterval {
        let end = calendar.date(byAdding: .day, value: 1, to: last) ?? last
        return DateInterval(start: first, end: end)
    }
}
