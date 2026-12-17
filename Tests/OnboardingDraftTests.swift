// Tests/OnboardingDraftTests.swift — units in onboarding: typed values, switching and Health prefill.
import Foundation
import NuMacroKit
import Testing
@testable import NuMacro

struct OnboardingDraftTests {
    @Test func defaultUnitsFollowTheRegion() {
        #expect(UnitSystem.regionDefault(for: Locale(identifier: "en_US")) == .imperial)
        #expect(UnitSystem.regionDefault(for: Locale(identifier: "de_DE")) == .metric)
    }

    @Test func switchingBackAndForthKeepsTypedValues() throws {
        var draft = OnboardingDraft(
            goal: .loseFat, targetWeightText: "155", heightFeetText: "5", heightInchesText: "9",
            weightText: "165", unitSystem: .imperial
        )
        draft.setUnitSystem(.metric)
        #expect(draft.heightText == "175.3")
        #expect(draft.weightText == "74.8")
        #expect(draft.targetWeightText == "70.3")
        let kg = try #require(draft.weightKg)
        #expect(abs(kg - 74.8427) < 0.001)

        draft.setUnitSystem(.imperial)
        #expect(draft.heightFeetText == "5")
        #expect(draft.heightInchesText == "9")
        #expect(draft.weightText == "165")
        #expect(draft.targetWeightText == "155")
    }

    @Test func editingAfterASwitchUsesTheNewText() {
        var draft = OnboardingDraft(heightText: "175", weightText: "80", unitSystem: .metric)
        draft.setUnitSystem(.imperial)
        #expect(draft.weightText == "176.4")
        draft.weightText = "180"
        draft.heightInchesText = "10"
        draft.setUnitSystem(.metric)
        #expect(draft.weightText == "81.6")
        #expect(draft.heightText == "177.8")

        draft.setUnitSystem(.imperial)
        draft.heightFeetText = ""
        draft.heightInchesText = ""
        draft.setUnitSystem(.metric)
        #expect(draft.heightText.isEmpty)
        #expect(draft.heightCm == nil)
    }

    @Test func extremeNumbersDoNotCrashASwitch() {
        let huge = String(repeating: "9", count: 40)
        var draft = OnboardingDraft(heightText: huge, weightText: huge, unitSystem: .metric)
        draft.setUnitSystem(.imperial)
        #expect(draft.problem(for: .aboutYou) != nil)
    }

    @Test func errorsNameTheChosenUnit() {
        var draft = OnboardingDraft(weightText: "900", unitSystem: .imperial)
        #expect(draft.problem(for: .aboutYou) == "Enter your weight in lb, for example 165.")
        draft.weightText = "165"
        draft.heightInchesText = "9"
        #expect(draft.problem(for: .aboutYou) == "Enter your height in feet and inches, for example 5 ft 9 in.")
        draft.heightFeetText = "5"
        #expect(draft.problem(for: .aboutYou) == nil)
        draft.heightInchesText = "12"
        #expect(draft.problem(for: .aboutYou) != nil)
    }

    @Test func healthFillsTheChosenUnitAndProfileStaysMetric() throws {
        var draft = OnboardingDraft(goal: .maintain, unitSystem: .imperial)
        let snapshot = HealthSnapshot(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 175, weightKg: 80
        )
        #expect(draft.prefill(from: snapshot) == 4)
        #expect(draft.weightText == "176.4")
        #expect(draft.heightFeetText == "5")
        #expect(draft.heightInchesText == "9")

        let profile = try #require(draft.makeProfile(startDate: .now))
        #expect(profile.startWeightKg == 80)
        #expect(profile.heightCm == 175)
        #expect(profile.unitSystem == .imperial)
    }
}
