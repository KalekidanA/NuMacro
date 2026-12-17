// NuMacroKit/Tests/NuMacroKitTests/UnitConverterTests.swift — exact checks for unit conversions and rounding.
import Foundation
import Testing
@testable import NuMacroKit

private let tolerance = 1e-9

@Test func kilogramsToPounds() {
    let pounds = UnitConverter.kgToLb(80)
    #expect(abs(pounds - 176.369808) < 1e-6)
    #expect(UnitConverter.roundHalfUp(pounds, decimals: 1) == 176.4)
}

@Test func poundsToKilogramsRoundTrip() {
    let kg = UnitConverter.lbToKg(176.4)
    #expect(abs(UnitConverter.kgToLb(kg) - 176.4) < tolerance)
}

@Test func centimetersToFeetAndInches() {
    let height = UnitConverter.cmToFeetAndInches(180)
    #expect(height.feet == 5)
    #expect(abs(height.inches - 10.8661417) < 1e-6)
}

@Test func displayHeightNeverShowsTwelveInches() {
    let almostSixFeet = UnitConverter.cmToFeetAndWholeInches(182.5)
    #expect(almostSixFeet.feet == 6)
    #expect(almostSixFeet.inches == 0)
    let average = UnitConverter.cmToFeetAndWholeInches(180)
    #expect(average.feet == 5)
    #expect(average.inches == 11)
}

@Test func feetAndInchesToCentimeters() {
    let cm = UnitConverter.feetAndInchesToCm(feet: 5, inches: 12)
    #expect(abs(cm - 182.88) < tolerance)
}

@Test func roundingHalfUp() {
    #expect(UnitConverter.roundHalfUp(176.369808, decimals: 1) == 176.4)
    #expect(UnitConverter.roundHalfUp(1.25, decimals: 1) == 1.3)
    #expect(UnitConverter.roundHalfUp(2.5) == 3.0)
    #expect(UnitConverter.roundHalfUpInt(3116.0) == 3116)
    #expect(UnitConverter.roundToStep(2684, step: 10) == 2680)
    #expect(UnitConverter.roundToStep(2685, step: 10) == 2690)
}

@Test func weightUnitNames() {
    #expect(UnitSystem.imperial.weightUnit == "lb")
    #expect(UnitSystem.metric.weightUnit == "kg")
}

@Test func displayWeightInChosenUnit() {
    #expect(UnitConverter.displayWeight(kg: 80, in: .imperial) == 176.4)
    #expect(UnitConverter.displayWeight(kg: 80.04, in: .metric) == 80.0)
    #expect(abs(UnitConverter.kg(fromDisplay: 176.4, in: .imperial) - 80) < 0.05)
    #expect(UnitConverter.kg(fromDisplay: 80.5, in: .metric) == 80.5)
}

@Test func displayHeightInChosenUnit() {
    #expect(UnitConverter.displayHeight(cm: 175, in: .imperial) == "5 ft 9 in")
    #expect(UnitConverter.displayHeight(cm: 175.26, in: .metric) == "175 cm")
    #expect(UnitConverter.roundHalfUp(UnitConverter.cm(feet: 5, inches: 9), decimals: 1) == 175.3)
    #expect(UnitConverter.displayHeight(cm: 182.5, in: .imperial) == "6 ft 0 in")
    #expect(UnitConverter.displayHeight(cm: UnitConverter.cm(feet: 6, inches: 0), in: .imperial) == "6 ft 0 in")
}
