// NuMacroKit/Tests/NuMacroKitTests/AdjusterTests.swift — exact checks for the weekly calorie adjuster.
import Foundation
import Testing
@testable import NuMacroKit

private func adjust(
    direction: Int,
    target: Double,
    actual: Double?,
    weighIns: Int = 7,
    adherent: Int? = 7,
    currentOffset: Int = 0,
    week: Int = 2,
    lastAdjusted: Int? = 1,
    bodyWeight: Double? = nil
) -> WeeklyAdjustment {
    WeeklyAdjuster.adjust(
        direction: direction,
        targetKgPerWeek: target,
        actualKgPerWeek: actual,
        weighInsLast7Days: weighIns,
        adherentDaysLast7: adherent,
        currentOffsetKcal: currentOffset,
        weekIndex: week,
        lastAdjustedWeekIndex: lastAdjusted,
        bodyWeightKg: bodyWeight
    )
}

@Test func adjusterIsIdempotentWithinAWeek() {
    let result = adjust(
        direction: 1,
        target: 0.4,
        actual: -0.2,
        currentOffset: 100,
        week: 5,
        lastAdjusted: 5
    )
    #expect(result == WeeklyAdjustment(offsetKcal: 100, reason: .alreadyAdjusted))
}

@Test func adjusterNeedsEnoughWeighIns() {
    let result = adjust(direction: 1, target: 0.4, actual: -0.2, weighIns: 3, currentOffset: 50)
    #expect(result == WeeklyAdjustment(offsetKcal: 50, reason: .needMoreWeighIns))
}

@Test func adjusterMovesTowardGoalWhenGoingWrongWay() {
    // Gain goal, losing weight: add 150 kcal.
    let gain = adjust(direction: 1, target: 0.4, actual: -0.1)
    #expect(gain == WeeklyAdjustment(offsetKcal: 150, reason: .movingWrongWay))

    // Loss goal, gaining weight: remove 150 kcal.
    let loss = adjust(direction: -1, target: 0.5, actual: 0.2)
    #expect(loss == WeeklyAdjustment(offsetKcal: -150, reason: .movingWrongWay))
}

@Test func adjusterAddsFoodWhenProgressBelowHalf() {
    // Gain 0.1 of 0.4 kg/week = 25% progress.
    let gain = adjust(direction: 1, target: 0.4, actual: 0.1, currentOffset: 50)
    #expect(gain == WeeklyAdjustment(offsetKcal: 150, reason: .progressingSlowly))

    // Loss 0.2 of 0.5 kg/week = 40% progress: remove 100 kcal.
    let loss = adjust(direction: -1, target: 0.5, actual: -0.2, currentOffset: -50)
    #expect(loss == WeeklyAdjustment(offsetKcal: -150, reason: .progressingSlowly))
}

@Test func adjusterEasesOffWhenProgressAboveOneAndAHalf() {
    // Gain 0.8 of 0.4 kg/week = 200% progress: remove 100 kcal.
    let gain = adjust(direction: 1, target: 0.4, actual: 0.8, currentOffset: 200)
    #expect(gain == WeeklyAdjustment(offsetKcal: 100, reason: .progressingQuickly))

    // Loss 0.9 of 0.5 kg/week = 180% progress: add 100 kcal back.
    let loss = adjust(direction: -1, target: 0.5, actual: -0.9, currentOffset: -300)
    #expect(loss == WeeklyAdjustment(offsetKcal: -200, reason: .progressingQuickly))
}

@Test func adjusterHoldsWhenOnTrack() {
    let gain = adjust(direction: 1, target: 0.4, actual: 0.4, currentOffset: 100)
    #expect(gain == WeeklyAdjustment(offsetKcal: 100, reason: .onTrack))

    let loss = adjust(direction: -1, target: 0.5, actual: -0.5, currentOffset: -200)
    #expect(loss == WeeklyAdjustment(offsetKcal: -200, reason: .onTrack))

    // Boundary: exactly 0.5x and 1.5x progress hold.
    let lowEdge = adjust(direction: 1, target: 0.4, actual: 0.2, currentOffset: 75)
    #expect(lowEdge == WeeklyAdjustment(offsetKcal: 75, reason: .onTrack))
    let highEdge = adjust(direction: 1, target: 0.4, actual: 0.6, currentOffset: 75)
    #expect(highEdge == WeeklyAdjustment(offsetKcal: 75, reason: .onTrack))
}

@Test func adjusterCorrectsMaintainDrift() {
    // 80 kg band = 0.08 kg/week.
    let gaining = adjust(direction: 0, target: 0, actual: 0.2, currentOffset: 0, bodyWeight: 80)
    #expect(gaining == WeeklyAdjustment(offsetKcal: -100, reason: .maintainCorrection))

    let losing = adjust(direction: 0, target: 0, actual: -0.2, currentOffset: 100, bodyWeight: 80)
    #expect(losing == WeeklyAdjustment(offsetKcal: 200, reason: .maintainCorrection))

    let steady = adjust(direction: 0, target: 0, actual: 0.05, currentOffset: 100, bodyWeight: 80)
    #expect(steady == WeeklyAdjustment(offsetKcal: 100, reason: .onTrack))
}

@Test func adjusterAdherenceGateBlocksEatingMore() {
    // Gain goal wants +100 but only 4 adherent days.
    let gain = adjust(direction: 1, target: 0.4, actual: 0.1, adherent: 4, currentOffset: 50)
    #expect(gain == WeeklyAdjustment(offsetKcal: 50, reason: .eatThePlanFirst))

    // Loss goal wants -100 but only 3 adherent days.
    let loss = adjust(direction: -1, target: 0.5, actual: -0.2, adherent: 3, currentOffset: -50)
    #expect(loss == WeeklyAdjustment(offsetKcal: -50, reason: .eatThePlanFirst))
}

@Test func adjusterAdherenceGateAllowsEasingOff() {
    // Progress is too fast: easing off removes food on a gain goal even with low adherence.
    let gain = adjust(direction: 1, target: 0.4, actual: 0.8, adherent: 2, currentOffset: 200)
    #expect(gain == WeeklyAdjustment(offsetKcal: 100, reason: .progressingQuickly))

    // Loss goal too fast: adding food back is allowed with low adherence.
    let loss = adjust(direction: -1, target: 0.5, actual: -0.9, adherent: 2, currentOffset: -300)
    #expect(loss == WeeklyAdjustment(offsetKcal: -200, reason: .progressingQuickly))
}

@Test func adjusterClampsOffsetsToBounds() {
    // Gain goal upper bound +600.
    let gainHigh = adjust(direction: 1, target: 0.4, actual: -0.1, currentOffset: 550)
    #expect(gainHigh == WeeklyAdjustment(offsetKcal: 600, reason: .movingWrongWay))

    // Gain goal lower bound -300.
    let gainLow = adjust(direction: 1, target: 0.4, actual: 0.9, currentOffset: -250)
    #expect(gainLow == WeeklyAdjustment(offsetKcal: -300, reason: .progressingQuickly))

    // Loss goal lower bound -600.
    let lossLow = adjust(direction: -1, target: 0.5, actual: 0.1, currentOffset: -550)
    #expect(lossLow == WeeklyAdjustment(offsetKcal: -600, reason: .movingWrongWay))

    // Loss goal upper bound +300.
    let lossHigh = adjust(direction: -1, target: 0.5, actual: -1.0, currentOffset: 250)
    #expect(lossHigh == WeeklyAdjustment(offsetKcal: 300, reason: .progressingQuickly))
}

@Test func adjusterHandlesMissingRateData() {
    let noRate = adjust(direction: 1, target: 0.4, actual: nil, currentOffset: 50)
    #expect(noRate == WeeklyAdjustment(offsetKcal: 50, reason: .noRateData))

    let noBodyWeight = adjust(direction: 0, target: 0, actual: 0.2, currentOffset: 50)
    #expect(noBodyWeight == WeeklyAdjustment(offsetKcal: 50, reason: .missingBodyWeight))

    let noTarget = adjust(direction: 1, target: 0, actual: 0.2, currentOffset: 50)
    #expect(noTarget == WeeklyAdjustment(offsetKcal: 50, reason: .invalidTarget))
}
