// NuMacroKit/Sources/NuMacroKit/Nutrition/PrepPlan.swift — batches to cook ahead for a range of planned days.
import Foundation

/// Rules are in plan 2.10 "Prep plan".
public struct PrepPlan: Sendable, Equatable {
    /// One day of planned meals, already without late changes.
    public struct DayPlan: Sendable, Equatable {
        public var day: Date
        public var meals: [PlannedMeal]

        public init(day: Date, meals: [PlannedMeal]) {
            self.day = day
            self.meals = meals
        }
    }

    public struct Batch: Sendable, Equatable, Identifiable {
        public var recipeID: String
        public var name: String
        /// The first day the batch is eaten.
        public var cookDay: Date
        /// Every day the batch covers, in order. The first is `cookDay`.
        public var days: [Date]
        /// Total grams of each ingredient over the whole batch, in recipe order.
        public var items: [PlannedItem]
        /// The recipe's steps, in cooking order.
        public var steps: [String]
        /// Total time to cook the batch, in minutes.
        public var minutes: Int

        public var id: String { "\(recipeID)-\(Int(cookDay.timeIntervalSince1970))" }

        public init(
            recipeID: String, name: String, cookDay: Date, days: [Date], items: [PlannedItem],
            steps: [String] = [], minutes: Int = 0
        ) {
            self.recipeID = recipeID
            self.name = name
            self.cookDay = cookDay
            self.days = days
            self.items = items
            self.steps = steps
            self.minutes = minutes
        }
    }

    public var batches: [Batch]

    public init(batches: [Batch]) {
        self.batches = batches
    }

    public static let empty = PrepPlan(batches: [])

    /// A recipe with `keepsDays` 1 or more that comes back within those days after its first day is one batch.
    /// A day past `keepsDays` starts a new batch, and batches with a single serving are left out.
    public init(days: [DayPlan], planner: MealPlanner, calendar: Calendar = .current) {
        var order: [String] = []
        var occurrences: [String: [(day: Date, meal: PlannedMeal)]] = [:]
        for entry in days.sorted(by: { $0.day < $1.day }) {
            let day = calendar.startOfDay(for: entry.day)
            for meal in entry.meals {
                if occurrences[meal.recipeID] == nil { order.append(meal.recipeID) }
                occurrences[meal.recipeID, default: []].append((day, meal))
            }
        }

        var found: [Batch] = []
        for recipeID in order {
            guard let recipe = planner.recipe(recipeID), recipe.keepsDays >= 1,
                  let all = occurrences[recipeID], !all.isEmpty else { continue }
            var groups: [[(day: Date, meal: PlannedMeal)]] = []
            var current: [(day: Date, meal: PlannedMeal)] = []
            var startDay: Date?
            for occurrence in all {
                if let startDay {
                    let gap = calendar.dateComponents([.day], from: startDay, to: occurrence.day).day ?? 0
                    if gap <= recipe.keepsDays {
                        current.append(occurrence)
                        continue
                    }
                    groups.append(current)
                }
                current = [occurrence]
                startDay = occurrence.day
            }
            if !current.isEmpty { groups.append(current) }
            for group in groups where group.count >= 2 {
                found.append(Self.batch(recipe: recipe, occurrences: group, planner: planner))
            }
        }
        batches = found.sorted { left, right in
            if left.cookDay != right.cookDay { return left.cookDay < right.cookDay }
            let a = left.name.lowercased()
            let b = right.name.lowercased()
            if a != b { return a < b }
            return left.recipeID < right.recipeID
        }
    }

    private static func batch(
        recipe: Recipe, occurrences: [(day: Date, meal: PlannedMeal)], planner: MealPlanner
    ) -> Batch {
        var days: [Date] = []
        for occurrence in occurrences where !days.contains(occurrence.day) {
            days.append(occurrence.day)
        }
        var totals: [String: Double] = [:]
        for occurrence in occurrences {
            for item in occurrence.meal.items {
                totals[item.ingredient, default: 0] += item.grams
            }
        }
        let recipeOrder = recipe.items.map(\.ingredient)
        let known = Set(recipeOrder)
        let rest = totals.keys.filter { !known.contains($0) }.sorted()
        let items = (recipeOrder + rest).compactMap { id in
            totals[id].map { PlannedItem(ingredient: id, grams: $0) }
        }
        return Batch(
            recipeID: recipe.id, name: recipe.name,
            cookDay: days.first ?? occurrences[0].day, days: days, items: items,
            steps: recipe.steps, minutes: recipe.minutes
        )
    }
}
