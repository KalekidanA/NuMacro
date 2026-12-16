// NuMacroKit/Tests/NuMacroKitTests/BMRTests.swift — exact checks for age, BMR and lean mass.
import Foundation
import Testing
@testable import NuMacroKit

private let tolerance = 1e-9

@Test func mifflinMale() {
    let value = BMR.mifflin(sex: .male, weightKg: 80, heightCm: 180, age: 30)
    #expect(abs(value - 1780.0) < tolerance)
}

@Test func mifflinFemale() {
    let value = BMR.mifflin(sex: .female, weightKg: 60, heightCm: 165, age: 28)
    #expect(abs(value - 1330.25) < tolerance)
}

@Test func leanMass() {
    let value = BMR.leanMass(weightKg: 80, bodyFatPercent: 20)
    #expect(abs(value - 64.0) < tolerance)
}

@Test func katchMcArdle() {
    let value = BMR.katch(leanMassKg: 64)
    #expect(abs(value - 1752.4) < tolerance)
}

@Test func ageWholeYears() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    let birth = try #require(calendar.date(from: DateComponents(year: 1996, month: 6, day: 15)))
    let dayBefore = try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 14)))
    let birthday = try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 15)))

    #expect(Age.years(birthDate: birth, on: dayBefore, calendar: calendar) == 29)
    #expect(Age.years(birthDate: birth, on: birthday, calendar: calendar) == 30)
}
