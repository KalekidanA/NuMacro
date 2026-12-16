// NuMacroKit/Tests/NuMacroKitTests/ProjectionTests.swift — exact checks for the three-path projection.
import Foundation
import Testing
@testable import NuMacroKit

private let tolerance = 1e-9

@Test func zeroAdherenceMatchesNoChange() {
    let points = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 12,
        targetKgPerWeek: -0.4,
        adherence: 0
    )
    #expect(points.count == 13)
    #expect(points[0].week == 0)
    for point in points {
        #expect(abs(point.yourPaceKg - point.noChangeKg) < tolerance)
    }
}

@Test func fullAdherenceMatchesFullPlan() {
    let points = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 12,
        targetKgPerWeek: 0.4,
        adherence: 1
    )
    for point in points {
        #expect(abs(point.yourPaceKg - point.fullPlanKg) < tolerance)
    }
}

@Test func halfAdherenceWeekTen() {
    let points = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 10,
        targetKgPerWeek: 0.4,
        adherence: 0.5
    )
    let weekTen = points[10]
    #expect(weekTen.week == 10)
    #expect(abs(weekTen.yourPaceKg - 82.0) < tolerance)
    #expect(abs(points[0].yourPaceKg - 80.0) < tolerance)
}

@Test func gainGoalLinesAreOrdered() {
    let points = ThreePathProjection.project(
        startWeightKg: 70,
        weeks: 15,
        targetKgPerWeek: 0.4,
        baselineKgPerWeek: 0,
        adherence: 0.5
    )
    for point in points {
        #expect(point.noChangeKg <= point.yourPaceKg)
        #expect(point.yourPaceKg <= point.fullPlanKg)
    }
}

@Test func observedRateBlendsHalfAndHalfAfterFourteenDays() {
    let points = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 4,
        targetKgPerWeek: 0.4,
        baselineKgPerWeek: 0,
        adherence: 1,
        observedKgPerWeek: 0.2,
        observedDays: 14
    )
    // Planned pace = 0.4, observed = 0.2, blended = 0.3.
    #expect(abs(points[4].yourPaceKg - 81.2) < tolerance)
}

@Test func observedRateIgnoredBeforeFourteenDays() {
    let points = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 4,
        targetKgPerWeek: 0.4,
        baselineKgPerWeek: 0,
        adherence: 1,
        observedKgPerWeek: 0.2,
        observedDays: 13
    )
    #expect(abs(points[4].yourPaceKg - 81.6) < tolerance)
}

@Test func adherenceIsClamped() {
    let high = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 5,
        targetKgPerWeek: 0.4,
        adherence: 1.5
    )
    #expect(abs(high[5].yourPaceKg - 82.0) < tolerance)

    let low = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 5,
        targetKgPerWeek: 0.4,
        adherence: -0.5
    )
    #expect(abs(low[5].yourPaceKg - 80.0) < tolerance)
}

@Test func baselineDrivesNoChangeLine() {
    let points = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 10,
        targetKgPerWeek: -0.4,
        baselineKgPerWeek: 0.1,
        adherence: 0.5
    )
    #expect(abs(points[10].noChangeKg - 81.0) < tolerance)
    // Rate = 0.1 + 0.5 * (-0.4 - 0.1) = -0.15.
    #expect(abs(points[10].yourPaceKg - 78.5) < tolerance)
    #expect(abs(points[10].fullPlanKg - 76.0) < tolerance)
}

@Test func projectionIsDeterministic() {
    let first = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 8,
        targetKgPerWeek: -0.5,
        adherence: 0.75,
        observedKgPerWeek: -0.3,
        observedDays: 20
    )
    let second = ThreePathProjection.project(
        startWeightKg: 80,
        weeks: 8,
        targetKgPerWeek: -0.5,
        adherence: 0.75,
        observedKgPerWeek: -0.3,
        observedDays: 20
    )
    #expect(first == second)
    #expect(first.count == 9)
}
