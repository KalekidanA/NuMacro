// NuMacroKit/Tests/NuMacroKitTests/ExpenditureTests.swift — logged days, adherence, learned expenditure and the weekly check-in.
import Foundation
import Testing
@testable import NuMacroKit

struct ExpenditureTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private func day(_ offset: Int) -> Date {
        let start = calendar.date(from: DateComponents(year: 2026, month: 7, day: 1)) ?? .distantPast
        return calendar.date(byAdding: .day, value: offset, to: start) ?? .distantPast
    }

    /// Male, 30, 180 cm, 80 kg: BMR 1780, TDEE 2680, floor 1958, fat loss target 2020.
    private func profile(goal: Goal = .loseFat, limits: DoctorLimits = .none) -> UserProfile {
        UserProfile(
            sex: .male, birthDate: calendar.date(from: DateComponents(year: 1996, month: 6, day: 15)) ?? .distantPast,
            heightCm: 180, startWeightKg: 80, goal: goal, doctorLimits: limits, startDate: day(0)
        )
    }

    private func food(_ days: Range<Int>, kcal: Double, target: Int = 2000, protein: Double = 160) -> [DayIntake] {
        days.map {
            DayIntake(
                day: day($0), kcal: kcal, proteinGrams: protein,
                target: DayTarget(calories: target, proteinGrams: 160)
            )
        }
    }

    /// Centered, so the trend and formula TDEE stay close to 80 kg.
    private func weighIns(_ days: Range<Int> = 0..<15, perWeek: Double = 0) -> [WeightSample] {
        days.map { WeightSample(date: day($0), kg: 80 + perWeek / 7 * Double($0 - 7)) }
    }

    private func check(
        _ profile: UserProfile, _ samples: [WeightSample], _ intake: [DayIntake], offset: Int = 0, last: Int? = nil
    ) -> WeeklyAdjustment {
        WeeklyCheck.run(
            profile: profile, samples: samples, currentOffsetKcal: offset, lastAdjustedWeekIndex: last,
            intake: intake, today: day(14), calendar: calendar
        )
    }

    // MARK: Days

    @Test func dayRulesHaveExactEdges() {
        func one(_ kcal: Double, target: Int = 2000, protein: Double = 0) -> DayIntake {
            food(0..<1, kcal: kcal, target: target, protein: protein)[0]
        }
        #expect(!one(1199).isLogged)
        #expect(one(1200).isLogged)
        #expect(one(1800).isNearCalories)
        #expect(one(2200).isNearCalories)
        #expect(!one(2201).isNearCalories)
        // 10% of 1,200 is only 120, so 150 applies.
        #expect(one(1350, target: 1200).isNearCalories)
        #expect(!one(1351, target: 1200).isNearCalories)
        #expect(one(2000, protein: 144).isProteinMet)
        #expect(!one(2000, protein: 143).isProteinMet)
        #expect(!one(500, protein: 160).isProteinMet)
    }

    @Test func nearDaysScaleUpFromLoggedDaysAndSkipToday() {
        func near(_ days: [DayIntake]) -> Int? {
            Intake.nearDaysLast7(days, planStart: day(0), today: day(14), calendar: calendar)
        }
        #expect(near(food(7..<11, kcal: 2000)) == nil)
        // The fifth day is today, which isn't over.
        #expect(near(food(11..<15, kcal: 2000) + food(7..<8, kcal: 2000)) == nil)
        #expect(near(food(7..<12, kcal: 2000)) == 7)
        // 3 of 5 is 4.2 of 7.
        #expect(near(food(7..<10, kcal: 2000) + food(10..<12, kcal: 2600)) == 4)
    }

    @Test func adherenceNeedsSevenLoggedDaysOfThePlan() {
        func share(_ days: [DayIntake]) -> Double? {
            Intake.adherence(days, planStart: day(0), today: day(14), calendar: calendar)
        }
        #expect(share(food(0..<6, kcal: 2000)) == nil)
        #expect(share(food(-6..<6, kcal: 2000)) == nil)
        #expect(share(food(0..<6, kcal: 2000) + food(6..<8, kcal: 2600)) == 0.75)
        // A half-logged day counts neither way.
        #expect(share(food(0..<6, kcal: 2000) + food(6..<8, kcal: 2600) + food(8..<9, kcal: 500)) == 0.75)
    }

    // MARK: Expenditure

    private func learned(intake: Double, kgPerWeek: Double) -> WeeklyAdjustment? {
        ExpenditureEstimator.observedKcal(
            intake: food(0..<14, kcal: intake), kgPerWeek: kgPerWeek,
            planStart: day(0), today: day(14), calendar: calendar
        ).map { ExpenditureEstimator.adjust(observedKcal: $0, tdee: 2400, currentOffsetKcal: 0) }
    }

    @Test func exactExamplesFromThePlan() {
        #expect(learned(intake: 2200, kgPerWeek: -0.35) == WeeklyAdjustment(offsetKcal: 90, reason: .expenditureHigher))
        #expect(learned(intake: 2000, kgPerWeek: 0) == WeeklyAdjustment(offsetKcal: -150, reason: .expenditureLower))
        #expect(learned(intake: 2360, kgPerWeek: 0) == WeeklyAdjustment(offsetKcal: 0, reason: .onTrack))
    }

    @Test func offsetStaysInRange() {
        let high = ExpenditureEstimator.adjust(observedKcal: 4000, tdee: 2400, currentOffsetKcal: 550)
        let low = ExpenditureEstimator.adjust(observedKcal: 1000, tdee: 2400, currentOffsetKcal: -550)
        #expect(high.offsetKcal == 600)
        #expect(low.offsetKcal == -600)
    }

    @Test func halfLoggedDaysDoNotLowerTheEstimate() throws {
        let intake = food(0..<12, kcal: 2200) + food(12..<14, kcal: 500)
        let observed = try #require(ExpenditureEstimator.observedKcal(
            intake: intake, kgPerWeek: 0, planStart: day(0), today: day(14), calendar: calendar
        ))
        #expect(abs(observed - 2200) < 1e-9)
    }

    // MARK: Weekly check

    @Test func realIntakeDecidesOnceThereAreTenLoggedDays() {
        // Holding weight on 2,680 kcal: the estimate is right and the food explains it.
        #expect(check(profile(), weighIns(), food(0..<14, kcal: 2680)) == WeeklyAdjustment(offsetKcal: 0, reason: .onTrack))
        // Holding weight on 2,400 kcal: the real expenditure is lower.
        #expect(check(profile(goal: .maintain), weighIns(), food(4..<14, kcal: 2400))
            == WeeklyAdjustment(offsetKcal: -140, reason: .expenditureLower))
    }

    @Test func nineLoggedDaysFallBackToWeightOnly() {
        let offPlan = check(profile(), weighIns(), food(5..<14, kcal: 2680))
        #expect(offPlan == WeeklyAdjustment(offsetKcal: 0, reason: .eatThePlanFirst))
        let nearPlan = check(profile(goal: .buildMuscle), weighIns(), food(5..<14, kcal: 2680, target: 2700))
        #expect(nearPlan == WeeklyAdjustment(offsetKcal: 100, reason: .progressingSlowly))
    }

    @Test func foodDoesNotReplaceWeighInsOrRepeatAWeek() {
        let intake = food(0..<14, kcal: 2400)
        #expect(check(profile(), weighIns(0..<11), intake).reason == .needMoreWeighIns)
        #expect(check(profile(), weighIns(), intake, offset: 50, last: 2)
            == WeeklyAdjustment(offsetKcal: 50, reason: .alreadyAdjusted))
    }

    @Test func repeatedWeeksReachTheTruthAndStop() {
        // Real expenditure is 2,920, 240 above the formula.
        var offsets = [0]
        for _ in 0..<5 {
            offsets.append(check(
                profile(goal: .maintain), weighIns(), food(0..<14, kcal: 2920), offset: offsets.last ?? 0
            ).offsetKcal)
        }
        #expect(offsets == [0, 120, 180, 210, 210, 210])
    }

    @Test func caloriesNeverPassTheFloorOrDoctorCap() {
        func calories(_ profile: UserProfile, _ offset: Int) -> Int {
            Targets.make(profile: profile, weightKg: 80, offsetKcal: offset, on: day(14), calendar: calendar).calories
        }
        let low = check(profile(), weighIns(), food(0..<14, kcal: 1900), offset: -100)
        #expect(low == WeeklyAdjustment(offsetKcal: -250, reason: .atSafeLimit))
        #expect(calories(profile(), low.offsetKcal) == 1958)

        let capped = profile(goal: .maintain, limits: DoctorLimits(maxCalories: 2500))
        let high = check(capped, weighIns(), food(0..<14, kcal: 3000))
        #expect(high == WeeklyAdjustment(offsetKcal: 150, reason: .atSafeLimit))
        #expect(calories(capped, high.offsetKcal) == 2500)
    }

    @Test func weightOnlyCheckNeverCutsWhenItMeansToAdd() {
        // The estimator reached +500, past the weight-only limit of +300 for losing. Losing too fast adds food.
        let result = check(profile(), weighIns(perWeek: -1.4), [], offset: 500)
        #expect(result.offsetKcal == 500)
    }

    // MARK: Check-in

    @Test func checkInCountsTheSevenDaysBeforeTheCheck() throws {
        func make(today: Int) -> WeeklyCheckIn? {
            WeeklyCheckIn.make(
                result: WeeklyAdjustment(offsetKcal: 120, reason: .expenditureHigher), weekIndex: 2,
                checkedOn: day(14).addingTimeInterval(9 * 3_600), previousOffsetKcal: 0,
                profile: profile(goal: .maintain), weightKg: 80, samples: weighIns(perWeek: -0.35),
                intake: food(5..<10, kcal: 2000) + food(10..<12, kcal: 2600, protein: 90)
                    + food(12..<13, kcal: 500) + food(14..<15, kcal: 2000),
                workouts: [day(6), day(7), day(13).addingTimeInterval(80_000), day(14)], workoutsPerWeek: 4,
                today: day(today), calendar: calendar
            )
        }
        let checkIn = try #require(make(today: 14))
        #expect(checkIn.weekNumber == 2)
        #expect(checkIn.workoutsDone == 2)
        #expect(checkIn.workoutsPlanned == 4)
        #expect(checkIn.daysLogged == 5)
        #expect(checkIn.daysNearCalories == 3)
        #expect(checkIn.daysProteinMet == 3)
        #expect(abs((checkIn.kgPerWeek ?? 0) + 0.35) < 1e-6)
        #expect(checkIn.caloriesBefore == 2680)
        #expect(checkIn.caloriesNow == 2800)
        #expect(make(today: 21) == checkIn)
        #expect(make(today: 22) == nil)
    }
}
