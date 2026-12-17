// NuMacroKit/Sources/NuMacroKit/Nutrition/MealWeek.swift — a saved week of planned meals, and when it has to follow the plan.
import Foundation

/// Saved, so the grocery list doesn't move while shopping. Rules are in plan 2.10 "Storage" and "App layer".
public struct MealWeek: Codable, Sendable, Equatable {
    /// Smaller changes leave the week as it is.
    public static let calorieChange = 50
    public static let proteinChange = 10

    /// Seven days, from the first day of the calendar week.
    public private(set) var days: [[PlannedMeal]]
    // What the week was made for.
    public private(set) var calories: Int
    public private(set) var proteinGrams: Int
    public private(set) var dietTags: Set<DietTag>
    public private(set) var allergens: Set<Allergen>

    public init(index: Int, planner: MealPlanner, profile: UserProfile, targets: Targets) {
        days = planner.week(index, profile: profile, targets: targets)
        calories = targets.calories
        proteinGrams = targets.proteinGrams
        dietTags = profile.dietTags
        allergens = profile.allergens
    }

    /// Which week of recipes to use: whole weeks since Sunday 2026-01-04, never under 0.
    public static func rotationIndex(firstDay: Date, calendar: Calendar) -> Int {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        guard let origin = gregorian.date(from: DateComponents(year: 2026, month: 1, day: 4)) else { return 0 }
        let days = gregorian.dateComponents([.day], from: origin, to: gregorian.startOfDay(for: firstDay)).day ?? 0
        return max(0, days) / 7
    }

    /// Puts another meal in place of a planned one. False when it isn't planned that day.
    @discardableResult
    public mutating func swap(_ planned: PlannedMeal, with other: PlannedMeal, on dayIndex: Int) -> Bool {
        guard days.indices.contains(dayIndex), let index = days[dayIndex].firstIndex(of: planned) else { return false }
        days[dayIndex][index] = other
        return true
    }

    /// Follows new targets, diets and allergies from `firstDay` on. Earlier days and logged meals stay.
    /// `index` is the rotation index. True when something had to change.
    public mutating func follow(
        profile: UserProfile, targets: Targets, from firstDay: Int, index: Int, planner: MealPlanner,
        isLogged: (PlannedMeal, _ dayIndex: Int) -> Bool
    ) -> Bool {
        let limitsChanged = profile.dietTags != dietTags || profile.allergens != allergens
        let numbersMoved = abs(targets.calories - calories) >= Self.calorieChange
            || abs(targets.proteinGrams - proteinGrams) >= Self.proteinChange
        let open = days.indices.filter { $0 >= firstDay }
        // An app update can also remove a recipe or correct an ingredient.
        let hasBrokenMeal = open.contains { day in
            days[day].contains { !planner.isAllowed($0, for: profile) && !isLogged($0, day) }
        }
        guard limitsChanged || numbersMoved || hasBrokenMeal else { return false }

        // A meal nothing was allowed for may have recipes again.
        let isMissingMeals = open.contains { days[$0].count < Meal.allCases.count }
        let fresh = limitsChanged && isMissingMeals ? planner.week(index, profile: profile, targets: targets) : []
        for day in open {
            let kept = days[day].filter { isLogged($0, day) }
            var meals = days[day].filter { !isLogged($0, day) }
            if fresh.indices.contains(day) {
                let planned = Set(days[day].map(\.meal))
                meals += fresh[day].filter { !planned.contains($0.meal) }
            }
            days[day] = planner.updated(meals, keeping: kept, profile: profile, targets: targets)
        }
        calories = targets.calories
        proteinGrams = targets.proteinGrams
        dietTags = profile.dietTags
        allergens = profile.allergens
        return true
    }
}
