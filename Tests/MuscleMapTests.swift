// Tests/MuscleMapTests.swift — muscle map colours, mask names and legend text for the exercise guide.
import NuMacroKit
import SwiftUI
import Testing
import UIKit
@testable import NuMacro

struct MuscleMapTests {
    // #FF5A1F
    private static let primaryRGB = (r: 1.0, g: 90.0 / 255.0, b: 31.0 / 255.0)
    // #FFBB95
    private static let secondaryRGB = (r: 1.0, g: 187.0 / 255.0, b: 149.0 / 255.0)
    private static let dashes = ["\u{2014}", "\u{2013}"]

    @MainActor
    private func components(_ color: Color) -> (r: Double, g: Double, b: Double) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b))
    }

    @MainActor
    private func isColor(_ color: Color, _ expected: (r: Double, g: Double, b: Double)) -> Bool {
        let c = components(color)
        return abs(c.r - expected.r) < 0.01
            && abs(c.g - expected.g) < 0.01
            && abs(c.b - expected.b) < 0.01
    }

    @Test @MainActor func squatColoursQuadsPrimaryAndGlutesCoreSecondary() throws {
        let catalog = try ExerciseCatalog.load()
        let squat = try #require(catalog.first { $0.id == "barbell-back-squat" })
        #expect(squat.primary == .quads)
        #expect(Set(squat.secondary) == [.glutes, .core])

        let colors = MuscleMapView.colors(for: squat)
        #expect(colors.count == 3)
        let quads = try #require(colors[.quads])
        let glutes = try #require(colors[.glutes])
        let core = try #require(colors[.core])
        #expect(isColor(quads, Self.primaryRGB))
        #expect(isColor(glutes, Self.secondaryRGB))
        #expect(isColor(core, Self.secondaryRGB))
    }

    @Test @MainActor func primaryColourWinsWhenListedAsSecondaryToo() throws {
        let colors = MuscleMapView.colors(primary: .quads, secondary: [.quads, .glutes])
        #expect(colors.count == 2)
        let quads = try #require(colors[.quads])
        #expect(isColor(quads, Self.primaryRGB))
    }

    @Test func everyMuscleGroupHasAFrontOrBackMaskName() {
        for sex in Sex.allCases {
            var covered: Set<MuscleGroup> = []
            let allNames = MuscleMapView.maskNames(sex: sex)
            for side in MuscleMapView.Side.allCases {
                for group in MuscleMapView.groups(on: side) {
                    let name = MuscleMapView.maskName(sex: sex, view: side, group: group)
                    #expect(allNames.contains(name), "Missing mask name \(name)")
                    #expect(name.hasPrefix("musclemap-\(sex.rawValue)-\(side.rawValue)-"))
                    covered.insert(group)
                }
            }
            #expect(covered == Set(MuscleGroup.allCases), "Uncovered: \(Set(MuscleGroup.allCases).subtracting(covered))")
        }
    }

    @Test @MainActor func maleMapAssetsExist() {
        var names = [
            MuscleMapView.baseName(sex: .male, view: .front),
            MuscleMapView.baseName(sex: .male, view: .back)
        ]
        names += MuscleMapView.maskNames(sex: .male)
        let missing = names.filter { UIImage(named: $0) == nil }
        #expect(missing.isEmpty, "Missing muscle map images: \(missing)")
    }

    @Test @MainActor func legendListsSquatMusclesPrimaryFirst() throws {
        let catalog = try ExerciseCatalog.load()
        let squat = try #require(catalog.first { $0.id == "barbell-back-squat" })
        let items = HowToCard.legend(for: squat)
        #expect(items.map(\.group) == [.quads, .glutes, .core])
        #expect(items[0].name == "Quads")
        #expect(items[0].role == "Primary")
        #expect(items[1].role == "Secondary")
        #expect(items[2].role == "Secondary")
        #expect(isColor(items[0].color, Self.primaryRGB))
        #expect(isColor(items[1].color, Self.secondaryRGB))
    }

    @Test @MainActor func legendDuplicatesSecondaryOnlyOnce() {
        let exercise = Exercise(
            id: "test-move",
            name: "Test move",
            pattern: .squat,
            primary: .quads,
            secondary: [.glutes, .glutes, .quads, .core],
            loadType: .barbell,
            equipment: [.fullGym],
            minExperience: .beginner,
            isCompound: true,
            isHeavy: false,
            isHighImpact: false,
            isTimed: false,
            avoidFor: [],
            startLoadFactor: 0,
            priority: 1,
            cue: "Test cue."
        )
        let items = HowToCard.legend(for: exercise)
        #expect(items.map(\.group) == [.quads, .glutes, .core])
        #expect(items.filter(\.isPrimary).count == 1)
    }

    @Test @MainActor func legendTextHasNoDashes() throws {
        let catalog = try ExerciseCatalog.load()
        for exercise in catalog {
            for item in HowToCard.legend(for: exercise) {
                for dash in Self.dashes {
                    #expect(!item.name.contains(dash), "Dash in \(item.name)")
                    #expect(!item.role.contains(dash), "Dash in \(item.role)")
                }
            }
        }
    }
}
