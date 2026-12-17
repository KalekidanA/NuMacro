// NuMacroKit/Tests/NuMacroKitTests/ExerciseCatalogTests.swift — the bundled exercises load, follow the catalog rules, and the checks catch mistakes.
import Foundation
import Testing
@testable import NuMacroKit

struct ExerciseCatalogTests {
    private func exercise(
        id: String = "test-move", name: String = "Test move", pattern: MovementPattern = .squat,
        primary: MuscleGroup = .quads, secondary: [MuscleGroup] = [], loadType: LoadType = .dumbbell,
        equipment: [Equipment] = [.fullGym], minExperience: Experience = .beginner,
        avoidFor: [Injury] = [], factor: Double = 0.1, priority: Int = 1, cue: String = "Move well."
    ) -> Exercise {
        Exercise(
            id: id, name: name, pattern: pattern, primary: primary, secondary: secondary, loadType: loadType,
            equipment: equipment, minExperience: minExperience, isCompound: true, avoidFor: avoidFor,
            startLoadFactor: factor, priority: priority, cue: cue
        )
    }

    @Test func bundledCatalogIsValidAndSorted() throws {
        let catalog = try ExerciseCatalog.load()
        #expect(catalog.count >= 10)
        #expect(ExerciseCatalog.problems(in: catalog) == [])
        #expect(catalog.map(\.id) == catalog.map(\.id).sorted())
    }

    @Test func bundledCatalogHasFullSizeAndCoverage() throws {
        let catalog = try ExerciseCatalog.load()
        #expect(catalog.count >= 150)
        #expect(ExerciseCatalog.problems(in: catalog) == [])
        #expect(ExerciseCatalog.coverageProblems(in: catalog) == [])
    }

    @Test func samplesCoverTheirPatternsAndEverySetting() throws {
        let catalog = try ExerciseCatalog.load()
        let patterns: Set<MovementPattern> = [
            .squat, .hinge, .horizontalPush, .verticalPush, .horizontalPull, .verticalPull,
            .lunge, .lateralRaise, .elbowFlexion, .coreBrace
        ]
        #expect(patterns.isSubset(of: Set(catalog.map(\.pattern))))
        #expect(Set(catalog.flatMap(\.equipment)) == Set(Equipment.allCases))
    }

    @Test func validEntryHasNoProblems() {
        #expect(ExerciseCatalog.problems(in: [exercise()]).isEmpty)
    }

    @Test func eachBrokenRuleGivesOneProblem() {
        let broken = [
            exercise(id: "Test Move"),
            exercise(name: " "),
            exercise(cue: ""),
            exercise(cue: "Sit down \u{2014} stand up."),
            exercise(equipment: []),
            exercise(factor: 1.6),
            exercise(factor: 0),
            exercise(loadType: .band, factor: 0.1),
            exercise(equipment: [.fullGym, .homeDumbbells, .bodyweight]),
            exercise(loadType: .bodyweight, equipment: [.fullGym, .bodyweight], factor: 0),
            exercise(equipment: [.homeDumbbells]),
            exercise(secondary: [.quads]),
            exercise(priority: 4)
        ]
        for entry in broken {
            #expect(ExerciseCatalog.problems(in: [entry]).count == 1, "\(entry)")
        }
        #expect(ExerciseCatalog.problems(in: [exercise(), exercise()]) == ["test-move: id is used more than once"])
    }

    @Test func coverageCountsEachSetting() {
        let moves = (1...4).map { exercise(id: "squat-\($0)") }
        let lines = ExerciseCatalog.coverageProblems(in: moves)
        #expect(!lines.contains { $0.hasPrefix("squat:") && $0.hasSuffix("fullGym") })
        #expect(lines.contains("squat: 0 of 2 for homeDumbbells"))
        #expect(lines.contains("squat: 0 of 2 for bodyweight"))
        #expect(lines.contains("hinge: 0 of 4 for fullGym"))
        #expect(!lines.contains { $0.hasPrefix("chestFly:") && $0.hasSuffix("for bodyweight") })
    }

    @Test func coverageUsesTheFallbackMuscleForInjuries() {
        let kneeLine = "squat: no beginner exercise or fallback for knee injury"
        let unsafe = exercise(id: "deep-squat", avoidFor: [.knee])
        #expect(ExerciseCatalog.coverageProblems(in: [unsafe]).contains(kneeLine))

        let fallback = exercise(id: "wall-sit", pattern: .kneeExtension)
        #expect(!ExerciseCatalog.coverageProblems(in: [unsafe, fallback]).contains(kneeLine))

        let tooHard = exercise(id: "wall-sit", pattern: .kneeExtension, minExperience: .experienced)
        #expect(ExerciseCatalog.coverageProblems(in: [unsafe, tooHard]).contains(kneeLine))
    }
}
