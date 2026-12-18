// NuMacroKit/Sources/NuMacroKit/Import/ScanValidator.swift — accepted ranges, add-up checks and worked-out body fat.
import Foundation

/// Rules are in plan 2.12 step 4.
public enum ScanValidator {
    public static let ranges: [ScanField: ClosedRange<Double>] = [
        .weight: 20...400,
        .bodyFatPercent: 3...60,
        .leanMass: 10...150,
        .fatMass: 1...200,
        .skeletalMuscle: 5...100,
        .visceralFat: 1...30,
        .restingEnergy: 800...4_500
    ]

    public static func check(_ draft: ScanDraft) -> ScanDraft {
        var result = draft
        result.flags = []

        for field in ScanField.allCases {
            guard let value = result.value(for: field) else { continue }
            if let range = ranges[field], value.isFinite, range.contains(value) { continue }
            result.setValue(nil, for: field)
            result.workedOut.remove(field)
            result.flags.insert(.outOfRange(field))
        }
        result.workedOut = result.workedOut.filter { result.value(for: $0) != nil }

        // A missing body fat % is worked out from fat mass and weight.
        if result.bodyFatPercent == nil,
           let weight = result.weightKg, weight > 0,
           let fat = result.fatMassKg {
            let workedOut = UnitConverter.roundHalfUp(fat / weight * 100, decimals: 1)
            if ranges[.bodyFatPercent]?.contains(workedOut) == true {
                result.bodyFatPercent = workedOut
                result.workedOut.insert(.bodyFatPercent)
            }
        }

        if let weight = result.weightKg, weight > 0 {
            if let lean = result.leanMassKg, let fat = result.fatMassKg,
               abs(lean + fat - weight) > 0.05 * weight {
                result.flags.insert(.numbersDontAddUp)
            }
            if let bodyFat = result.bodyFatPercent, let fat = result.fatMassKg,
               abs(fat - weight * bodyFat / 100) > 0.015 * weight {
                result.flags.insert(.numbersDontAddUp)
            }
        }
        return result
    }
}
