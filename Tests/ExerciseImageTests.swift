// Tests/ExerciseImageTests.swift — exercise figure image names, placeholder fallback and catalog ids.
import NuMacroKit
import Testing
import UIKit
@testable import NuMacro

struct ExerciseImageTests {
    @Test func imageNamesUseTheKindSuffix() {
        #expect(ExerciseImage.imageName(exerciseID: "barbell-back-squat", kind: .icon) == "barbell-back-squat-icon")
        #expect(ExerciseImage.imageName(exerciseID: "barbell-back-squat", kind: .start) == "barbell-back-squat-start")
        #expect(ExerciseImage.imageName(exerciseID: "barbell-back-squat", kind: .end) == "barbell-back-squat-end")
    }

    @Test @MainActor func missingImageFallsBackToPlaceholder() {
        #expect(ExerciseImage.source(exerciseID: "not-a-real-exercise", kind: .icon) == .placeholder)
        #expect(ExerciseImage.source(exerciseID: "barbell-back-squat", kind: .start, exists: { _ in false }) == .placeholder)
        #expect(
            ExerciseImage.source(
                exerciseID: "barbell-back-squat",
                kind: .start,
                exists: { $0 == "barbell-back-squat-start" }
            ) == .asset("barbell-back-squat-start")
        )
    }

    @Test func everyCatalogIDGivesValidImageNames() throws {
        let catalog = try ExerciseCatalog.load()
        #expect(!catalog.isEmpty)
        for exercise in catalog {
            for kind in ExerciseImage.Kind.allCases {
                let name = ExerciseImage.imageName(exerciseID: exercise.id, kind: kind)
                #expect(ExerciseImage.isValidAssetName(name), "Invalid image name: \(name)")
            }
        }
    }

    @Test @MainActor func everyExerciseHasStartEndAndIconAssets() throws {
        let catalog = try ExerciseCatalog.load()
        var missing: [String] = []
        for exercise in catalog {
            for kind in ExerciseImage.Kind.allCases {
                let name = ExerciseImage.imageName(exerciseID: exercise.id, kind: kind)
                if UIImage(named: name) == nil { missing.append(name) }
            }
        }
        #expect(missing.isEmpty, "Missing exercise images: \(missing)")
    }

    @Test @MainActor func everyMaleMuscleMapAssetExists() {
        let views: [(String, [String])] = [
            ("front", ["chest", "shoulders", "back", "biceps", "core", "quads", "calves"]),
            ("back", ["shoulders", "back", "triceps", "glutes", "hamstrings", "calves"])
        ]
        var names: [String] = []
        for (view, masks) in views {
            names.append("musclemap-male-\(view)")
            for group in masks { names.append("musclemap-male-\(view)-\(group)") }
        }
        let missing = names.filter { UIImage(named: $0) == nil }
        #expect(missing.isEmpty, "Missing muscle map images: \(missing)")
    }
}
