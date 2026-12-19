// Sources/Features/Scans/ScanText.swift — user-facing words, units and validation helpers for body scan screens.
import Foundation
import NuMacroKit

enum ScanText {
    /// Row order on the confirm screen and in a scan's list card.
    static let fieldOrder: [ScanField] = [
        .weight, .bodyFatPercent, .leanMass, .fatMass, .skeletalMuscle, .visceralFat, .restingEnergy
    ]

    // MARK: Copy

    static let listTitle = String(localized: "Body scans")
    static let addScan = String(localized: "Add scan")
    static let confirmTitle = String(localized: "Check your scan")
    static let bodyScanOnly = String(localized: "Body scan reports only for now.")
    static let reading = String(localized: "Reading your report on this phone")
    static let cancelReading = String(localized: "Cancel reading")
    static let checkValues = String(localized: "Check these values before saving.")
    static let typeTheNumbers = String(localized: "Type the numbers from your report")
    static let allScans = String(localized: "All scans")
    static let noScans = String(localized: "No scans yet. Add a body scan report to keep your body fat up to date.")
    static let noScanValues = String(localized: "No body fat or mass values in this scan.")
    static let choosePDF = String(localized: "Choose a PDF")
    static let choosePhoto = String(localized: "Choose a photo")
    static let scanWithCamera = String(localized: "Scan with camera")
    static let typeNumbers = String(localized: "Type the numbers")
    static let saveScan = String(localized: "Save scan")
    static let fromReport = String(localized: "From your report")
    static let workedOut = String(localized: "Worked out")
    static let alsoLogWeight = String(localized: "Also log this weight")
    static let alsoLogWeightCaption = String(localized: "Adds the scan's weight to your weigh-in log.")
    static let outOfRange = String(localized: "Couldn't read this")
    static let numbersDontAddUp = String(localized: "These numbers don't add up. Check them against your report.")
    static let importFromReport = String(localized: "Import from a report")
    static let deleteScan = String(localized: "Delete scan")
    static let deleteTitle = String(localized: "Delete this scan?")
    static let deleteMessage = String(
        localized: "If this scan set your body fat, your profile goes back to the next newest scan, or keeps the number as your own estimate."
    )
    static let saveFailure = String(localized: "We couldn't save this scan. Please try again.")
    static let deleteFailure = String(localized: "We couldn't delete this scan. Please try again.")
    static let fileProblem = String(localized: "We couldn't open that file. Try another or type the numbers.")
    static let photoProblem = String(localized: "We couldn't open that photo. Try another or type the numbers.")
    static let cameraProblem = String(localized: "The camera closed before the scan finished. Try again or type the numbers.")
    static let placeholder = String(localized: "Add")
    static let dateTitle = String(localized: "Date")
    static let reportTypeTitle = String(localized: "Report type")
    static let cancel = String(localized: "Cancel")
    static let back = String(localized: "Back")
    static let done = String(localized: "Done")

    // MARK: Fields

    static func fieldTitle(_ field: ScanField) -> String {
        switch field {
        case .weight: String(localized: "Weight")
        case .bodyFatPercent: String(localized: "Body fat")
        case .leanMass: String(localized: "Lean mass")
        case .fatMass: String(localized: "Fat mass")
        case .skeletalMuscle: String(localized: "Skeletal muscle")
        case .visceralFat: String(localized: "Visceral fat")
        case .restingEnergy: String(localized: "Resting energy")
        }
    }

    static func fieldUnit(_ field: ScanField, units: UnitSystem) -> String {
        switch field {
        case .weight, .leanMass, .fatMass, .skeletalMuscle:
            units.weightUnit
        case .bodyFatPercent:
            "%"
        case .visceralFat:
            String(localized: "level")
        case .restingEnergy:
            "kcal"
        }
    }

    static func sourceText(workedOut: Bool) -> String {
        workedOut ? Self.workedOut : fromReport
    }

    static func flagText(_ flag: ScanFlag) -> String {
        switch flag {
        case .outOfRange: outOfRange
        case .numbersDontAddUp: numbersDontAddUp
        }
    }

    static func kindTitle(_ kind: ScanKind) -> String {
        switch kind {
        case .dexa: "DEXA"
        case .inBody: "InBody"
        case .other: String(localized: "Other")
        }
    }

    static func dateText(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .omitted)
    }

    // MARK: Draft values

    static func value(of field: ScanField, in draft: ScanDraft) -> Double? {
        switch field {
        case .weight: draft.weightKg
        case .bodyFatPercent: draft.bodyFatPercent
        case .leanMass: draft.leanMassKg
        case .fatMass: draft.fatMassKg
        case .skeletalMuscle: draft.skeletalMuscleKg
        case .visceralFat: draft.visceralFat
        case .restingEnergy: draft.restingEnergyKcal
        }
    }

    static func value(of field: ScanField, in scan: BodyScan) -> Double? {
        switch field {
        case .weight: scan.weightKg
        case .bodyFatPercent: scan.bodyFatPercent
        case .leanMass: scan.leanMassKg
        case .fatMass: scan.fatMassKg
        case .skeletalMuscle: scan.skeletalMuscleKg
        case .visceralFat: scan.visceralFat
        case .restingEnergy: scan.restingEnergyKcal
        }
    }

    static func outOfRangeFields(in flags: Set<ScanFlag>) -> Set<ScanField> {
        Set(flags.compactMap { flag in
            if case let .outOfRange(field) = flag { return field }
            return nil
        })
    }

    /// At least one of body fat %, lean mass or weight is present and in range.
    static func hasRequiredValue(_ draft: ScanDraft) -> Bool {
        draft.bodyFatPercent != nil || draft.leanMassKg != nil || draft.weightKg != nil
    }

    /// A report date in the future (noon is used for report dates) is saved as now, so a scan is never in the future.
    static func saveDate(reportDate: Date, now: Date, calendar: Calendar) -> Date {
        min(reportDate, now)
    }

    /// Fields to highlight on the confirm screen because the app isn't sure of them:
    /// values it worked out and values it couldn't read.
    static func fieldsToCheck(workedOut: Set<ScanField>, outOfRange: Set<ScanField>) -> Set<ScanField> {
        workedOut.union(outOfRange)
    }

    // MARK: Values in the user's units

    static func isMass(_ field: ScanField) -> Bool {
        switch field {
        case .weight, .leanMass, .fatMass, .skeletalMuscle: true
        case .bodyFatPercent, .visceralFat, .restingEnergy: false
        }
    }

    /// The value typed in a field: weights in the user's units, rounded to one decimal.
    static func editableText(_ value: Double, for field: ScanField, units: UnitSystem) -> String {
        if isMass(field) {
            return trimmed(UnitConverter.displayWeight(kg: value, in: units))
        }
        return trimmed(value)
    }

    /// Text typed in the user's units back to the stored value (kg for weights), rounded to one decimal.
    static func storedValue(fromText text: String, for field: ScanField, units: UnitSystem) -> Double? {
        guard let number = parseNumber(text) else { return nil }
        if isMass(field) {
            let kg = UnitConverter.kg(fromDisplay: number, in: units)
            return UnitConverter.roundHalfUp(kg, decimals: 1)
        }
        return UnitConverter.roundHalfUp(number, decimals: 1)
    }

    /// A stored value with its unit, for lists and the Progress card: "176.4 lb", "18.4 %", "1,650 kcal".
    static func valueText(_ value: Double, for field: ScanField, units: UnitSystem) -> String {
        switch field {
        case .weight, .leanMass, .fatMass, .skeletalMuscle:
            return units.weightText(kg: value)
        case .bodyFatPercent:
            return "\(decimal(value)) %"
        case .visceralFat:
            return decimal(value)
        case .restingEnergy:
            let whole = Int(UnitConverter.roundHalfUp(value))
            return "\(whole.formatted()) kcal"
        }
    }

    /// Reads a typed number, allowing a decimal comma and grouping commas.
    static func parseNumber(_ text: String) -> Double? {
        var plain = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "")
        guard !plain.isEmpty else { return nil }
        if plain.contains(",") && plain.contains(".") {
            plain = plain.replacingOccurrences(of: ",", with: "")
        } else if plain.contains(",") {
            let parts = plain.split(separator: ",", omittingEmptySubsequences: false)
            if parts.count > 1, let first = parts.first, first.count <= 3,
               parts.dropFirst().allSatisfy({ $0.count == 3 }) {
                plain = parts.joined()
            } else {
                plain = plain.replacingOccurrences(of: ",", with: ".")
            }
        }
        guard let value = Double(plain), value.isFinite else { return nil }
        return value
    }

    // MARK: Formatting

    private static func trimmed(_ value: Double) -> String {
        let rounded = UnitConverter.roundHalfUp(value, decimals: 1)
        if rounded == rounded.rounded() {
            return String(format: "%.0f", rounded)
        }
        return String(format: "%.1f", rounded)
    }

    private static func decimal(_ value: Double) -> String {
        UnitConverter.roundHalfUp(value, decimals: 1).formatted(.number.precision(.fractionLength(0...1)))
    }
}
