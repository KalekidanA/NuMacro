// NuMacroKit/Tests/NuMacroKitTests/CoachingFlowTests.swift — checks that profile, targets, weekly check and projection work together.
import Foundation
import Testing
@testable import NuMacroKit

private let tolerance = 1e-9

private var utcCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
    utcCalendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
}

private func day(_ offset: Int) -> Date {
    utcCalendar.date(byAdding: .day, value: offset, to: date(2026, 7, 1)) ?? .distantPast
}

/// Male, 30, 180 cm, 80 kg: BMR 1780, TDEE 2680.
private func makeProfile(goal: Goal = .loseFat, limits: DoctorLimits = .none) -> UserProfile {
    UserProfile(
        sex: .male, birthDate: date(1996, 6, 15), heightCm: 180, startWeightKg: 80,
        goal: goal, doctorLimits: limits, startDate: day(0)
    )
}

private func weighIns(_ days: Range<Int>, from kg: Double = 80, perDay: Double) -> [WeightSample] {
    days.map { WeightSample(date: day($0), kg: kg + perDay * Double($0)) }
}

private func check(
    _ profile: UserProfile, _ samples: [WeightSample], offset: Int = 0, last: Int? = nil, today: Int = 13
) -> WeeklyAdjustment {
    WeeklyCheck.run(
        profile: profile, samples: samples, currentOffsetKcal: offset,
        lastAdjustedWeekIndex: last, today: day(today), calendar: utcCalendar
    )
}

// MARK: BMR choice

@Test func onlyBodyScanSwitchesToKatch() {
    var profile = makeProfile()
    profile.bodyFatPercent = 20
    profile.bodyFatSource = .smartScale
    let scale = BMR.estimate(profile: profile, weightKg: 80, on: day(0), calendar: utcCalendar)
    #expect(abs(scale - 1780) < tolerance)
    profile.bodyFatSource = .bodyScan
    let scan = BMR.estimate(profile: profile, weightKg: 80, on: day(0), calendar: utcCalendar)
    #expect(abs(scan - 1752.4) < tolerance)
}

// MARK: Targets

@Test func offsetMovesCaloriesButNotThePlannedRate() {
    let base = Targets.make(profile: makeProfile(), weightKg: 80, on: day(0), calendar: utcCalendar)
    let adjusted = Targets.make(
        profile: makeProfile(goal: .buildMuscle), weightKg: 80, offsetKcal: 100, on: day(0), calendar: utcCalendar
    )
    #expect(base.calories == 2020)
    #expect(abs(base.plannedKgPerWeek - (-0.6)) < tolerance)
    #expect(adjusted.calories == 3220)
    #expect(abs(adjusted.plannedKgPerWeek - 0.4) < tolerance)
}

@Test func offsetNeverBreaksTheFloor() {
    let targets = Targets.make(
        profile: makeProfile(), weightKg: 80, offsetKcal: -600, on: day(0), calendar: utcCalendar
    )
    #expect(targets.calories == 1958)
}

@Test func doctorMinimumRaisesCaloriesAndCapWins() {
    let minimum = makeProfile(limits: DoctorLimits(minCalories: 2300))
    #expect(Targets.make(profile: minimum, weightKg: 80, bmr: 1780).calories == 2300)
    let both = makeProfile(limits: DoctorLimits(maxCalories: 2100, minCalories: 2300))
    #expect(Targets.make(profile: both, weightKg: 80, bmr: 1780).calories == 2100)
}

@Test func macrosFitInsideALowDoctorCap() {
    let profile = makeProfile(limits: DoctorLimits(maxCalories: 1200))
    let targets = Targets.make(profile: profile, weightKg: 150, bmr: 2480)
    #expect(targets.calories == 1200)
    #expect(targets.fatGrams == 90)
    #expect(targets.proteinGrams == 97)
    #expect(targets.carbGrams == 1)
    #expect(targets.totalKcal <= 1202)
}

@Test func leanUsersLoseFatSlower() {
    var profile = makeProfile()
    profile.bodyFatPercent = 12
    #expect(GoalRate.weeklyPercent(profile: profile) == 0.5)
    profile.bodyFatPercent = 18
    #expect(GoalRate.weeklyPercent(profile: profile) == 0.75)
}

// MARK: Observed rate

@Test func newUsersRealRateIsMeasuredInFull() throws {
    let samples = weighIns(0..<14, perDay: -0.1)
    let observed = try #require(RateOfChange.observed(samples: samples, calendar: utcCalendar))
    #expect(abs(observed.kgPerWeek - (-0.7)) < tolerance)
    #expect(observed.days == 14)
}

@Test func observedRateNeedsTenDaysOfSpread() {
    #expect(RateOfChange.observed(samples: weighIns(0..<9, perDay: -0.1), calendar: utcCalendar) == nil)
    #expect(RateOfChange.observed(samples: weighIns(0..<10, perDay: -0.1), calendar: utcCalendar) != nil)
}

// MARK: Weekly check

@Test func newUserOnTargetIsLeftAlone() {
    let result = check(makeProfile(), weighIns(0..<14, perDay: -0.6 / 7))
    #expect(result == WeeklyAdjustment(offsetKcal: 0, reason: .onTrack))
}

@Test func weeklyCheckActsOncePerWeek() {
    let samples = weighIns(0..<14, perDay: 0.05)
    let profile = makeProfile(goal: .buildMuscle)
    var slow = samples
    for index in slow.indices { slow[index].kg = 80 + 0.01 * Double(index) }
    #expect(check(profile, slow) == WeeklyAdjustment(offsetKcal: 100, reason: .progressingSlowly))
    #expect(check(profile, slow, offset: 100, last: 1).reason == .alreadyAdjusted)
    #expect(check(profile, samples).reason == .onTrack)
}

@Test func historyBeforeThePlanIsIgnored() {
    let result = check(makeProfile(), weighIns(-30..<6, perDay: 0.1), today: 5)
    #expect(result == WeeklyAdjustment(offsetKcal: 0, reason: .noRateData))
    #expect(!result.reason.completesWeek)
}

@Test func offsetDoesNotWindUpAtTheFloor() {
    // Calories are already at the floor (1958), so cutting further changes nothing.
    let result = check(makeProfile(), weighIns(0..<14, perDay: 0), offset: -200)
    #expect(result == WeeklyAdjustment(offsetKcal: -200, reason: .atSafeLimit))
}

@Test func losingTooFastAtTheFloorStillRecovers() {
    // Offset -200 wants 1820 kcal, held at the 1958 floor. Losing 1.4 kg a week is far too fast.
    let samples = weighIns(0..<14, perDay: -0.2)
    let first = check(makeProfile(), samples, offset: -200)
    #expect(first.offsetKcal == -100)

    let deep = check(makeProfile(), samples, offset: -300)
    #expect(deep == WeeklyAdjustment(offsetKcal: -200, reason: .atSafeLimit))
}

@Test func strengthGoalIgnoresSmallNoise() {
    let result = check(makeProfile(goal: .strength), weighIns(0..<14, perDay: 0.02))
    #expect(result.reason == .onTrack)
}

@Test func weekIndexCountsWholeWeeks() {
    #expect(WeeklyCheck.weekIndex(startDate: day(0), today: day(6), calendar: utcCalendar) == 0)
    #expect(WeeklyCheck.weekIndex(startDate: day(0), today: day(7), calendar: utcCalendar) == 1)
}

// MARK: Projection

@Test func unknownAdherenceFollowsThePlanThenTheData() {
    let before = ThreePathProjection.project(
        startWeightKg: 80, weeks: 4, targetKgPerWeek: -0.6, adherence: nil
    )
    #expect(abs(before[4].yourPaceKg - 77.6) < tolerance)
    let after = ThreePathProjection.project(
        startWeightKg: 80, weeks: 4, targetKgPerWeek: -0.6, adherence: nil,
        observedKgPerWeek: -0.3, observedDays: 14
    )
    #expect(abs(after[4].yourPaceKg - 78.8) < tolerance)
}

@Test func projectionIgnoresHistoryBeforeThePlan() {
    let profile = makeProfile()
    let targets = Targets.make(profile: profile, weightKg: 80, on: day(0), calendar: utcCalendar)
    func paceAtWeekTen(_ samples: [WeightSample], today: Int) -> Double {
        ThreePathProjection.make(
            profile: profile, samples: samples, targets: targets, today: day(today), calendar: utcCalendar
        )[10].yourPaceKg
    }
    // Gaining before the plan: your pace starts on the full plan (-0.6 kg a week).
    #expect(abs(paceAtWeekTen(weighIns(-30..<1, perDay: 0.1), today: 0) - 74) < tolerance)
    // Two weeks in, the measured -0.35 kg a week takes over.
    #expect(abs(paceAtWeekTen(weighIns(0..<14, perDay: -0.05), today: 13) - 76.5) < tolerance)
}

@Test func horizonFollowsEventThenTargetWeight() {
    var profile = makeProfile()
    func weeks() -> Int {
        ThreePathProjection.horizonWeeks(profile: profile, plannedKgPerWeek: -0.5, calendar: utcCalendar)
    }
    #expect(weeks() == 12)
    profile.targetWeightKg = 75.2
    #expect(weeks() == 10)
    profile.targetWeightKg = 85
    #expect(weeks() == 12)
    profile.eventDate = day(45)
    #expect(weeks() == 7)
}

// MARK: Saved data

@Test func olderSavedProfilesStillDecode() throws {
    let json = """
    {"sex":"male","birthDate":0,"heightCm":180,"startWeightKg":80,"startDate":0,
     "doctorLimits":{"maxCalories":1800}}
    """
    let profile = try JSONDecoder().decode(UserProfile.self, from: Data(json.utf8))
    #expect(profile.doctorLimits == DoctorLimits(maxCalories: 1800))
    #expect(profile.trainingDaysPerWeek == 4)
    #expect(profile.bodyFatSource == nil)
}

@Test func doctorSessionLimitReducesTrainingHours() {
    #expect(makeProfile(limits: DoctorLimits(maxSessionMinutes: 30)).trainingHoursPerWeek == 2)
}
