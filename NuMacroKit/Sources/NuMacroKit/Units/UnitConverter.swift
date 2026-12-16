// NuMacroKit/Sources/NuMacroKit/Units/UnitConverter.swift — metric/imperial conversions and half-up rounding.
import Foundation

public enum UnitConverter {
    public static let poundsPerKilogram = 2.2046226
    public static let centimetersPerInch = 2.54

    // MARK: Weight

    public static func kgToLb(_ kg: Double) -> Double {
        kg * poundsPerKilogram
    }

    public static func lbToKg(_ lb: Double) -> Double {
        lb / poundsPerKilogram
    }

    // MARK: Height

    public static func cmToInches(_ cm: Double) -> Double {
        cm / centimetersPerInch
    }

    public static func inchesToCm(_ inches: Double) -> Double {
        inches * centimetersPerInch
    }

    /// Splits a height in cm into whole feet and remaining inches.
    public static func cmToFeetAndInches(_ cm: Double) -> (feet: Int, inches: Double) {
        let totalInches = cmToInches(cm)
        let feet = Int((totalInches / 12).rounded(.towardZero))
        return (feet, totalInches - Double(feet) * 12)
    }

    /// Height for display, rounded to the nearest inch (never "5 ft 12 in").
    public static func cmToFeetAndWholeInches(_ cm: Double) -> (feet: Int, inches: Int) {
        let total = roundHalfUpInt(cmToInches(cm))
        return (total / 12, total % 12)
    }

    public static func feetAndInchesToCm(feet: Int, inches: Double) -> Double {
        inchesToCm(Double(feet) * 12 + inches)
    }

    // MARK: Rounding

    /// Rounds half away from zero (half-up for positive values) to the given decimal places.
    public static func roundHalfUp(_ value: Double, decimals: Int = 0) -> Double {
        let factor = pow(10.0, Double(decimals))
        let scaled = value * factor
        let rounded = (scaled + (scaled >= 0 ? 0.5 : -0.5)).rounded(.towardZero)
        return rounded / factor
    }

    /// Rounds half-up to a whole number.
    public static func roundHalfUpInt(_ value: Double) -> Int {
        Int(roundHalfUp(value))
    }

    /// Rounds to the nearest step, half-up (e.g. step 10 for calorie targets).
    public static func roundToStep(_ value: Double, step: Double) -> Double {
        guard step > 0 else { return value }
        return roundHalfUp(value / step) * step
    }
}
