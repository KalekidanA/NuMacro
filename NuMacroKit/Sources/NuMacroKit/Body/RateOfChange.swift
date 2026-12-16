// NuMacroKit/Sources/NuMacroKit/Body/RateOfChange.swift — weekly rate of weight change from a 14-day regression.
import Foundation

/// A measured rate and how many days of weigh-ins stand behind it.
public struct ObservedRate: Equatable, Sendable {
    public let kgPerWeek: Double
    /// Days from the first to the last weigh-in, counting both.
    public let days: Int

    public init(kgPerWeek: Double, days: Int) {
        self.kgPerWeek = kgPerWeek
        self.days = days
    }
}

public enum RateOfChange {
    /// Weigh-ins must cover at least this many days of the window to count as an observed rate.
    public static let minimumSpanDays = 10

    /// Least-squares slope of the points over the last `windowDays` days, converted to kg per week.
    /// Returns `nil` when there are fewer than 7 points in the window or no spread in days.
    public static func weeklyRate(
        trend: [TrendPoint],
        calendar: Calendar = .current,
        windowDays: Int = 14
    ) -> Double? {
        let sorted = trend.sorted { $0.date < $1.date }
        guard let last = sorted.last else { return nil }
        let lastDay = calendar.startOfDay(for: last.date)
        guard let firstDay = calendar.date(byAdding: .day, value: -(windowDays - 1), to: lastDay) else {
            return nil
        }
        let window = sorted.filter { calendar.startOfDay(for: $0.date) >= firstDay }
        guard window.count >= 7 else { return nil }

        let origin = calendar.startOfDay(for: window[0].date)
        let xs = window.map { point -> Double in
            let day = calendar.startOfDay(for: point.date)
            return Double(calendar.dateComponents([.day], from: origin, to: day).day ?? 0)
        }
        let ys = window.map(\.kg)
        let count = Double(window.count)
        let meanX = xs.reduce(0, +) / count
        let meanY = ys.reduce(0, +) / count

        var numerator = 0.0
        var denominator = 0.0
        for (x, y) in zip(xs, ys) {
            let dx = x - meanX
            numerator += dx * (y - meanY)
            denominator += dx * dx
        }
        guard denominator > 0 else { return nil }
        return numerator / denominator * 7
    }

    /// Weekly rate from raw weigh-ins. This regresses the daily averages, not the smoothed trend:
    /// the trend lags for its first weeks and would report under half of a new user's real rate.
    public static func weeklyRate(
        samples: [WeightSample],
        calendar: Calendar = .current,
        windowDays: Int = 14
    ) -> Double? {
        let points = TrendWeight.dailyAverages(from: samples, calendar: calendar)
        return weeklyRate(trend: points, calendar: calendar, windowDays: windowDays)
    }

    /// The rate used for coaching decisions and projections, or `nil` when the last 14 days
    /// hold fewer than 7 weigh-in days or cover fewer than `minimumSpanDays` days.
    public static func observed(
        samples: [WeightSample],
        calendar: Calendar = .current
    ) -> ObservedRate? {
        let daily = TrendWeight.dailyAverages(from: samples, calendar: calendar)
        guard let first = daily.first, let last = daily.last,
              let rate = weeklyRate(trend: daily, calendar: calendar),
              let windowStart = calendar.date(byAdding: .day, value: -13, to: last.date),
              let firstInWindow = daily.first(where: { $0.date >= windowStart })
        else { return nil }

        func span(from start: Date) -> Int {
            (calendar.dateComponents([.day], from: start, to: last.date).day ?? 0) + 1
        }
        guard span(from: firstInWindow.date) >= minimumSpanDays else { return nil }
        return ObservedRate(kgPerWeek: rate, days: span(from: first.date))
    }
}
