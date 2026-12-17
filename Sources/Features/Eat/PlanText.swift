// Sources/Features/Eat/PlanText.swift — user-facing text for the meal plan: amounts, notices, swap and log labels.
import Foundation
import NuMacroKit

enum PlanText {
    // MARK: Copy

    static let logged = String(localized: "Logged")
    static let swap = String(localized: "Swap")
    static let loading = String(localized: "Making your meal plan.")
    static let noMeal = String(localized: "No meal idea fits your diet and allergies yet.")
    static let noSwaps = String(localized: "No other meals fit here right now.")
    static let logFailure = String(localized: "We couldn't log that meal. Please try again.")
    static let swapFailure = String(localized: "We couldn't swap that meal. Please try again.")
    static let ingredientsTitle = String(localized: "Ingredients")
    static let stepsTitle = String(localized: "Steps")
    static let done = String(localized: "Done")
    static let cancel = String(localized: "Cancel")
    static let allergyLine = String(localized: "Check labels for your allergies.")
    static let halalMeatLine = String(localized: "Choose halal-certified meat.")
    static let kosherMeatLine = String(localized: "Choose kosher-certified meat.")

    // MARK: Amounts

    /// An ingredient's amount for this meal: "3 eggs", "0.5 avocado", "150 g" or "5.3 oz".
    /// The ingredient's unit wins when it has one, with halves allowed. Otherwise grams in metric
    /// and ounces with one decimal in lb units.
    static func amountText(grams: Double, ingredient: Ingredient?, units: UnitSystem) -> String {
        if let unit = ingredient?.unit, unit.grams > 0 {
            let halves = grams <= 0 ? 0 : max(0.5, (grams / unit.grams * 2).rounded() / 2)
            let quantity = halves.formatted(.number.precision(.fractionLength(0...1)))
            let label = halves > 1 ? plural(unit.label) : unit.label
            return "\(quantity) \(label)"
        }
        switch units {
        case .metric:
            return "\(FoodText.grams(grams)) g"
        case .imperial:
            let ounces = grams / 28.349523125
            let value = ounces.formatted(.number.precision(.fractionLength(1)))
            return "\(value) oz"
        }
    }

    private static func plural(_ label: String) -> String {
        label.hasSuffix("s") ? label : label + "s"
    }

    // MARK: Lines

    /// "620 kcal · 38 g protein · 25 min".
    static func detailText(planned: PlannedMeal, minutes: Int) -> String {
        String(
            localized: "\(FoodText.kcal(planned.nutrients.kcal)) kcal · \(FoodText.grams(planned.nutrients.protein)) g protein · \(minutes) min"
        )
    }

    /// "620 kcal · 38 g protein".
    static func swapDetailText(planned: PlannedMeal) -> String {
        String(localized: "\(FoodText.kcal(planned.nutrients.kcal)) kcal · \(FoodText.grams(planned.nutrients.protein)) g protein")
    }

    /// The first meal in meal order that has a plan and isn't logged yet.
    static func primaryMeal(planned: [PlannedMeal], logged: Set<Meal>) -> Meal? {
        let plannedMeals = Set(planned.map(\.meal))
        return Meal.allCases.first { plannedMeals.contains($0) && !logged.contains($0) }
    }

    static func logTitle(for meal: Meal) -> String {
        switch meal {
        case .breakfast: String(localized: "Log breakfast")
        case .lunch: String(localized: "Log lunch")
        case .dinner: String(localized: "Log dinner")
        case .snack: String(localized: "Log snack")
        }
    }

    static func swapTitle(for meal: Meal) -> String {
        switch meal {
        case .breakfast: String(localized: "Swap breakfast")
        case .lunch: String(localized: "Swap lunch")
        case .dinner: String(localized: "Swap dinner")
        case .snack: String(localized: "Swap snack")
        }
    }

    // MARK: Notices

    /// One line when the profile has allergens, so the cook checks labels.
    static func allergyNotice(allergens: Set<Allergen>) -> String? {
        allergens.isEmpty ? nil : allergyLine
    }

    /// One line for halal or kosher profiles when the recipe contains meat.
    static func meatNotice(dietTags: Set<DietTag>, ingredients: [Ingredient]) -> String? {
        let meat: Set<IngredientKind> = [.poultry, .redMeat, .pork]
        guard ingredients.contains(where: { meat.contains($0.kind) }) else { return nil }
        if dietTags.contains(.halal) { return halalMeatLine }
        if dietTags.contains(.kosher) { return kosherMeatLine }
        return nil
    }

    // MARK: Week

    /// The last day of the calendar week that contains `day`, at the start of that day.
    static func lastDayOfWeek(containing day: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: day)
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: start),
              let last = calendar.date(byAdding: .day, value: -1, to: interval.end) else { return start }
        let end = calendar.startOfDay(for: last)
        return end >= start ? end : start
    }
}
