// NuMacroKit/Tests/NuMacroKitTests/SmokeTests.swift — proves the package builds and core types behave.
import Foundation
import Testing
@testable import NuMacroKit

@Test func trainingHoursPerWeek() {
    let profile = UserProfile(
        sex: .male,
        birthDate: Date(timeIntervalSince1970: 0),
        heightCm: 180,
        startWeightKg: 80,
        trainingDaysPerWeek: 4,
        sessionMinutes: 60,
        startDate: Date(timeIntervalSince1970: 0)
    )
    #expect(profile.trainingHoursPerWeek == 4.0)
}

@Test func goalDirections() {
    #expect(Goal.loseFat.direction == -1)
    #expect(Goal.buildMuscle.direction == 1)
    #expect(Goal.maintain.direction == 0)
}

@Test func profileRoundTripsThroughJSON() throws {
    let profile = UserProfile(
        sex: .female,
        birthDate: Date(timeIntervalSince1970: 0),
        heightCm: 165,
        startWeightKg: 60,
        allergens: [.peanut, .egg],
        startDate: Date(timeIntervalSince1970: 0)
    )
    let data = try JSONEncoder().encode(profile)
    let decoded = try JSONDecoder().decode(UserProfile.self, from: data)
    #expect(decoded == profile)
}
