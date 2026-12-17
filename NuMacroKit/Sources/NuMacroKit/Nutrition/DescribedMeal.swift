// NuMacroKit/Sources/NuMacroKit/Nutrition/DescribedMeal.swift — finds the foods and amounts for a meal described in words.
import Foundation

/// One food as the user described it, like "2", "egg" without a unit. Never holds calories.
public struct DescribedItem: Sendable, Equatable {
    public var food: String
    public var quantity: Double
    public var unit: String?

    public init(food: String, quantity: Double, unit: String? = nil) {
        self.food = food
        self.quantity = quantity
        self.unit = unit
    }
}

/// A described item with the food found for it. `food` and `amount` are nil when nothing fits.
public struct DescribedMatch: Sendable, Equatable {
    public var item: DescribedItem
    public var food: Food?
    public var amount: FoodAmount?

    public init(item: DescribedItem, food: Food? = nil, amount: FoodAmount? = nil) {
        self.item = item
        self.food = food
        self.amount = amount
    }
}

/// Rules are in plan 2.9 "Describe a meal".
public enum DescribedMeal {
    /// More than this is a misread number, not a meal.
    public static let maxGrams = 5_000.0

    /// Drops items and units the user never wrote. With little to go on, the model makes up its own.
    public static func written(_ items: [DescribedItem], in text: String) -> [DescribedItem] {
        let words = Set(FoodSearch.words(in: text).map(\.stem))
        let units = Set(DescribedAmount.tokens(in: text).compactMap(DescribedAmount.unit))
        return items.compactMap { item in
            let name = FoodSearch.words(in: item.food)
            guard !name.isEmpty, name.allSatisfy({ words.contains($0.stem) }) else { return nil }
            var item = item
            if let unit = item.unit, !units.contains(unit == "fl oz" ? "oz" : unit) { item.unit = nil }
            return item
        }
    }

    /// One match per item, in the same order. An item without a food stays in the list.
    /// `own` holds the user's foods, used when the words name one fully or nothing else fits.
    public static func match(
        _ items: [DescribedItem], in search: FoodSearch, own: FoodSearch = FoodSearch(foods: [])
    ) -> [DescribedMatch] {
        items.map { item in
            if let food = find(item.food, in: search, own: own) {
                return DescribedMatch(item: item, food: food, amount: amount(for: item, of: food))
            }
            // "large eggs": the size belongs to the amount, not the name.
            let words = item.food.split(separator: " ").map(String.init)
            let sizes = words.filter { sizeWords.contains($0.lowercased()) }
            let name = words.filter { !sizeWords.contains($0.lowercased()) }.joined(separator: " ")
            guard let size = sizes.first, let food = find(name, in: search, own: own) else { return DescribedMatch(item: item) }
            let sized = DescribedItem(food: name, quantity: item.quantity, unit: item.unit ?? size.lowercased())
            return DescribedMatch(item: item, food: food, amount: amount(for: sized, of: food))
        }
    }

    /// The amount of a food that fits the described quantity and unit. Always uses one of its `amountChoices`.
    public static func amount(for item: DescribedItem, of food: Food) -> FoodAmount {
        let quantity = item.quantity.isFinite && item.quantity > 0 ? item.quantity : 1
        let unit = (item.unit ?? "").lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let amount = unit.isEmpty
            ? counted(quantity, of: food, named: item.food)
            : weighed(quantity, unit, of: food)
                ?? portioned(quantity, unit, of: food)
                // "2 large eggs", for a food without sizes.
                ?? (sizeWords.contains(unit) ? counted(quantity, of: food, named: item.food) : nil)
                ?? FoodAmount(quantity: quantity, portion: food.defaultAmount.portion)
        return amount.grams <= maxGrams ? amount : food.defaultAmount
    }

    // MARK: Food

    private static let sizeWords: Set<String> = ["small", "medium", "large", "big"]

    private static func find(_ name: String, in search: FoodSearch, own: FoodSearch) -> Food? {
        let asked = Set(FoodSearch.words(in: name).map(\.stem))
        let ownFoods = own.results(for: name)
        // "eggs" must not become the user's "Egg noodles", so every word of their food has to be there.
        let named = ownFoods.first { food in
            FoodSearch.words(in: food.name).allSatisfy { asked.contains($0.stem) }
        }
        // "eggs" are "Egg, boiled" before "Egg Benedict": the part before the comma has no other words.
        let found = search.results(for: name)
        let plain = found.first { food in
            food.isCommon && FoodSearch.words(in: String(food.name.prefix { $0 != "," }))
                .allSatisfy { asked.contains($0.stem) }
        }
        return named ?? plain ?? found.first ?? ownFoods.first
    }

    // MARK: Amount

    private static let gramsPerOunce = 28.35
    private static let mlPerFluidOunce = 29.57

    /// Plain weight and volume units. Nil for any other unit.
    private static func weighed(_ quantity: Double, _ unit: String, of food: Food) -> FoodAmount? {
        switch unit {
        case "g": return plain(quantity, of: food)
        case "kg": return plain(quantity * 1_000, of: food)
        case "lb": return plain((quantity * 16 * gramsPerOunce).rounded(), of: food)
        case "oz":
            guard let ounce = food.amountChoices.first(where: { $0.label == "oz" }) else {
                return plain(quantity * gramsPerOunce, of: food)
            }
            return FoodAmount(quantity: quantity, portion: ounce)
        case "ml": return plain((quantity * gramsPerMl(food)).rounded(), of: food)
        case "l": return plain((quantity * 1_000 * gramsPerMl(food)).rounded(), of: food)
        case "fl oz":
            guard let ounce = fluidOunce(food) else { return plain(quantity * mlPerFluidOunce, of: food) }
            return FoodAmount(quantity: quantity, portion: ounce)
        default: return nil
        }
    }

    private static func plain(_ grams: Double, of food: Food) -> FoodAmount {
        FoodAmount(quantity: grams, portion: FoodPortion(label: food.isLiquid ? "ml" : "g", grams: 1))
    }

    private static func fluidOunce(_ food: Food) -> FoodPortion? {
        food.amountChoices.first { $0.label == "fl oz" } ?? food.amountChoices.first { $0.label.hasPrefix("fl oz") }
    }

    /// From the food's own fluid ounce when it has one, else like water.
    private static func gramsPerMl(_ food: Food) -> Double {
        guard !food.isLiquid, let ounce = fluidOunce(food) else { return 1 }
        return ounce.grams / mlPerFluidOunce
    }

    /// Other names for a unit on portion labels.
    private static let sameUnit: [String: [String]] = [
        "tbsp": ["tablespoon"], "tsp": ["teaspoon"], "big": ["large"],
        "slice": ["slice", "piece"], "strip": ["slice"], "piece": ["piece", "slice"]
    ]
    /// Spoons and cups in teaspoons, to get from one to another.
    private static let teaspoons = ["teaspoon": 1.0, "tablespoon": 3.0, "cup": 48.0]

    /// A portion whose label has the unit, like "slice" or "cup".
    private static func portioned(_ quantity: Double, _ unit: String, of food: Food) -> FoodAmount? {
        guard let word = FoodSearch.words(in: unit).last?.stem else { return nil }
        let names = sameUnit[word] ?? [word]
        for name in names {
            if let portion = portion(of: food, labeled: name) { return FoodAmount(quantity: quantity, portion: portion) }
        }
        guard let size = names.first.flatMap({ teaspoons[$0] }) else { return nil }
        for other in ["tablespoon", "teaspoon", "cup"] {
            guard let otherSize = teaspoons[other], let portion = portion(of: food, labeled: other) else { continue }
            return FoodAmount(quantity: quantity * size / otherSize, portion: portion)
        }
        return nil
    }

    /// Portions that hold an amount of food instead of one whole item.
    private static let bulkWords: Set<String> = ["serving", "cup", "tablespoon", "teaspoon", "oz", "g", "ml"]
    /// Labels for one whole item, best first.
    private static let itemWords = ["fruit", "whole", "medium", "nut", "berry", "piece", "slice"]

    /// Without a unit, "5 strawberries" are 5 fruits, not 5 servings.
    private static func counted(_ quantity: Double, of food: Food, named name: String) -> FoodAmount {
        let usual = food.defaultAmount.portion
        let usualAmount = FoodAmount(quantity: quantity, portion: usual)
        guard labelWords(usual).contains(where: { bulkWords.contains($0) }) else { return usualAmount }
        let lastWord = FoodSearch.words(in: name).last?.stem
        let item = lastWord.flatMap { portion(of: food, labeled: $0) } 
            ?? itemWords.lazy.compactMap { portion(of: food, labeled: $0) }.first
        // "grapes" comes as quantity 1, and nobody means one grape. One cookie is fine.
        guard let item, quantity > 1 || item.grams * 4 >= usual.grams else { return usualAmount }
        return FoodAmount(quantity: quantity, portion: item)
    }

    /// The usual serving if it fits, then a medium one, then the first.
    private static func portion(of food: Food, labeled word: String) -> FoodPortion? {
        let fitting = food.portions.filter { portion in labelWords(portion).contains(word) }
        if let usual = food.portions.first, fitting.first == usual { return usual }
        return fitting.first { labelWords($0).contains("medium") } ?? fitting.first
    }

    /// Words outside brackets, so "can (12 fl oz)" is a can.
    private static func labelWords(_ portion: FoodPortion) -> [String] {
        let label = portion.label.prefix { $0 != "(" }
        return FoodSearch.words(in: String(label)).map(\.stem)
    }
}
