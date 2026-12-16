// NuMacroKit/Sources/NuMacroKit/Body/TrendWeight.swift — smoothed weight trend that tolerates gaps between weigh-ins.
import Foundation

/// One point on the trend line: the day it belongs to and the smoothed weight in kg.
public struct TrendPoint: Equatable, Sendable {
    public let date: Date
    public let kg: Double

    public init(date: Date, kg: Double) {
        self.date = date
        self.kg = kg
    }
}

public enum TrendWeight {
    /// Collapses samples to one value per calendar day (averaging multiple weigh-ins), sorted oldest first.
    public static func dailyAverages(
        from samples: [WeightSample],
        calendar: Calendar = .current
    ) -> [TrendPoint] {
        var totals: [Date: (sum: Double, count: Double)] = [:]
        for sample in samples {
            let day = calendar.startOfDay(for: sample.date)
            let existing = totals[day] ?? (0, 0)
            totals[day] = (existing.sum + sample.kg, existing.count + 1)
        }
        return totals
            .map { TrendPoint(date: $0.key, kg: $0.value.sum / $0.value.count) }
            .sorted { $0.date < $1.date }
    }

    /// Smoothed trend where the first value is the first daily weight and later values move
    /// toward the latest weight by `1 - 0.9^d` for a gap of `d` days.
    public static func smooth(
        _ daily: [TrendPoint],
        calendar: Calendar = .current
    ) -> [TrendPoint] {
        let sorted = daily.sorted { $0.date < $1.date }
        guard let first = sorted.first else { return [] }
        var result: [TrendPoint] = [first]
        var trend = first.kg
        var previousDate = first.date
        for point in sorted.dropFirst() {
            let days = calendar.dateComponents([.day], from: previousDate, to: point.date).day ?? 0
            let gap = max(days, 0)
            let weight = 1 - pow(0.9, Double(gap))
            trend += weight * (point.kg - trend)
            result.append(TrendPoint(date: point.date, kg: trend))
            previousDate = point.date
        }
        return result
    }

    /// Daily averages followed by exponential smoothing.
    public static func trend(
        from samples: [WeightSample],
        calendar: Calendar = .current
    ) -> [TrendPoint] {
        smooth(dailyAverages(from: samples, calendar: calendar), calendar: calendar)
    }

    /// The most recent trend point, or `nil` when there are no weigh-ins.
    public static func latest(
        from samples: [WeightSample],
        calendar: Calendar = .current
    ) -> TrendPoint? {
        trend(from: samples, calendar: calendar).last
    }
}
