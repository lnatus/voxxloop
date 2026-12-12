import Foundation
import Testing

@testable import Voxxloop

struct HistoryPeriodTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .gmt
        return calendar
    }

    private func date(_ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)) ?? .distantPast
    }

    @Test func anyTimeHasNoInterval() {
        #expect(HistoryPeriod.anyTime.interval(from: date(1), to: date(2), now: date(12), calendar: calendar) == nil)
    }

    @Test func todayIsTheWholeDay() {
        let interval = HistoryPeriod.today.interval(from: .now, to: .now, now: date(12, 15), calendar: calendar)
        #expect(interval == DateInterval(start: date(12, 0), end: date(13, 0)))
    }

    @Test func lastSevenDaysIncludeToday() {
        let interval = HistoryPeriod.lastSevenDays.interval(from: .now, to: .now, now: date(12, 15), calendar: calendar)
        #expect(interval == DateInterval(start: date(6, 0), end: date(13, 0)))
    }

    @Test func lastThirtyDaysIncludeToday() {
        let interval = HistoryPeriod.lastThirtyDays.interval(
            from: .now, to: .now, now: date(30, 15), calendar: calendar)
        #expect(interval == DateInterval(start: date(1, 0), end: date(31, 0)))
    }

    @Test func customRangeTakesBothWholeDaysInEitherOrder() {
        let forward = HistoryPeriod.custom.interval(from: date(3, 18), to: date(5, 9), calendar: calendar)
        let backward = HistoryPeriod.custom.interval(from: date(5, 9), to: date(3, 18), calendar: calendar)
        #expect(forward == DateInterval(start: date(3, 0), end: date(6, 0)))
        #expect(backward == forward)
    }
}
