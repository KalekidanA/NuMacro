// NuMacroKit/Sources/NuMacroKit/Nutrition/FoodCatalog.swift — loads the bundled foods and checks them against the catalog rules.
import Foundation

public enum FoodCatalog {
    public enum LoadError: Error, Equatable {
        case missingFile
    }

    /// Every bundled food, sorted by id. Takes a moment, so call it off the main thread.
    public static func load() throws -> [Food] {
        guard let url = Bundle.module.url(forResource: "foods", withExtension: "json") else {
            throw LoadError.missingFile
        }
        return try JSONDecoder()
            .decode([Food].self, from: Data(contentsOf: url))
            .sorted { $0.id < $1.id }
    }

    /// One line per broken rule. Empty means the foods are valid.
    public static func problems(in foods: [Food]) -> [String] {
        var lines: [String] = []
        var seen: Set<String> = []
        for food in foods {
            if !seen.insert(food.id).inserted {
                lines.append("\(food.id): id is used more than once")
            }
            lines += entryProblems(food).map { "\(food.id): \($0)" }
        }
        return lines
    }

    private static func entryProblems(_ food: Food) -> [String] {
        var lines: [String] = []
        func check(_ isValid: Bool, _ problem: String) {
            if !isValid { lines.append(problem) }
        }
        let main = [food.per100g.protein, food.per100g.carbs, food.per100g.fat]
        check(!food.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "name is empty")
        check(!food.name.contains("\u{2014}"), "name has an em-dash")
        check((0...902).contains(food.per100g.kcal), "calories are not from 0 to 902")
        check(main.allSatisfy { (0...100).contains($0) }, "protein, carbs or fat is not from 0 to 100")
        check(main.reduce(0, +) <= 105, "protein, carbs and fat add up to more than 105")
        check(!food.portions.isEmpty, "portions are empty")
        check(food.portions.allSatisfy { $0.grams > 0 }, "a portion is not over 0 g")
        return lines
    }
}
