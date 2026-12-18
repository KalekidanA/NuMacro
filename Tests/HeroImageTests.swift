// Tests/HeroImageTests.swift — hero photo names, workout mapping, CREDITS rows and gradient fallback.
import NuMacroKit
import Testing
import UIKit
@testable import NuMacro

struct HeroImageTests {
    private static let expectedNames: Set<String> = [
        "hero-today", "hero-train", "hero-eat", "hero-progress",
        "hero-push", "hero-pull", "hero-legs", "hero-upper", "hero-lower",
        "hero-fullbody", "hero-cardio", "hero-rest"
    ]

    @Test func everyScreenAndWorkoutTypeMapsToAUniqueValidName() {
        let screenNames = HeroImage.Screen.allCases.map { HeroImage.name(for: $0) }
        let typeNames = HeroImage.WorkoutType.allCases.map { HeroImage.name(for: $0) }
        let names = screenNames + typeNames
        #expect(Set(names).count == names.count)
        #expect(Set(names) == Self.expectedNames)
        for name in names {
            #expect(HeroImage.isValidAssetName(name), "Invalid hero name: \(name)")
            #expect(name.hasPrefix("hero-"))
        }
        #expect(HeroImage.allNames == names)
    }

    @Test func screenNamesAreExact() {
        #expect(HeroImage.name(for: .today) == "hero-today")
        #expect(HeroImage.name(for: .train) == "hero-train")
        #expect(HeroImage.name(for: .eat) == "hero-eat")
        #expect(HeroImage.name(for: .progress) == "hero-progress")
    }

    @Test func workoutTypesMapToTheirPhotos() {
        #expect(HeroImage.name(for: DayKind.push) == "hero-push")
        #expect(HeroImage.name(for: DayKind.pull) == "hero-pull")
        #expect(HeroImage.name(for: DayKind.legs) == "hero-legs")
        #expect(HeroImage.name(for: DayKind.upperA) == "hero-upper")
        #expect(HeroImage.name(for: DayKind.upperB) == "hero-upper")
        #expect(HeroImage.name(for: DayKind.lowerA) == "hero-lower")
        #expect(HeroImage.name(for: DayKind.lowerB) == "hero-lower")
        #expect(HeroImage.name(for: DayKind.fullBodyA) == "hero-fullbody")
        #expect(HeroImage.name(for: DayKind.fullBodyB) == "hero-fullbody")
        #expect(HeroImage.name(for: DayKind.fullBodyC) == "hero-fullbody")
        #expect(HeroImage.name(for: HeroImage.WorkoutType.cardio) == "hero-cardio")
        #expect(HeroImage.name(for: nil as DayKind?) == "hero-rest")
    }

    @Test func everyProgramDayHasAValidHeroName() {
        for kind in DayKind.allCases {
            let name = HeroImage.name(for: kind)
            #expect(HeroImage.isValidAssetName(name))
            #expect(Self.expectedNames.contains(name))
        }
    }

    @Test func everyNameAppearsInCredits() throws {
        let testFile = URL(fileURLWithPath: #filePath)
        let repoRoot = testFile.deletingLastPathComponent().deletingLastPathComponent()
        let creditsURL = repoRoot.appendingPathComponent("Sources/Resources/Photos/CREDITS.md")
        let credits = try String(contentsOf: creditsURL, encoding: .utf8)
        for name in HeroImage.allNames {
            #expect(credits.contains(name), "Missing from CREDITS.md: \(name)")
        }
    }

    @Test func heroCatalogIsPresent() throws {
        let testFile = URL(fileURLWithPath: #filePath)
        let repoRoot = testFile.deletingLastPathComponent().deletingLastPathComponent()
        let catalog = repoRoot.appendingPathComponent("Sources/Resources/HeroPhotos.xcassets/Contents.json")
        let contents = try String(contentsOf: catalog, encoding: .utf8)
        #expect(contents.contains("\"info\""))
    }

    @Test @MainActor func missingAssetFallsBackToGradient() {
        #expect(HeroImage.image(named: "hero-not-bundled") == nil)
        #expect(HeroImage.image(named: "") == nil)
        #expect(HeroImage.source(for: "hero-not-bundled") == .fallback)
        #expect(HeroImage.source(for: "hero-not-bundled", exists: { _ in false }) == .fallback)
        #expect(
            HeroImage.source(for: "hero-push", exists: { $0 == "hero-push" }) == .asset("hero-push")
        )
        #expect(HeroImage.source(for: .eat, exists: { $0 == "hero-eat" }) == .asset("hero-eat"))
        #expect(HeroImage.source(for: .eat, exists: { _ in false }) == .fallback)
        #expect(HeroImage.source(for: HeroImage.WorkoutType.rest, exists: { $0 == "hero-rest" }) == .asset("hero-rest"))
        // Odd names are refused even if the lookup would say yes.
        #expect(HeroImage.source(for: "../secret", exists: { _ in true }) == .fallback)
        #expect(HeroImage.source(for: "hero push", exists: { _ in true }) == .fallback)
    }
}
