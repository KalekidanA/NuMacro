// NuMacroKit/Tests/NuMacroKitTests/DescribedMealTests.swift — described items find the right food and a sensible amount.
import Foundation
import Testing
@testable import NuMacroKit

struct DescribedMealTests {
    private static let bundled = Result { FoodSearch(foods: try FoodCatalog.load()) }

    private func match(_ food: String, _ quantity: Double, _ unit: String? = nil) throws -> DescribedMatch {
        let items = [DescribedItem(food: food, quantity: quantity, unit: unit)]
        return try #require(DescribedMeal.match(items, in: try Self.bundled.get()).first)
    }

    private func food(_ id: String, _ name: String, _ portions: [FoodPortion], isLiquid: Bool = false) -> Food {
        Food(id: id, name: name, per100g: .zero, portions: portions, isLiquid: isLiquid)
    }

    @Test func twoEggsAndToast() throws {
        let items = [DescribedItem(food: "eggs", quantity: 2), DescribedItem(food: "toast", quantity: 1)]
        let matches = DescribedMeal.match(items, in: try Self.bundled.get())
        #expect(matches.count == 2)
        #expect(matches[0].food?.name == "Egg, boiled")
        #expect(matches[0].amount == FoodAmount(quantity: 2, portion: FoodPortion(label: "egg", grams: 50)))
        #expect(matches[1].food?.name.hasPrefix("Bread") == true)
        #expect(matches[1].amount?.quantity == 1)
        #expect(matches[1].amount?.portion.label.contains("slice") == true)
    }

    /// Food, quantity, unit, start of the name found, grams.
    @Test(arguments: [
        ("chicken breast", 200.0, "g", "Chicken breast", 200.0),
        ("white rice", 1, "cup", "Rice, white", 158),
        ("peanut butter", 2, "tbsp", "Peanut butter", 32),
        ("butter", 1, "tsp", "Butter", 14.0 / 3),
        ("whole milk", 250, "ml", "Milk, whole", 258),
        ("whole milk", 8, "fl oz", "Milk, whole", 244),
        ("pepperoni pizza", 2, "slice", "Pizza, pepperoni", 176),
        ("bacon", 3, "strip", "Bacon", 24),
        ("eggs", 2, "large", "Egg", 100),
        ("large apple", 1, nil, "Apple", 242),
        ("almonds", 1, "oz", "Almonds", 28.35),
        // Counted without a unit.
        ("strawberries", 5, nil, "Strawberries", 90),
        ("almonds", 10, nil, "Almonds", 12),
        ("chicken nuggets", 6, nil, "Chicken nuggets", 96),
        ("oatmeal cookie", 1, nil, "Oatmeal cookie", 30),
        ("avocado", 0.5, nil, "Avocado", 75),
        ("banana", 0.5, nil, "Banana", 63),
        // One of these means a usual serving.
        ("grapes", 1, nil, "Grapes", 75),
        ("white rice", 1, nil, "Rice, white", 118)
    ] as [(String, Double, String?, String, Double)])
    func amounts(name: String, quantity: Double, unit: String?, start: String, grams: Double) throws {
        let match = try match(name, quantity, unit)
        let food = try #require(match.food)
        let amount = try #require(match.amount)
        #expect(food.name.hasPrefix(start), "\(name) found \(food.name)")
        #expect(abs(amount.grams - grams) < 0.01, "\(name): \(amount.quantity) x \(amount.portion.label)")
        #expect(food.amountChoices.contains(amount.portion))
    }

    @Test func unknownItemsStayUnmatched() throws {
        let items = [
            DescribedItem(food: "zzzz", quantity: 1), DescribedItem(food: "", quantity: 1),
            DescribedItem(food: "banana", quantity: 1)
        ]
        let matches = DescribedMeal.match(items, in: try Self.bundled.get())
        #expect(matches.map(\.item) == items)
        #expect(matches[0].food == nil && matches[0].amount == nil)
        #expect(matches[1].food == nil)
        #expect(matches[2].food?.name == "Banana")
    }

    @Test func unknownUnitAndBadNumbersUseTheUsualServing() throws {
        let food = food("a", "Stew", [FoodPortion(label: "serving", grams: 200)])
        let usual = food.defaultAmount
        #expect(DescribedMeal.amount(for: DescribedItem(food: "stew", quantity: 2, unit: "bowl"), of: food).grams == 400)
        for quantity in [0, -1, .nan, .infinity, 9_000] {
            #expect(DescribedMeal.amount(for: DescribedItem(food: "stew", quantity: quantity), of: food) == usual)
        }
    }

    @Test func liquidsUseMl() {
        let drink = food("a", "Drink", [FoodPortion(label: "serving", grams: 330)], isLiquid: true)
        let amount = DescribedMeal.amount(for: DescribedItem(food: "drink", quantity: 0.5, unit: "l"), of: drink)
        #expect(amount == FoodAmount(quantity: 500, portion: FoodPortion(label: "ml", grams: 1)))
        let ounces = DescribedMeal.amount(for: DescribedItem(food: "drink", quantity: 2, unit: "oz"), of: drink)
        #expect(drink.amountChoices.contains(ounces.portion))
    }

    @Test func ownFoodsNeedTheirFullName() throws {
        let portions = [FoodPortion(label: "serving", grams: 100)]
        let own = FoodSearch(foods: [food("custom:1", "Egg zorbo", portions), food("custom:2", "Mom's lasagna", portions)])
        let items = ["eggs", "moms lasagna", "zorbo"].map { DescribedItem(food: $0, quantity: 1) }
        let found = DescribedMeal.match(items, in: try Self.bundled.get(), own: own).map { $0.food?.id }
        #expect(found[0]?.hasPrefix("usda:") == true)
        #expect(found[1] == "custom:2")
        #expect(found[2] == "custom:1")
    }

    @Test(arguments: [
        ("two", 2, nil), ("200 g", 200, "g"), ("150g", 150, "g"), ("300ml", 300, "ml"), ("8 fl oz", 8, "fl oz"),
        ("half a cup", 0.5, "cup"), ("1/2 cup", 0.5, "cup"), ("1 1/2", 1.5, nil), ("1½ cups", 1.5, "cup"),
        ("two and a half cups", 2.5, "cup"), ("1.5 cups", 1.5, "cup"), ("1,5 l", 1.5, "l"), ("1,000 g", 1_000, "g"),
        ("a dozen", 12, nil), ("half a dozen", 6, nil), ("a couple of slices", 2, "slice"), ("two hundred grams", 200, "g"),
        ("2 tablespoons", 2, "tbsp"), ("3 glasses", 3, "glass"), ("medium fries", 1, "medium"), ("5 strawberries", 5, nil),
        ("a Big Mac", 1, "large"), ("", 1, nil), ("0", 1, nil), ("1/0", 1, nil)
    ] as [(String, Double, String?)])
    func readsAmounts(text: String, quantity: Double, unit: String?) {
        let amount = DescribedAmount.read(text)
        #expect(abs(amount.quantity - quantity) < 0.0001, "\(text) gave \(amount.quantity)")
        #expect(amount.unit == unit)
    }

    @Test func unitInFrontOfTheFood() {
        #expect(
            DescribedItem(amountText: "two", food: "slices of whole wheat toast")
                == DescribedItem(food: "whole wheat toast", quantity: 2, unit: "slice")
        )
        #expect(DescribedItem(amountText: "", food: "cream of wheat") == DescribedItem(food: "cream of wheat", quantity: 1))
    }

    @Test func foodsTheUserNeverWroteAreDropped() {
        let items = ["salad", "Dressing", "chicken salad", ""].map { DescribedItem(food: $0, quantity: 1) }
        #expect(DescribedMeal.written(items, in: "A salad") == [items[0]])
        #expect(DescribedMeal.written([DescribedItem(food: "egg", quantity: 2)], in: "Two EGGS").count == 1)
    }

    @Test func unitsTheUserNeverWroteAreDropped() {
        let text = "half an avocado, 150g rice, 8 fl oz milk and two slices of toast"
        let items = [
            DescribedItem(food: "avocado", quantity: 0.5, unit: "cup"), DescribedItem(food: "rice", quantity: 150, unit: "g"),
            DescribedItem(food: "milk", quantity: 8, unit: "fl oz"), DescribedItem(food: "toast", quantity: 2, unit: "slice")
        ]
        #expect(DescribedMeal.written(items, in: text).map(\.unit) == [nil, "g", "fl oz", "slice"])
    }
}
