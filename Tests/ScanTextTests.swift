// Tests/ScanTextTests.swift — body scan copy, flags, units and typed values.
import Foundation
import NuMacroKit
import Testing
@testable import NuMacro

struct ScanTextTests {
    // MARK: Flags

    @Test func wordsForEachFlag() {
        #expect(ScanText.flagText(.outOfRange(.weight)) == "Couldn't read this")
        #expect(ScanText.flagText(.outOfRange(.bodyFatPercent)) == "Couldn't read this")
        #expect(
            ScanText.flagText(.numbersDontAddUp)
                == "These numbers don't add up. Check them against your report."
        )
        #expect(
            ScanText.outOfRangeFields(in: [.outOfRange(.weight), .outOfRange(.restingEnergy), .numbersDontAddUp])
                == [.weight, .restingEnergy]
        )
    }

    // MARK: Units

    @Test func weightRowsShowPoundsForImperialUsers() {
        #expect(ScanText.fieldUnit(.weight, units: .imperial) == "lb")
        #expect(ScanText.fieldUnit(.weight, units: .metric) == "kg")
        #expect(ScanText.fieldUnit(.bodyFatPercent, units: .imperial) == "%")
        #expect(ScanText.fieldUnit(.restingEnergy, units: .imperial) == "kcal")

        #expect(ScanText.editableText(80, for: .weight, units: .imperial) == "176.4")
        #expect(ScanText.editableText(59.8, for: .leanMass, units: .imperial) == "131.8")
        #expect(ScanText.editableText(80, for: .weight, units: .metric) == "80")
        #expect(ScanText.editableText(18.4, for: .bodyFatPercent, units: .imperial) == "18.4")

        #expect(ScanText.valueText(80, for: .weight, units: .imperial) == "176.4 lb")
        #expect(ScanText.valueText(80, for: .weight, units: .metric) == "80.0 kg")
        #expect(ScanText.valueText(18.4, for: .bodyFatPercent, units: .metric) == "18.4 %")
        #expect(ScanText.valueText(8, for: .visceralFat, units: .metric) == "8")
        #expect(ScanText.valueText(1_650, for: .restingEnergy, units: .metric) == "\(1_650.formatted()) kcal")
    }

    @Test func typedValuesGoBackToStoredUnits() {
        #expect(ScanText.storedValue(fromText: "176.4", for: .weight, units: .imperial) == 80)
        #expect(ScanText.storedValue(fromText: "80", for: .weight, units: .metric) == 80)
        #expect(ScanText.storedValue(fromText: "18,4", for: .bodyFatPercent, units: .metric) == 18.4)
        #expect(ScanText.storedValue(fromText: "1,650", for: .restingEnergy, units: .metric) == 1_650)
        #expect(ScanText.storedValue(fromText: " ", for: .weight, units: .metric) == nil)
        #expect(ScanText.storedValue(fromText: "abc", for: .weight, units: .metric) == nil)
    }

    // MARK: Required values and dates

    @Test func saveNeedsBodyFatLeanMassOrWeight() {
        #expect(!ScanText.hasRequiredValue(ScanDraft(visceralFat: 8, restingEnergyKcal: 1_600)))
        #expect(ScanText.hasRequiredValue(ScanDraft(bodyFatPercent: 18.4)))
        #expect(ScanText.hasRequiredValue(ScanDraft(leanMassKg: 60)))
        #expect(ScanText.hasRequiredValue(ScanDraft(weightKg: 80)))
    }

    @Test func reportDateLaterTodaySavesAsNow() throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let morning = try #require(utc.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 9)))
        let noon = try #require(utc.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 12)))
        let yesterday = try #require(utc.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 12)))
        let tomorrow = try #require(utc.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 12)))

        #expect(ScanText.saveDate(reportDate: noon, now: morning, calendar: utc) == morning)
        #expect(ScanText.saveDate(reportDate: yesterday, now: morning, calendar: utc) == yesterday)
        // A future day is clamped to now too, so a saved scan is never in the future.
        #expect(ScanText.saveDate(reportDate: tomorrow, now: morning, calendar: utc) == morning)
    }

    // MARK: Voice

    @Test func everyWordFollowsTheVoiceRules() {
        var texts: [String] = [
            ScanText.listTitle, ScanText.addScan, ScanText.confirmTitle, ScanText.bodyScanOnly,
            ScanText.reading, ScanText.cancelReading, ScanText.checkValues, ScanText.typeTheNumbers, ScanText.allScans,
            ScanText.noScans, ScanText.noScanValues, ScanText.choosePDF, ScanText.choosePhoto,
            ScanText.scanWithCamera, ScanText.typeNumbers, ScanText.saveScan, ScanText.fromReport,
            ScanText.workedOut, ScanText.alsoLogWeight, ScanText.alsoLogWeightCaption, ScanText.outOfRange,
            ScanText.numbersDontAddUp, ScanText.importFromReport, ScanText.deleteScan, ScanText.deleteTitle,
            ScanText.deleteMessage, ScanText.saveFailure, ScanText.deleteFailure, ScanText.fileProblem,
            ScanText.photoProblem, ScanText.cameraProblem, ScanText.placeholder, ScanText.dateTitle,
            ScanText.reportTypeTitle, ScanText.cancel, ScanText.back, ScanText.done,
            ScanText.sourceText(workedOut: false), ScanText.sourceText(workedOut: true),
            ScanText.flagText(.outOfRange(.weight)), ScanText.flagText(.numbersDontAddUp),
            ScanText.dateText(.now)
        ]
        for field in ScanField.allCases {
            texts.append(ScanText.fieldTitle(field))
            texts.append(ScanText.flagText(.outOfRange(field)))
            for units in [UnitSystem.metric, .imperial] {
                texts.append(ScanText.fieldUnit(field, units: units))
                texts.append(ScanText.editableText(72.4, for: field, units: units))
                texts.append(ScanText.valueText(72.4, for: field, units: units))
            }
        }
        for kind in ScanKind.allCases {
            texts.append(ScanText.kindTitle(kind))
        }
        for field in ScanField.allCases {
            #expect(!ScanText.fieldTitle(field).isEmpty)
        }
        for text in texts {
            #expect(!text.isEmpty)
            let lower = text.lowercased()
            #expect(!text.contains("—"))
            #expect(!lower.contains("error"))
            #expect(!lower.contains("invalid"))
            #expect(!lower.contains("failed"))
        }
    }
}
