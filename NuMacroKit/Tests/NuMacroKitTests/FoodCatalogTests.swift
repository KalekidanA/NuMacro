// NuMacroKit/Tests/NuMacroKitTests/FoodCatalogTests.swift — the bundled foods load, follow the catalog rules, and the checks catch mistakes.
import Foundation
import Testing
@testable import NuMacroKit

struct FoodCatalogTests {
    private func food(
        id: String = "usda:1", name: String = "Test food", kcal: Double = 100,
        protein: Double = 10, carbs: Double = 10, fat: Double = 2,
        portions: [FoodPortion] = [FoodPortion(label: "cup", grams: 100)]
    ) -> Food {
        Food(
            id: id, name: name, per100g: Nutrients(kcal: kcal, protein: protein, carbs: carbs, fat: fat),
            portions: portions
        )
    }

    @Test func bundledFoodsAreValidAndSorted() throws {
        let foods = try FoodCatalog.load()
        #expect(foods.count >= 5_000)
        #expect((400...500).contains(foods.filter(\.isCommon).count))
        #expect(FoodCatalog.problems(in: foods) == [])
        #expect(foods.map(\.id) == foods.map(\.id).sorted())
    }

    @Test func namesAreUniqueAndHaveNoSurveyCodes() throws {
        let names = try FoodCatalog.load().map(\.name)
        #expect(Set(names.map { $0.lowercased() }).count == names.count)
        #expect(names.filter { $0.contains("NFS") || $0.contains("NS as to") } == [])
    }

    @Test func rawFoodsStartWith100Grams() throws {
        let foods = try FoodCatalog.load()
        let chicken = try #require(foods.first { $0.name == "Chicken breast, raw" })
        #expect(chicken.defaultAmount.grams == 100)
        #expect(chicken.per100g.kcal == 120)
        #expect(!chicken.isCommon)
    }

    @Test func missingValuesStayUnknown() throws {
        let foods = try FoodCatalog.load()
        let quinoa = try #require(foods.first { $0.name == "Quinoa, dry" })
        #expect(quinoa.per100g.sugar == nil)
        #expect(quinoa.per100g.fiber == 7)
    }

    @Test func checksCatchMistakes() {
        let broken: [(Food, String)] = [
            (food(name: " "), "name is empty"),
            (food(name: "Egg \u{2014} boiled"), "name has an em-dash"),
            (food(kcal: 903), "calories are not from 0 to 902"),
            (food(protein: -1), "protein, carbs or fat is not from 0 to 100"),
            (food(protein: 50, carbs: 50, fat: 6), "protein, carbs and fat add up to more than 105"),
            (food(portions: []), "portions are empty"),
            (food(portions: [FoodPortion(label: "cup", grams: 0)]), "a portion is not over 0 g")
        ]
        for (food, problem) in broken {
            #expect(FoodCatalog.problems(in: [food]) == ["usda:1: \(problem)"])
        }
        #expect(FoodCatalog.problems(in: [food(), food()]) == ["usda:1: id is used more than once"])
    }
}
