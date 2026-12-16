// NuMacroKit/Tests/NuMacroKitTests/TrendTests.swift — exact checks for trend weight and rate of change.
import Foundation
import Testing
@testable import NuMacroKit

private let tolerance = 1e-9

private var utcCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    return calendar
}

private func day(_ offset: Int) -> Date {
    let calendar = utcCalendar
    let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 8)) ?? .distantPast
    return calendar.date(byAdding: .day, value: offset, to: start) ?? .distantPast
}

@Test func nextDayTrendMovesOneTenth() {
    let samples = [
        WeightSample(date: day(0), kg: 80),
        WeightSample(date: day(1), kg: 81),
    ]
    let trend = TrendWeight.trend(from: samples, calendar: utcCalendar)
    #expect(trend.count == 2)
    #expect(abs(trend[0].kg - 80) < tolerance)
    #expect(abs(trend[1].kg - 80.1) < tolerance)
}

@Test func threeDayGapTrend() {
    let samples = [
        WeightSample(date: day(0), kg: 80),
        WeightSample(date: day(3), kg: 81),
    ]
    let trend = TrendWeight.trend(from: samples, calendar: utcCalendar)
    #expect(abs(trend[1].kg - 80.271) < 1e-9)
}

@Test func sameDaySamplesAreAveragedAndSorted() {
    let samples = [
        WeightSample(date: day(1), kg: 82),
        WeightSample(date: day(0), kg: 80),
        WeightSample(date: day(0), kg: 81),
    ]
    let daily = TrendWeight.dailyAverages(from: samples, calendar: utcCalendar)
    #expect(daily.count == 2)
    #expect(abs(daily[0].kg - 80.5) < tolerance)
    #expect(abs(daily[1].kg - 82) < tolerance)
}

@Test func constantWeightHasZeroRate() {
    let samples = (0..<14).map { WeightSample(date: day($0), kg: 80) }
    let rate = RateOfChange.weeklyRate(samples: samples, calendar: utcCalendar)
    #expect(rate != nil)
    #expect(abs((rate ?? 0) - 0) < tolerance)
}

@Test func risingTrendRateIsPointThreeFive() {
    let points = (0..<14).map {
        TrendPoint(date: day($0), kg: 80 + 0.05 * Double($0))
    }
    let rate = RateOfChange.weeklyRate(trend: points, calendar: utcCalendar)
    #expect(rate != nil)
    #expect(abs((rate ?? 0) - 0.35) < 1e-9)
}

@Test func rateNeedsSevenPoints() {
    let points = (0..<6).map {
        TrendPoint(date: day($0), kg: 80 + 0.05 * Double($0))
    }
    #expect(RateOfChange.weeklyRate(trend: points, calendar: utcCalendar) == nil)
    #expect(RateOfChange.weeklyRate(trend: [], calendar: utcCalendar) == nil)
}
