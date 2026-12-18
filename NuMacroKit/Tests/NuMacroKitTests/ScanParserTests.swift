// NuMacroKit/Tests/NuMacroKitTests/ScanParserTests.swift — reading body-scan report lines into a draft.
import Foundation
import Testing
@testable import NuMacroKit

struct ScanParserTests {
    private func parse(_ lines: String...) -> ScanDraft {
        ScanParser.parse(lines: lines)
    }

    private func day(_ date: Date?) -> (year: Int, month: Int, day: Int)? {
        guard let date else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
        return (year, month, day)
    }

    // MARK: Labels and values

    @Test func bodyFatLabel() {
        #expect(parse("Body fat 18.4 %").bodyFatPercent == 18.4)
    }

    @Test func pbfLabelWithoutPercentSign() {
        #expect(parse("PBF 22.1").bodyFatPercent == 22.1)
    }

    @Test func leanBodyMassLabel() {
        #expect(parse("Lean Body Mass 61.2 kg").leanMassKg == 61.2)
    }

    @Test func softLeanMassIsNotLeanMass() {
        let draft = parse("Soft Lean Mass 35.1 kg", "Lean Body Mass 61.2 kg")
        #expect(draft.leanMassKg == 61.2)
        let onlySoft = parse("Soft Lean Mass 35.1 kg")
        #expect(onlySoft.leanMassKg == nil)
    }

    @Test func poundsBecomeKilograms() {
        #expect(parse("Weight 135.0 lb").weightKg == 61.2)
    }

    @Test func decimalCommaReadsAsDecimal() {
        #expect(parse("Body fat 18,4 %").bodyFatPercent == 18.4)
    }

    @Test func bodyFatMassIsFatMassNotBodyFat() {
        let draft = parse("Body Fat Mass 17.9 kg", "PBF 24.5 %", "Weight 73.2 kg", "Lean Body Mass 55.3 kg")
        #expect(draft.fatMassKg == 17.9)
        #expect(draft.bodyFatPercent == 24.5)
        #expect(draft.weightKg == 73.2)
        #expect(draft.leanMassKg == 55.3)
    }

    @Test func gramsBecomeKilograms() {
        #expect(parse("Lean Body Mass 61,200 g").leanMassKg == 61.2)
    }

    // MARK: Dates

    @Test func threeDateFormats() {
        #expect(day(parse("Date: 2026-12-01").date)! == (2026, 12, 1))
        // Neither number is over 12, so month first.
        #expect(day(parse("Scan date 01/12/2026").date)! == (2026, 1, 12))
        #expect(day(parse("Test Date 1 Dec 2026").date)! == (2026, 12, 1))
    }

    @Test func dayOverTwelveFirstReadsDayFirst() {
        #expect(day(parse("Exam date 25/12/2026").date)! == (2026, 12, 25))
    }

    // MARK: Clean samples with no model

    @Test func cleanDEXAReport() {
        let draft = parse(
            "DEXA Body Composition Report",
            "Scan date: 2026-12-01",
            "Total Body Weight: 73.2 kg",
            "Body Fat Percentage: 24.5 %",
            "Lean Body Mass: 55.3 kg",
            "Fat Mass: 17.9 kg"
        )
        #expect(draft.kind == .dexa)
        #expect(day(draft.date)! == (2026, 12, 1))
        #expect(draft.weightKg == 73.2)
        #expect(draft.bodyFatPercent == 24.5)
        #expect(draft.leanMassKg == 55.3)
        #expect(draft.fatMassKg == 17.9)
        #expect(draft.skeletalMuscleKg == nil)
        #expect(draft.visceralFat == nil)
        #expect(draft.restingEnergyKcal == nil)
    }

    @Test func cleanInBodyReport() {
        let draft = parse(
            "InBody 570 Result Sheet",
            "Test Date 01/12/2026",
            "Body Weight (kg) 73.2",
            "Skeletal Muscle Mass (SMM) 32.1 kg",
            "Body Fat Mass 17.9 kg",
            "PBF 24.5 %",
            "Visceral Fat Level 8",
            "Basal Metabolic Rate 1650 kcal"
        )
        #expect(draft.kind == .inBody)
        #expect(day(draft.date)! == (2026, 1, 12))
        #expect(draft.weightKg == 73.2)
        #expect(draft.skeletalMuscleKg == 32.1)
        #expect(draft.fatMassKg == 17.9)
        #expect(draft.bodyFatPercent == 24.5)
        #expect(draft.visceralFat == 8)
        #expect(draft.restingEnergyKcal == 1650)
        #expect(draft.leanMassKg == nil)
    }

    // MARK: Model fields

    @Test func modelValueNotInTextIsDropped() {
        let model = ScanModelFields(weight: "80 kg", bodyFatPercent: "19.9 %")
        let draft = ScanParser.parse(lines: ["Body fat 18.4 %"], modelFields: model)
        #expect(draft.weightKg == nil)
        #expect(draft.bodyFatPercent == 18.4)
    }

    @Test func modelFillsOnlyMissingFields() {
        // A table report has the label and the value on separate lines, so the parser misses them.
        let lines = ["Body fat 18.4 %", "Weight", "73.2 kg", "Lean mass", "61.2 kg"]
        let model = ScanModelFields(weight: "73.2 kg", bodyFatPercent: "19.9 %", leanMass: "61.2 kg")
        let draft = ScanParser.parse(lines: lines, modelFields: model)
        #expect(draft.weightKg == 73.2)
        #expect(draft.bodyFatPercent == 18.4)
        #expect(draft.leanMassKg == 61.2)
    }

    @Test func modelValueMatchesIgnoringSpaces() {
        let model = ScanModelFields(weight: "73.2 kg", bodyFatPercent: "18.4 %")
        let draft = ScanParser.parse(lines: ["Body Weight 73.2kg", "Body Fat 18.4%"], modelFields: model)
        #expect(draft.weightKg == 73.2)
        #expect(draft.bodyFatPercent == 18.4)
    }

    @Test func modelDateMustAlsoAppearInText() {
        let absent = ScanParser.parse(lines: ["Body fat 18.4 %"], modelFields: ScanModelFields(reportDate: "1 Dec 2026"))
        #expect(absent.date == nil)
        let present = ScanParser.parse(lines: ["1 Dec 2026", "Body fat 18.4 %"], modelFields: ScanModelFields(reportDate: "1 Dec 2026"))
        #expect(day(present.date)! == (2026, 12, 1))
    }

    @Test func emptyTextGivesEmptyDraft() {
        let draft = ScanParser.parse(lines: [])
        #expect(draft.date == nil)
        #expect(draft.kind == .other)
        #expect(draft.weightKg == nil)
        #expect(draft.bodyFatPercent == nil)
        #expect(draft.leanMassKg == nil)
        #expect(draft.fatMassKg == nil)
        #expect(draft.skeletalMuscleKg == nil)
        #expect(draft.visceralFat == nil)
        #expect(draft.restingEnergyKcal == nil)
        #expect(draft.workedOut.isEmpty)
        #expect(draft.flags.isEmpty)
    }
}
