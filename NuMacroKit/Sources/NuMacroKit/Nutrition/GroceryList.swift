// NuMacroKit/Sources/NuMacroKit/Nutrition/GroceryList.swift — what to buy for the planned days, grouped by aisle, with buyable amounts.
import Foundation

/// Rules are in plan 2.10 "Grocery list".
public struct GroceryList: Sendable, Equatable {
    public struct Item: Sendable, Equatable, Identifiable {
        public var ingredientID: String
        public var name: String
        /// Total grams over the days, before rounding.
        public var grams: Double
        /// What to buy, like "2 cans", "9 eggs", "1.3 kg" or "1 lb". Nil for staples.
        public var amount: String?
        public var isBought: Bool
        public var id: String { ingredientID }

        public init(ingredientID: String, name: String, grams: Double, amount: String?, isBought: Bool) {
            self.ingredientID = ingredientID
            self.name = name
            self.grams = grams
            self.amount = amount
            self.isBought = isBought
        }
    }

    public struct Section: Sendable, Equatable, Identifiable {
        /// Nil for the last group, "Check you have".
        public var aisle: Aisle?
        public var items: [Item]
        public var id: String { aisle?.rawValue ?? "checkYouHave" }
        public var boughtCount: Int { items.filter(\.isBought).count }
        public var totalCount: Int { items.count }

        public init(aisle: Aisle?, items: [Item]) {
            self.aisle = aisle
            self.items = items
        }
    }

    public var sections: [Section]

    public var items: [Item] { sections.flatMap(\.items) }
    public var boughtCount: Int { items.filter(\.isBought).count }
    public var totalCount: Int { items.count }
    public var isComplete: Bool { !items.isEmpty && boughtCount == totalCount }

    /// Adds up every planned meal over `days`, leaving out nothing here: callers pass only meals not yet logged.
    /// Grouped by `Aisle` in its order, then by name; staples go in one last section with no amount.
    public init(days: [[PlannedMeal]], planner: MealPlanner, units: UnitSystem = .metric, bought: Set<String> = []) {
        var totals: [String: Double] = [:]
        for meal in days.joined() {
            for item in meal.items {
                totals[item.ingredient, default: 0] += item.grams
            }
        }
        var staples: [Item] = []
        var byAisle: [Aisle: [Item]] = [:]
        for (id, grams) in totals {
            guard grams > 0, let ingredient = planner.ingredient(id) else { continue }
            let item = Item(
                ingredientID: id,
                name: ingredient.name,
                grams: grams,
                amount: Self.amountText(grams: grams, ingredient: ingredient, units: units),
                isBought: bought.contains(id)
            )
            if ingredient.isStaple {
                staples.append(item)
            } else {
                byAisle[ingredient.aisle, default: []].append(item)
            }
        }
        var grouped: [Section] = Aisle.allCases.compactMap { aisle in
            guard let items = byAisle[aisle], !items.isEmpty else { return nil }
            return Section(aisle: aisle, items: items.sorted(by: Self.itemOrder))
        }
        if !staples.isEmpty {
            grouped.append(Section(aisle: nil, items: staples.sorted(by: Self.itemOrder)))
        }
        sections = grouped
    }

    public init(sections: [Section]) {
        self.sections = sections
    }

    public static let empty = GroceryList(sections: [])

    /// Updates one tick and keeps ticked items at the bottom of their section.
    public func settingBought(_ bought: Bool, for ingredientID: String) -> GroceryList {
        var updated = self
        for section in updated.sections.indices {
            for index in updated.sections[section].items.indices
            where updated.sections[section].items[index].ingredientID == ingredientID {
                updated.sections[section].items[index].isBought = bought
            }
            updated.sections[section].items.sort(by: Self.itemOrder)
        }
        return updated
    }

    // MARK: Amounts

    /// Nil for staples. Otherwise the pack, then the unit, else weight: grams in metric and pounds in imperial.
    public static func amountText(grams: Double, ingredient: Ingredient, units: UnitSystem) -> String? {
        if ingredient.isStaple { return nil }
        if let pack = ingredient.pack, pack.grams > 0 {
            let count = roundedCount(grams, size: pack.grams)
            return "\(count) \(plural(pack.label, count: count))"
        }
        if let unit = ingredient.unit, unit.grams > 0 {
            let count = roundedCount(grams, size: unit.grams)
            return "\(count) \(plural(unit.label, count: count))"
        }
        switch units {
        case .metric:
            let by50 = roundedUp(grams, step: 50)
            if by50 >= 1_000 {
                return "\(kilogramsText(roundedUp(grams, step: 100))) kg"
            }
            return "\(Int(by50)) g"
        case .imperial:
            // A quarter pound at a time.
            let count = roundedCount(grams, size: 113.4)
            return "\(poundsText(quarters: count)) lb"
        }
    }

    /// Whole packs or units, rounded up. A tiny floating point overshoot at an exact multiple still counts as that multiple.
    private static func roundedCount(_ grams: Double, size: Double) -> Int {
        max(1, Int((grams / size - 1e-9).rounded(.up)))
    }

    /// Grams rounded up to `step`, ignoring tiny floating point overshoots.
    private static func roundedUp(_ grams: Double, step: Double) -> Double {
        max(1, (grams / step - 1e-9).rounded(.up)) * step
    }

    /// 1,230 g becomes "1.3"; whole kilos drop the decimal.
    private static func kilogramsText(_ grams: Double) -> String {
        let tenths = Int((grams / 100).rounded())
        let whole = tenths / 10
        let fraction = tenths % 10
        return fraction == 0 ? "\(whole)" : "\(whole).\(fraction)"
    }

    /// Whole pounds and quarter pounds: "1", "1.25", "1.5", "1.75".
    private static func poundsText(quarters: Int) -> String {
        let whole = quarters / 4
        switch quarters % 4 {
        case 1: return "\(whole).25"
        case 2: return "\(whole).5"
        case 3: return "\(whole).75"
        default: return "\(whole)"
        }
    }

    private static func plural(_ label: String, count: Int) -> String {
        guard count != 1 else { return label }
        if label == "loaf" { return "loaves" }
        let last = label.last.map(String.init) ?? ""
        if label.hasSuffix("ch") || label.hasSuffix("sh") || "sxz".contains(last) {
            return label + "es"
        }
        return label + "s"
    }

    /// Unticked items first, then by name.
    private static func itemOrder(_ left: Item, _ right: Item) -> Bool {
        if left.isBought != right.isBought { return !left.isBought }
        return byName(left, right)
    }

    private static func byName(_ left: Item, _ right: Item) -> Bool {
        let a = left.name.lowercased()
        let b = right.name.lowercased()
        if a != b { return a < b }
        return left.ingredientID < right.ingredientID
    }
}
