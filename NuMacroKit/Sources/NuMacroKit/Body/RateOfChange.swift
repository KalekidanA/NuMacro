// NuMacroKit/Sources/NuMacroKit/Body/RateOfChange.swift — weekly rate of weight change from the trend line.
import Foundation

public enum RateOfChange {
    /// Least-squares slope of the trend line over the last `windowDays` days, converted to kg per week.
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

    /// Convenience: trend from raw weigh-ins, then weekly rate.
    public static func weeklyRate(
        samples: [WeightSample],
        calendar: Calendar = .current,
        windowDays: Int = 14
    ) -> Double? {
        let points = TrendWeight.trend(from: samples, calendar: calendar)
        return weeklyRate(trend: points, calendar: calendar, windowDays: windowDays)
    }
}
