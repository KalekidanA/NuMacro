// Tests/WeeklyMuscleCardTests.swift — weekly muscle map colours, legend, empty state and the Kit call.
import Foundation
import NuMacroKit
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import NuMacro

@MainActor
struct WeeklyMuscleCardTests {
    // #FFD9C7
    private static let lightRGB = (r: 1.0, g: 217.0 / 255.0, b: 199.0 / 255.0)
    // #FFA67E
    private static let buildingRGB = (r: 1.0, g: 166.0 / 255.0, b: 126.0 / 255.0)
    // #FF5A1F
    private static let onTargetRGB = (r: 1.0, g: 90.0 / 255.0, b: 31.0 / 255.0)
    // #C2410C
    private static let aboveRGB = (r: 194.0 / 255.0, g: 65.0 / 255.0, b: 12.0 / 255.0)

    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC, a Thursday

    private func components(_ color: Color) -> (r: Double, g: Double, b: Double) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b))
    }

    private func isColor(_ color: Color, _ expected: (r: Double, g: Double, b: Double)) -> Bool {
        let c = components(color)
        return abs(c.r - expected.r) < 0.01
            && abs(c.g - expected.g) < 0.01
            && abs(c.b - expected.b) < 0.01
    }

    private func makeModel(onboarded: Bool = true) throws -> (AppModel, Calendar) {
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let model = try AppModel(
            container: try AppSchema.makeContainer(inMemory: true),
            health: FakeHealth(), defaults: defaults, calendar: utc, now: start
        )
        if onboarded {
            let profile = UserProfile(
                sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
                startWeightKg: 80, trainingDaysPerWeek: 3, startDate: start
            )
            try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        }
        return (model, utc)
    }

    @discardableResult
    private func train(_ model: AppModel, on date: Date) throws -> String {
        try model.startWorkout(now: date)
        let first = try #require(model.activeWorkout?.planned.first)
        for _ in 0..<first.prescription.sets {
            try model.logSet(LoggedSet(loadKg: 60, reps: 8), exerciseID: first.exerciseID, now: date)
        }
        _ = try model.finishWorkout(now: date.addingTimeInterval(3_600))
        return first.exerciseID
    }

    // MARK: Colours

    @Test func colourForEachLevel() {
        #expect(WeeklyMuscleCard.color(for: .none) == nil)
        let light = WeeklyMuscleCard.color(for: .light)
        let building = WeeklyMuscleCard.color(for: .building)
        let onTarget = WeeklyMuscleCard.color(for: .onTarget)
        let above = WeeklyMuscleCard.color(for: .above)
        #expect(light.map { isColor($0, Self.lightRGB) } ?? false)
        #expect(building.map { isColor($0, Self.buildingRGB) } ?? false)
        #expect(onTarget.map { isColor($0, Self.onTargetRGB) } ?? false)
        #expect(above.map { isColor($0, Self.aboveRGB) } ?? false)
    }

    @Test func mapColoursUseEachGroupsLevelAndSkipNone() {
        let levels: [MuscleGroup: WeeklyMuscleSummary.Level] = [
            .chest: .light,
            .back: .building,
            .quads: .onTarget,
            .glutes: .above,
            .core: .none
        ]
        let colors = WeeklyMuscleCard.colors(for: levels)
        #expect(colors.count == 4)
        #expect(colors[.core] == nil)
        #expect(colors[.chest].map { isColor($0, Self.lightRGB) } ?? false)
        #expect(colors[.back].map { isColor($0, Self.buildingRGB) } ?? false)
        #expect(colors[.quads].map { isColor($0, Self.onTargetRGB) } ?? false)
        #expect(colors[.glutes].map { isColor($0, Self.aboveRGB) } ?? false)
        #expect(WeeklyMuscleCard.colors(for: [:]).isEmpty)
    }

    @Test func legendListsTheFourColouredLevels() {
        let legend = WeeklyMuscleCard.legend
        #expect(legend.map(\.title) == ["Light", "Building", "On target", "Above"])
        #expect(legend.map(\.level) == [.light, .building, .onTarget, .above])
        #expect(isColor(legend[0].color, Self.lightRGB))
        #expect(isColor(legend[1].color, Self.buildingRGB))
        #expect(isColor(legend[2].color, Self.onTargetRGB))
        #expect(isColor(legend[3].color, Self.aboveRGB))
        for item in legend {
            #expect(!item.title.contains("\u{2014}"))
        }
    }

    // MARK: Empty week

    @Test func emptyWeekShowsTheEmptyLine() {
        let empty = WeeklyMuscleSummary(
            sets: Dictionary(uniqueKeysWithValues: MuscleGroup.allCases.map { ($0, 0.0) }),
            levels: Dictionary(uniqueKeysWithValues: MuscleGroup.allCases.map { ($0, .none) }),
            lines: []
        )
        #expect(WeeklyMuscleCard.isEmpty(empty))
        #expect(WeeklyMuscleCard.isEmpty(nil))
        #expect(WeeklyMuscleCard.emptyLine == "Your first workout this week will show up here.")
        #expect(!WeeklyMuscleCard.emptyLine.contains("\u{2014}"))
    }

    @Test func trainedWeekIsNotEmpty() {
        let summary = WeeklyMuscleSummary(
            sets: [.quads: 3, .glutes: 1.5, .core: 1.5],
            levels: [.quads: .light, .glutes: .light, .core: .light],
            lines: ["Quads: 3 of 8 sets so far"]
        )
        #expect(!WeeklyMuscleCard.isEmpty(summary))
    }

    // MARK: Model call

    @Test func noProfileGivesNilSummary() throws {
        let (model, _) = try makeModel(onboarded: false)
        #expect(model.weeklyMuscleSummary(on: start) == nil)
    }

    @Test func freshWeekHasNoColouredMuscles() throws {
        let (model, _) = try makeModel()
        let summary = try #require(model.weeklyMuscleSummary(on: start))
        #expect(WeeklyMuscleCard.isEmpty(summary))
        #expect(WeeklyMuscleCard.colors(for: summary.levels).isEmpty)
    }

    @Test func linesAndLevelsComeFromTheKitUnchanged() throws {
        let (model, calendar) = try makeModel()
        let exerciseID = try train(model, on: start)
        let exercise = try #require(model.exercise(exerciseID))

        let appSummary = try #require(model.weeklyMuscleSummary(on: start))
        let plan = try #require(model.program(on: start))
        let logs = model.workouts.map {
            WorkoutLog(startedAt: $0.startedAt, finishedAt: $0.finishedAt, logged: $0.logged)
        }
        let kitSummary = WeeklyMuscleSummary.make(
            workouts: logs, catalog: AppModel.catalog, plan: plan, today: start, calendar: calendar
        )

        #expect(appSummary == kitSummary)
        #expect(appSummary.lines == kitSummary.lines)
        #expect(appSummary.sets == kitSummary.sets)
        #expect((appSummary.sets[exercise.primary] ?? 0) > 0)
        let colors = WeeklyMuscleCard.colors(for: appSummary.levels)
        #expect(colors[exercise.primary] != nil)
    }

    @Test func lastWeeksWorkoutDoesNotColourThisWeek() throws {
        let (model, _) = try makeModel()
        // Sunday before this week's Monday (2025-12-29).
        let lastSunday = start.addingTimeInterval(-4 * 86_400)
        try train(model, on: lastSunday)
        let summary = try #require(model.weeklyMuscleSummary(on: start))
        #expect(WeeklyMuscleCard.isEmpty(summary))
        #expect(summary.sets.values.allSatisfy { $0 == 0 })
    }
}
