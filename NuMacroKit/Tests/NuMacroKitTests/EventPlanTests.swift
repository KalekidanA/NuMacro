// NuMacroKit/Tests/NuMacroKitTests/EventPlanTests.swift — event countdown, allowed dates, on-time and reachable weight.
import Foundation
import NuMacroKit
import Testing

struct EventPlanTests {
    private let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    /// 2026-01-01 12:00 UTC
    private let today = Date(timeIntervalSince1970: 1_767_268_800)
    private let birthDate = Date(timeIntervalSince1970: 820_454_400)

    private func day(_ offset: Int, from base: Date? = nil, calendar: Calendar? = nil) -> Date {
        let cal = calendar ?? utc
        return cal.date(byAdding: .day, value: offset, to: base ?? today) ?? (base ?? today)
    }

    private func profile(
        goal: Goal = .loseFat,
        pace: Pace = .standard,
        target: Double? = 76,
        startWeight: Double = 84,
        eventDays: Int? = 100,
        eventName: String? = "Sam's wedding",
        bodyFat: Double? = nil,
        doctorLimits: DoctorLimits = .none,
        startDate: Date? = nil
    ) -> UserProfile {
        UserProfile(
            name: "Alex",
            sex: .male,
            birthDate: birthDate,
            heightCm: 180,
            startWeightKg: startWeight,
            bodyFatPercent: bodyFat,
            bodyFatSource: bodyFat == nil ? nil : .smartScale,
            lifestyle: .light,
            experience: .beginner,
            goal: goal,
            pace: pace,
            targetWeightKg: target,
            eventDate: eventDays.map { day($0) },
            eventName: eventName,
            trainingDaysPerWeek: 4,
            sessionMinutes: 60,
            doctorLimits: doctorLimits,
            startDate: startDate ?? today
        )
    }

    // MARK: Days left

    @Test func daysLeftCountsCalendarDays() {
        #expect(EventPlan.daysLeft(eventDate: today, today: today, calendar: utc) == 0)
        #expect(EventPlan.daysLeft(eventDate: day(1), today: today, calendar: utc) == 1)
        #expect(EventPlan.daysLeft(eventDate: day(14), today: today, calendar: utc) == 14)
        #expect(EventPlan.daysLeft(eventDate: day(365), today: today, calendar: utc) == 365)
        #expect(EventPlan.daysLeft(eventDate: day(-1), today: today, calendar: utc) == -1)
    }

    @Test func daysLeftAcrossLeapDay() throws {
        let feb1 = try #require(utc.date(from: DateComponents(year: 2028, month: 2, day: 1, hour: 12)))
        let leapDay = try #require(utc.date(from: DateComponents(year: 2028, month: 2, day: 29, hour: 9)))
        let march1 = try #require(utc.date(from: DateComponents(year: 2028, month: 3, day: 1, hour: 9)))
        #expect(EventPlan.daysLeft(eventDate: leapDay, today: feb1, calendar: utc) == 28)
        #expect(EventPlan.daysLeft(eventDate: march1, today: feb1, calendar: utc) == 29)

        let feb1NextYear = try #require(utc.date(from: DateComponents(year: 2027, month: 2, day: 1, hour: 12)))
        let march1NextYear = try #require(utc.date(from: DateComponents(year: 2027, month: 3, day: 1, hour: 9)))
        #expect(EventPlan.daysLeft(eventDate: march1NextYear, today: feb1NextYear, calendar: utc) == 28)
    }

    @Test func daysLeftAcrossTimeChanges() throws {
        var ny = Calendar(identifier: .gregorian)
        ny.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        // Spring forward on 2027-03-14.
        let beforeSpring = try #require(ny.date(from: DateComponents(year: 2027, month: 3, day: 13, hour: 12)))
        let afterSpring = try #require(ny.date(from: DateComponents(year: 2027, month: 3, day: 15, hour: 9)))
        #expect(EventPlan.daysLeft(eventDate: afterSpring, today: beforeSpring, calendar: ny) == 2)
        // Fall back on 2027-11-07.
        let beforeFall = try #require(ny.date(from: DateComponents(year: 2027, month: 11, day: 6, hour: 12)))
        let afterFall = try #require(ny.date(from: DateComponents(year: 2027, month: 11, day: 8, hour: 9)))
        #expect(EventPlan.daysLeft(eventDate: afterFall, today: beforeFall, calendar: ny) == 2)
    }

    // MARK: Date rules

    @Test func dateMustBeFourteenTo365DaysAhead() {
        #expect(!EventPlan.isAllowedDate(eventDate: today, today: today, calendar: utc))
        #expect(!EventPlan.isAllowedDate(eventDate: day(13), today: today, calendar: utc))
        #expect(EventPlan.isAllowedDate(eventDate: day(14), today: today, calendar: utc))
        #expect(EventPlan.isAllowedDate(eventDate: day(365), today: today, calendar: utc))
        #expect(!EventPlan.isAllowedDate(eventDate: day(366), today: today, calendar: utc))
        #expect(!EventPlan.isAllowedDate(eventDate: day(-10), today: today, calendar: utc))
    }

    // MARK: Status

    @Test func noEventDateGivesNilPlan() {
        let plan = EventPlan.make(
            profile: profile(eventDays: nil),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        )
        #expect(plan == nil)
    }

    @Test func onTimeWhenPaceReachesGoalByTheDate() throws {
        let plan = try #require(EventPlan.make(
            profile: profile(eventDays: 180),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(plan.daysLeft == 180)
        #expect(plan.weeksLeft == 26)
        #expect(plan.status == .onTime)
        #expect(plan.usedKgPerWeek < 0)
        #expect(plan.neededKgPerWeek < 0)
        let weeks = 180.0 / 7.0
        #expect(abs(plan.neededKgPerWeek) < abs(plan.usedKgPerWeek)) // the plan's pace is more than enough
        #expect(abs(plan.reachableKg - (84 + plan.usedKgPerWeek * weeks)) < 0.001)
        #expect(plan.reachableKg <= 76.05)
    }

    @Test func needsMoreTimeShowsTheReachableWeight() throws {
        let plan = try #require(EventPlan.make(
            profile: profile(eventDays: 14),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(plan.daysLeft == 14)
        #expect(plan.weeksLeft == 2)
        #expect(plan.neededKgPerWeek == -4)
        let reachable = 84 + plan.usedKgPerWeek * 2
        guard case .needsMoreTime(let shown) = plan.status else {
            Issue.record("Expected needsMoreTime, got \(plan.status)")
            return
        }
        #expect(abs(shown - reachable) < 0.001)
        #expect(shown > 76)
        #expect(abs(plan.reachableKg - reachable) < 0.001)
    }

    @Test func gainedGoalUsesThePlanPace() throws {
        let plan = try #require(EventPlan.make(
            profile: profile(goal: .buildMuscle, target: 90, startWeight: 84, eventDays: 90),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(plan.usedKgPerWeek > 0)
        #expect(plan.neededKgPerWeek > 0)
        #expect(plan.reachableKg > 84)
    }

    @Test func noGoalWeightGivesNoWeightGoal() throws {
        let losing = try #require(EventPlan.make(
            profile: profile(target: nil, eventDays: 45),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(losing.status == .noWeightGoal)
        #expect(losing.daysLeft == 45)
        #expect(losing.weeksLeft == 7)

        let maintaining = try #require(EventPlan.make(
            profile: profile(goal: .maintain, target: nil, eventDays: 45),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(maintaining.status == .noWeightGoal)
        #expect(maintaining.usedKgPerWeek == 0)
        #expect(maintaining.reachableKg == 84)

        let recomp = try #require(EventPlan.make(
            profile: profile(goal: .recomp, target: nil, eventDays: 45),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(recomp.status == .noWeightGoal)
        #expect(recomp.usedKgPerWeek == 0)
    }

    // MARK: Safe limits

    @Test func usedPaceNeverBeatsChosenPaceOrSafeLimits() throws {
        let standard = try #require(EventPlan.make(
            profile: profile(pace: .standard, eventDays: 60),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        let faster = try #require(EventPlan.make(
            profile: profile(pace: .faster, eventDays: 60),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        // Standard chosen pace is 0.75% a week; faster is 1.0%. Neither used pace goes past its chosen pace.
        #expect(abs(faster.usedKgPerWeek) <= 84 * 0.01 + 0.0001)
        #expect(abs(faster.usedKgPerWeek) >= abs(standard.usedKgPerWeek) - 0.0001)
        #expect(abs(standard.usedKgPerWeek) <= 84 * 0.0075 + 0.0001)
    }

    @Test func leanUserLosesAtFiveTenthsOfAPercentAtMost() throws {
        let lean = try #require(EventPlan.make(
            profile: profile(pace: .faster, eventDays: 60, bodyFat: 10),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(abs(lean.usedKgPerWeek) <= 84 * 0.005 + 0.0001)
    }

    @Test func doctorLimitsCanOnlySlowTheUsedPace() throws {
        let uncapped = try #require(EventPlan.make(
            profile: profile(pace: .faster, eventDays: 60),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        // A doctor calorie cap lowers the rate but never below (or past) the chosen pace.
        let capped = try #require(EventPlan.make(
            profile: profile(pace: .faster, eventDays: 60, doctorLimits: DoctorLimits(maxCalories: 2200)),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(capped.usedKgPerWeek < 0)
        #expect(abs(capped.usedKgPerWeek) <= abs(uncapped.usedKgPerWeek) + 0.0001)

        // A cap that forces very low calories can't make the plan move faster than the chosen pace.
        let veryLow = try #require(EventPlan.make(
            profile: profile(pace: .standard, eventDays: 60, doctorLimits: DoctorLimits(maxCalories: 1200)),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(abs(veryLow.usedKgPerWeek) <= 84 * 0.0075 + 0.0001)

        // A doctor minimum that forces a surplus doesn't count as progress toward a loss goal.
        let forcedSurplus = try #require(EventPlan.make(
            profile: profile(eventDays: 60, doctorLimits: DoctorLimits(minCalories: 3500)),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(forcedSurplus.usedKgPerWeek == 0)
        #expect(forcedSurplus.reachableKg == 84)
        #expect(forcedSurplus.status == .needsMoreTime(reachableKg: 84))
    }

    @Test func doctorCapOnAGainLowersThePace() throws {
        let lowCap = try #require(EventPlan.make(
            profile: profile(goal: .buildMuscle, target: 90, startWeight: 84, eventDays: 60,
                             doctorLimits: DoctorLimits(maxCalories: 1500)),
            currentWeightKg: 84,
            today: today,
            calendar: utc
        ))
        #expect(lowCap.usedKgPerWeek == 0)
        #expect(lowCap.reachableKg == 84)
    }

    // MARK: Saved data

    @Test func olderProfileWithoutEventNameDecodes() throws {
        let json = """
        {"sex":"male","birthDate":820454400,"heightCm":180,"startWeightKg":84,"goal":"loseFat",
         "pace":"standard","targetWeightKg":76,"eventDate":1800000000,"startDate":1767268800}
        """
        let decoded = try JSONDecoder().decode(UserProfile.self, from: Data(json.utf8))
        #expect(decoded.eventName == nil)
        // JSONDecoder's default date format is seconds since 2001-01-01.
        #expect(decoded.eventDate == Date(timeIntervalSinceReferenceDate: 1_800_000_000))
    }

    @Test func eventNameRoundTripsThroughJSON() throws {
        let original = profile(eventName: "Sam's wedding")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(UserProfile.self, from: data)
        #expect(decoded.eventName == "Sam's wedding")
        #expect(decoded == original)
    }
}
