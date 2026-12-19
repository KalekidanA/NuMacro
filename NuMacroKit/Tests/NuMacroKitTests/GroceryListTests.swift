// NuMacroKit/Tests/NuMacroKitTests/GroceryListTests.swift — buyable amounts, grouping and rounding on the grocery list.
import Foundation
import Testing
@testable import NuMacroKit

struct GroceryListTests {
    private static let bundled = Result {
        MealPlanner(catalog: try RecipeCatalog.load(), foods: try FoodCatalog.load())
    }

    private func planner() throws -> MealPlanner { try Self.bundled.get() }

    private func planned(_ items: [(String, Double)]) -> PlannedMeal {
        PlannedMeal(
            meal: .lunch, recipeID: "test",
            items: items.map { PlannedItem(ingredient: $0.0, grams: $0.1) },
            nutrients: .zero, target: .zero
        )
    }

    private func item(_ id: String, in list: GroceryList) -> GroceryList.Item? {
        list.items.first { $0.ingredientID == id }
    }

    // MARK: Amounts

    @Test func packsRoundUpToWholePacks() throws {
        let planner = try planner()
        // 2 days x 125 g = 250 g: one 250 g can.
        let one = GroceryList(
            days: [
                [planned([("kidney-beans", 125)])],
                [planned([("kidney-beans", 125)])]
            ],
            planner: planner
        )
        #expect(item("kidney-beans", in: one)?.amount == "1 can")
        // 275 g needs two cans.
        let two = GroceryList(days: [[planned([("kidney-beans", 275)])]], planner: planner)
        #expect(item("kidney-beans", in: two)?.amount == "2 cans")
        // A pack wins over a unit, with the right plural.
        let bread = GroceryList(days: [[planned([("whole-wheat-bread", 700)])]], planner: planner)
        #expect(item("whole-wheat-bread", in: bread)?.amount == "2 loaves")
    }

    @Test func unitsRoundUpToWholeUnits() throws {
        let planner = try planner()
        let eggs = GroceryList(days: [[planned([("egg", 425)])]], planner: planner)
        #expect(item("egg", in: eggs)?.amount == "9 eggs")
        let avocado = GroceryList(
            days: [[planned([("avocado", 150)])], [planned([("avocado", 75)])]],
            planner: planner
        )
        #expect(item("avocado", in: avocado)?.amount == "2 avocados")
    }

    @Test func weightsRoundUpInMetricAndPounds() throws {
        let planner = try planner()
        let chicken = [planned([("chicken-breast", 430)])]
        let metric = GroceryList(days: [chicken], planner: planner, units: .metric)
        #expect(item("chicken-breast", in: metric)?.amount == "450 g")
        let imperial = GroceryList(days: [chicken], planner: planner, units: .imperial)
        #expect(item("chicken-breast", in: imperial)?.amount == "1 lb")

        let rice = GroceryList(days: [[planned([("white-rice", 1_230)])]], planner: planner)
        #expect(item("white-rice", in: rice)?.amount == "1.3 kg")

        // 980 g rounds up to 50 g as 1,000 g, which shows in kg.
        let nearly = GroceryList(days: [[planned([("white-rice", 980)])]], planner: planner)
        #expect(item("white-rice", in: nearly)?.amount == "1 kg")

        let oats = GroceryList(days: [[planned([("oats", 300)])]], planner: planner, units: .imperial)
        #expect(item("oats", in: oats)?.amount == "0.75 lb")
    }

    @Test func staplesHaveNoAmountAndComeLast() throws {
        let planner = try planner()
        let list = GroceryList(
            days: [[planned([
                ("olive-oil", 14),
                ("apple", 200),
                ("chicken-breast", 150),
                ("soy-sauce", 16)
            ])]],
            planner: planner
        )
        let oil = try #require(item("olive-oil", in: list))
        #expect(oil.amount == nil)
        #expect(item("soy-sauce", in: list)?.amount == nil)
        #expect(list.sections.map(\.aisle) == [.produce, .meatAndFish, nil])
        #expect(list.sections.last?.items.map(\.ingredientID) == ["olive-oil", "soy-sauce"])
    }

    @Test func sectionsFollowAisleOrderThenName() throws {
        let planner = try planner()
        let list = GroceryList(
            days: [[planned([
                ("oats", 100), ("banana", 126), ("egg", 50), ("chicken-breast", 150), ("apple", 200)
            ])]],
            planner: planner
        )
        #expect(list.sections.map(\.aisle) == [.produce, .meatAndFish, .dairyAndEggs, .grainsAndPasta])
        #expect(list.sections[0].items.map(\.name) == ["Apples", "Bananas"])
    }

    @Test func boughtItemsStayAndCount() throws {
        let planner = try planner()
        let days = [[planned([("egg", 100), ("apple", 200)])]]
        let list = GroceryList(days: days, planner: planner, bought: ["egg"])
        #expect(item("egg", in: list)?.isBought == true)
        #expect(item("apple", in: list)?.isBought == false)
        #expect(list.boughtCount == 1)
        #expect(list.totalCount == 2)
        #expect(!list.isComplete)
        #expect(GroceryList(days: days, planner: planner, bought: ["egg", "apple"]).isComplete)
        #expect(!GroceryList.empty.isComplete)
    }

    @Test func tickedItemsMoveToTheBottomOfTheirSection() throws {
        let planner = try planner()
        let days = [[planned([("apple", 200), ("banana", 126), ("egg", 50), ("olive-oil", 14), ("soy-sauce", 16)])]]
        let list = GroceryList(days: days, planner: planner, bought: ["apple", "olive-oil"])
        let produce = try #require(list.sections.first { $0.aisle == .produce })
        #expect(produce.items.map(\.name) == ["Bananas", "Apples"])
        #expect(produce.boughtCount == 1)
        #expect(produce.totalCount == 2)
        let staples = try #require(list.sections.last)
        #expect(staples.aisle == nil)
        #expect(staples.items.map(\.ingredientID) == ["soy-sauce", "olive-oil"])
        #expect(staples.boughtCount == 1)
        #expect(staples.totalCount == 2)

        // Ticking and unticking in place keeps the same order rules.
        let ticked = list.settingBought(true, for: "banana")
        let produceTicked = try #require(ticked.sections.first { $0.aisle == .produce })
        #expect(produceTicked.items.map(\.name) == ["Apples", "Bananas"])
        #expect(produceTicked.boughtCount == 2)
        let unticked = ticked.settingBought(false, for: "apple")
        let produceUnticked = try #require(unticked.sections.first { $0.aisle == .produce })
        #expect(produceUnticked.items.map(\.name) == ["Apples", "Bananas"])
        #expect(produceUnticked.boughtCount == 1)
    }
}
