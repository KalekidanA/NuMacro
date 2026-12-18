// NuMacroKit/Tests/NuMacroKitTests/ScanValidatorTests.swift — accepted ranges, add-up checks and worked-out body fat.
import Foundation
import Testing
@testable import NuMacroKit

struct ScanValidatorTests {
    @Test func lowBodyFatPasses() {
        let result = ScanValidator.check(ScanDraft(bodyFatPercent: 5))
        #expect(result.bodyFatPercent == 5)
        #expect(result.flags.isEmpty)
        #expect(result.workedOut.isEmpty)
    }

    @Test func highBodyFatIsDroppedAndFlagged() {
        let result = ScanValidator.check(ScanDraft(bodyFatPercent: 70))
        #expect(result.bodyFatPercent == nil)
        #expect(result.flags.contains(.outOfRange(.bodyFatPercent)))
    }

    @Test func rangeBoundaries() {
        let inside = ScanValidator.check(ScanDraft(
            weightKg: 20,
            bodyFatPercent: 60,
            leanMassKg: 10,
            fatMassKg: 1,
            skeletalMuscleKg: 5,
            visceralFat: 1,
            restingEnergyKcal: 800
        ))
        #expect(inside.weightKg == 20)
        #expect(inside.bodyFatPercent == 60)
        #expect(inside.leanMassKg == 10)
        #expect(inside.fatMassKg == 1)
        #expect(inside.skeletalMuscleKg == 5)
        #expect(inside.visceralFat == 1)
        #expect(inside.restingEnergyKcal == 800)
        #expect(!inside.flags.contains { if case .outOfRange = $0 { return true } else { return false } })

        let outside = ScanValidator.check(ScanDraft(
            weightKg: 400.1,
            leanMassKg: 150.1,
            fatMassKg: 200.1,
            skeletalMuscleKg: 100.1,
            visceralFat: 30.1,
            restingEnergyKcal: 4_500.1
        ))
        #expect(outside.weightKg == nil)
        #expect(outside.flags.contains(.outOfRange(.weight)))
        #expect(outside.leanMassKg == nil)
        #expect(outside.flags.contains(.outOfRange(.leanMass)))
        #expect(outside.fatMassKg == nil)
        #expect(outside.flags.contains(.outOfRange(.fatMass)))
        #expect(outside.skeletalMuscleKg == nil)
        #expect(outside.flags.contains(.outOfRange(.skeletalMuscle)))
        #expect(outside.visceralFat == nil)
        #expect(outside.flags.contains(.outOfRange(.visceralFat)))
        #expect(outside.restingEnergyKcal == nil)
        #expect(outside.flags.contains(.outOfRange(.restingEnergy)))
    }

    @Test func numbersThatAgreePass() {
        let result = ScanValidator.check(ScanDraft(weightKg: 80, leanMassKg: 60, fatMassKg: 20))
        #expect(result.weightKg == 80)
        #expect(result.leanMassKg == 60)
        #expect(result.fatMassKg == 20)
        #expect(!result.flags.contains(.numbersDontAddUp))
    }

    @Test func leanAndFatNotAddingUpIsFlagged() {
        let result = ScanValidator.check(ScanDraft(weightKg: 80, leanMassKg: 60, fatMassKg: 30))
        #expect(result.flags.contains(.numbersDontAddUp))
    }

    @Test func bodyFatThatDisagreesWithFatMassIsFlagged() {
        let result = ScanValidator.check(ScanDraft(weightKg: 80, bodyFatPercent: 20, fatMassKg: 20))
        #expect(result.flags.contains(.numbersDontAddUp))
    }

    @Test func bodyFatWorkedOutFromFatMassAndWeight() {
        let result = ScanValidator.check(ScanDraft(weightKg: 80, fatMassKg: 16))
        #expect(result.bodyFatPercent == 20)
        #expect(result.workedOut.contains(.bodyFatPercent))
        #expect(!result.flags.contains(.numbersDontAddUp))
    }

    @Test func bodyFatFromReportIsNotWorkedOut() {
        let result = ScanValidator.check(ScanDraft(weightKg: 80, bodyFatPercent: 25, fatMassKg: 20))
        #expect(result.bodyFatPercent == 25)
        #expect(!result.workedOut.contains(.bodyFatPercent))
        #expect(!result.flags.contains(.numbersDontAddUp))
    }

    @Test func droppedFieldIsRemovedFromWorkedOut() {
        let result = ScanValidator.check(ScanDraft(bodyFatPercent: 70, workedOut: [.bodyFatPercent]))
        #expect(result.bodyFatPercent == nil)
        #expect(!result.workedOut.contains(.bodyFatPercent))
    }
}
