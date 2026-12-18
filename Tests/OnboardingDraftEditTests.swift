// Tests/OnboardingDraftEditTests.swift — editing onboarding answers from Settings: draft round trip and plan restart rules.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

struct OnboardingDraftEditTests {
    private let start = Date(timeIntervalSince1970: 1_767_268_800)
    private let birthDate = Date(timeIntervalSince1970: 820_454_400)
    private let eventDate = Date(timeIntervalSince1970: 1_800_000_000)

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func fullProfile(unitSystem: UnitSystem) -> UserProfile {
        UserProfile(
            name: "Alex",
            sex: .male,
            birthDate: birthDate,
            heightCm: 175.3,
            startWeightKg: 82.4,
            bodyFatPercent: 22,
            bodyFatSource: .smartScale,
            lifestyle: .moderate,
            experience: .returning,
            goal: .loseFat,
            pace: .faster,
            targetWeightKg: 76.5,
            eventDate: eventDate,
            eventName: "Sam's wedding",
            trainingDaysPerWeek: 5,
            sessionMinutes: 75,
            equipment: .homeDumbbells,
            injuries: [.knee, .shoulder],
            doctorLimits: DoctorLimits(
                maxCalories: 2100,
                minCalories: 1600,
                sodiumLimitMg: 2000,
                maxSessionMinutes: 45,
                avoidHighImpact: true,
                avoidHeavyLifting: true,
                notes: "No overhead pressing"
            ),
            dietTags: [.vegetarian],
            allergens: [.peanut],
            likedFoods: ["Greek yogurt", "Oats"],
            proteinPerKg: 2.1,
            unitSystem: unitSystem,
            startDate: start
        )
    }

    @Test func unchangedEditRoundTripsMetricProfile() throws {
        let profile = fullProfile(unitSystem: .metric)
        let draft = OnboardingDraft(profile: profile)
        let rebuilt = try #require(draft.applying(to: profile))
        #expect(rebuilt == profile)
    }

    @Test func unchangedEditRoundTripsImperialProfile() throws {
        let profile = fullProfile(unitSystem: .imperial)
        let draft = OnboardingDraft(profile: profile)
        #expect(draft.unitSystem == .imperial)
        #expect(draft.heightFeetText == "5")
        #expect(draft.heightInchesText == "9")
        #expect(draft.weightText == "181.7")
        #expect(draft.doctorMaxCaloriesText == "2100")
        #expect(draft.isAdult)
        let rebuilt = try #require(draft.applying(to: profile))
        #expect(rebuilt == profile)
    }

    @Test func missingRequiredAnswerReturnsNil() {
        let profile = fullProfile(unitSystem: .metric)
        var draft = OnboardingDraft(profile: profile)
        draft.sex = nil
        #expect(draft.applying(to: profile) == nil)
    }

    @Test func changingLifestyleRaisesCalories() throws {
        var base = fullProfile(unitSystem: .metric)
        base.goal = .maintain
        base.pace = .standard
        base.targetWeightKg = nil
        base.doctorLimits = .none
        base.lifestyle = .sedentary

        var draft = OnboardingDraft(profile: base)
        draft.lifestyle = .light
        let edited = try #require(draft.applying(to: base))
        #expect(edited.lifestyle == .light)

        let weight = base.startWeightKg
        let before = Targets.make(profile: base, weightKg: weight, on: start, calendar: utc)
        let after = Targets.make(profile: edited, weightKg: weight, on: start, calendar: utc)
        #expect(after.calories > before.calories)
    }

    @Test func eventDateMustBeBetween14And365DaysAhead() {
        let today = start
        var draft = OnboardingDraft(goal: .loseFat)
        draft.hasEvent = true
        draft.eventDate = today.addingTimeInterval(13 * 86_400)
        #expect(draft.eventProblem(today: today, calendar: utc) != nil)
        #expect(draft.problem(for: .goal, today: today, calendar: utc) == EventText.dateProblem)

        draft.eventDate = today.addingTimeInterval(14 * 86_400)
        #expect(draft.eventProblem(today: today, calendar: utc) == nil)
        #expect(draft.problem(for: .goal, today: today, calendar: utc) == nil)

        draft.eventDate = today.addingTimeInterval(365 * 86_400)
        #expect(draft.eventProblem(today: today, calendar: utc) == nil)

        draft.eventDate = today.addingTimeInterval(366 * 86_400)
        #expect(draft.eventProblem(today: today, calendar: utc) != nil)

        draft.hasEvent = false
        draft.eventDate = today.addingTimeInterval(866 * 86_400)
        #expect(draft.eventProblem(today: today, calendar: utc) == nil)
        #expect(draft.problem(for: .goal, today: today, calendar: utc) == nil)
    }

    @Test func eventNameAndDateSaveWithTrimmedName() throws {
        var draft = OnboardingDraft(
            goal: .loseFat,
            sex: .male,
            birthDate: birthDate,
            heightText: "180",
            weightText: "84",
            unitSystem: .metric
        )
        draft.hasEvent = true
        draft.eventName = "  Sam's wedding  "
        draft.eventDate = eventDate
        let profile = try #require(draft.makeProfile(startDate: start))
        #expect(profile.eventDate == eventDate)
        #expect(profile.eventName == "Sam's wedding")

        draft.eventName = "   "
        let unnamed = try #require(draft.makeProfile(startDate: start))
        #expect(unnamed.eventDate == eventDate)
        #expect(unnamed.eventName == nil)

        draft.hasEvent = false
        let noEvent = try #require(draft.makeProfile(startDate: start))
        #expect(noEvent.eventDate == nil)
        #expect(noEvent.eventName == nil)
    }

    @Test func draftFillsEventFromSavedProfile() throws {
        let profile = fullProfile(unitSystem: .metric)
        let draft = OnboardingDraft(profile: profile)
        #expect(draft.hasEvent)
        #expect(draft.eventDate == eventDate)
        #expect(draft.eventName == "Sam's wedding")
        let rebuilt = try #require(draft.applying(to: profile))
        #expect(rebuilt.eventName == "Sam's wedding")
        #expect(rebuilt.eventDate == eventDate)
    }

    @Test @MainActor func changingOnlyTheEventKeepsStartDateAndAdjustments() async throws {
        var profile = fullProfile(unitSystem: .metric)
        profile.doctorLimits = .none
        profile.proteinPerKg = nil
        profile.eventName = "Sam's wedding"

        let container = try AppSchema.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        let model = try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: utc)
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        for offset in 0...14 {
            let date = start.addingTimeInterval(Double(offset) * 86_400)
            try await model.logWeight(kg: 82.4 - Double(offset) * 0.05, date: date)
        }
        try model.runWeeklyCheck(today: start.addingTimeInterval(14 * 86_400))
        let adjustment = try #require(model.latestAdjustment)

        var draft = OnboardingDraft(profile: profile)
        draft.eventName = "Beach trip"
        draft.eventDate = eventDate.addingTimeInterval(86_400)
        let edited = try #require(draft.applying(to: profile))
        #expect(edited.goal == profile.goal)
        #expect(edited.startDate == profile.startDate)
        #expect(edited.eventName == "Beach trip")
        #expect(edited.eventDate == draft.eventDate)

        try model.updateProfile(edited, now: start.addingTimeInterval(20 * 86_400))
        #expect(model.profile?.startDate == profile.startDate)
        #expect(model.profile?.startWeightKg == profile.startWeightKg)
        #expect(model.profile?.eventName == "Beach trip")
        #expect(model.profile?.eventDate == draft.eventDate)
        #expect(model.latestAdjustment == adjustment)
    }

    @Test func editKeepsStartDateStartWeightEventDateAndProteinTarget() throws {
        let profile = fullProfile(unitSystem: .imperial)
        var draft = OnboardingDraft(profile: profile)
        draft.lifestyle = .active
        let edited = try #require(draft.applying(to: profile))
        #expect(edited.lifestyle == .active)
        #expect(edited.startDate == profile.startDate)
        #expect(edited.startWeightKg == profile.startWeightKg)
        #expect(edited.eventDate == profile.eventDate)
        #expect(edited.proteinPerKg == profile.proteinPerKg)
    }

    @Test @MainActor func goalChangeRestartsThePlanThroughUpdateProfile() async throws {
        var profile = fullProfile(unitSystem: .metric)
        profile.goal = .buildMuscle
        profile.targetWeightKg = 86
        profile.doctorLimits = .none
        profile.eventDate = nil
        profile.proteinPerKg = nil

        let container = try AppSchema.makeContainer(inMemory: true)
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        let model = try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: utc)
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        try await model.logWeight(kg: 82, date: start)

        var draft = OnboardingDraft(profile: profile)
        draft.goal = .loseFat
        draft.targetWeightText = "70"
        let edited = try #require(draft.applying(to: profile))
        #expect(edited.startDate == start)
        #expect(edited.startWeightKg == profile.startWeightKg)
        #expect(edited.targetWeightKg == 70)

        let later = start.addingTimeInterval(86_400)
        try model.updateProfile(edited, now: later)
        #expect(model.profile?.goal == .loseFat)
        #expect(model.profile?.targetWeightKg == 70)
        #expect(model.profile?.startDate == later)
        #expect(model.profile?.startWeightKg == 82)
    }
}
