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
    static let undoLogFailure = String(localized: "We couldn't undo that log. Please try again.")
    static let portionsTitle = String(localized: "Portions")
    static let fewerPortions = String(localized: "Fewer portions")
    static let morePortions = String(localized: "More portions")
    static let plannedPortionNote = String(localized: "Ingredients are shown for your planned portion.")
    static let allergyLine = String(localized: "Check labels for your allergies.")
    static let halalMeatLine = String(localized: "Choose halal-certified meat.")
    static let kosherMeatLine = String(localized: "Choose kosher-certified meat.")
    static let sodiumOverLimitLine = String(localized: "Higher in sodium than your limit.")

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

    /// "620 kcal · 38 g protein · 25 min", scaled for the recipe's portions (1 = the planned portion).
    static func detailText(planned: PlannedMeal, minutes: Int, portions: Double = 1) -> String {
        let nutrients = planned.nutrients.scaled(by: portions)
        return String(
            localized: "\(FoodText.kcal(nutrients.kcal)) kcal · \(FoodText.grams(nutrients.protein)) g protein · \(minutes) min"
        )
    }

    /// "620 kcal · 38 g protein".
    static func swapDetailText(planned: PlannedMeal) -> String {
        String(localized: "\(FoodText.kcal(planned.nutrients.kcal)) kcal · \(FoodText.grams(planned.nutrients.protein)) g protein")
    }

    /// How a swap differs from the planned meal, like "150 kcal more · 4 g protein more" or "Same calories".
    static func swapDifferenceText(choice: PlannedMeal, current: PlannedMeal) -> String {
        let kcal = Int((choice.nutrients.kcal - current.nutrients.kcal).rounded())
        let protein = Int((choice.nutrients.protein - current.nutrients.protein).rounded())
        let calories: String
        if abs(kcal) <= 25 {
            calories = String(localized: "Same calories")
        } else if kcal > 0 {
            calories = String(localized: "\(kcal.formatted()) kcal more")
        } else {
            calories = String(localized: "\((-kcal).formatted()) kcal fewer")
        }
        guard abs(protein) > 2 else { return calories }
        let proteinPart = protein > 0
            ? String(localized: "\(protein) g protein more")
            : String(localized: "\(-protein) g protein less")
        return String(localized: "\(calories) · \(proteinPart)")
    }

    // MARK: Recipe

    /// "Today · Lunch" or "Wed, Jan 14 · Dinner".
    static func recipeHeading(meal: Meal, day: Date, today: Date, calendar: Calendar) -> String {
        let dayLabel = FoodText.dayLabel(for: day, today: today, calendar: calendar)
        return String(localized: "\(dayLabel) · \(meal.title)")
    }

    static let minimumPortions = 0.5
    static let maximumPortions = 4.0

    /// Ingredient grams scaled from the planned portion.
    static func scaledGrams(_ grams: Double, portions: Double) -> Double {
        max(0, grams * portions)
    }

    /// "1 portion", "1.5 portions".
    static func portionCountText(_ portions: Double) -> String {
        let number = portions.formatted(.number.precision(.fractionLength(0...1)))
        let label = portions == 1 ? String(localized: "portion") : String(localized: "portions")
        return String(localized: "\(number) \(label)")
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

    static func loggedMealMessage(meal: Meal) -> String {
        switch meal {
        case .breakfast: String(localized: "Logged breakfast")
        case .lunch: String(localized: "Logged lunch")
        case .dinner: String(localized: "Logged dinner")
        case .snack: String(localized: "Logged snack")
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

    /// One line on the recipe sheet when the day's planned sodium is over the doctor's limit.
    static func sodiumOverLimitNotice(daySodiumMg: Double, limitMg: Int?) -> String? {
        guard let limitMg, limitMg > 0, daySodiumMg > Double(limitMg) else { return nil }
        return sodiumOverLimitLine
    }

    /// "Uses about 45% of your sodium limit" when a portion is over 40% of the limit.
    static func portionSodiumNotice(sodiumMg: Double?, limitMg: Int?) -> String? {
        guard let sodiumMg, sodiumMg > 0, let limitMg, limitMg > 0,
              sodiumMg > Double(limitMg) * 0.4 else { return nil }
        let percent = Int((sodiumMg / Double(limitMg) * 100).rounded())
        return String(localized: "Uses about \(percent)% of your sodium limit")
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

    // MARK: Grocery list and cook ahead

    static let groceryListTitle = String(localized: "Grocery list")
    static let cookAheadTitle = String(localized: "Cook ahead")
    static let checkYouHave = String(localized: "Check you have")
    static let groceryDone = String(localized: "Everything is ticked.")
    static let groceryEmpty = String(localized: "Nothing to buy for the rest of the week.")
    static let groceryFailure = String(localized: "We couldn't save that item. Please try again.")
    static let prepEmpty = String(localized: "Nothing to cook ahead this week.")
    static let shareList = String(localized: "Share list")

    static func aisleTitle(_ aisle: Aisle) -> String {
        switch aisle {
        case .produce: String(localized: "Produce")
        case .meatAndFish: String(localized: "Meat and fish")
        case .dairyAndEggs: String(localized: "Dairy and eggs")
        case .bakery: String(localized: "Bakery")
        case .grainsAndPasta: String(localized: "Grains and pasta")
        case .cans: String(localized: "Canned goods")
        case .frozen: String(localized: "Frozen")
        case .nutsAndSpreads: String(localized: "Nuts and spreads")
        case .saucesAndOils: String(localized: "Sauces and oils")
        case .supplements: String(localized: "Supplements")
        }
    }

    static func sectionTitle(_ section: GroceryList.Section) -> String {
        section.aisle.map(aisleTitle) ?? checkYouHave
    }

    /// "8 of 21".
    static func groceryProgress(bought: Int, total: Int) -> String {
        String(localized: "\(bought) of \(total)")
    }

    /// The list as plain text for sharing.
    static func groceryShareText(_ list: GroceryList) -> String {
        var lines = [groceryListTitle]
        for section in list.sections {
            lines.append("")
            lines.append(sectionTitle(section))
            for item in section.items {
                if let amount = item.amount {
                    lines.append("- \(item.name): \(amount)")
                } else {
                    lines.append("- \(item.name)")
                }
            }
        }
        return lines.joined(separator: "\n")
    }

    /// Today, or tomorrow when today is the last day of the week, so the list covers a whole week's shop.
    static func groceryStartDay(today: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: today)
        let last = lastDayOfWeek(containing: start, calendar: calendar)
        guard calendar.isDate(start, inSameDayAs: last),
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: start) else { return start }
        return calendar.startOfDay(for: tomorrow)
    }

    /// "About 25 min".
    static func prepTimeText(minutes: Int) -> String {
        String(localized: "About \(minutes) min")
    }

    /// "Cook today" or "Cook Mon, Jan 12".
    static func cookDayText(_ day: Date, today: Date, calendar: Calendar) -> String {
        if calendar.isDate(day, inSameDayAs: today) {
            return String(localized: "Cook today")
        }
        let label = day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        return String(localized: "Cook \(label)")
    }

    /// "Covers today and Wed", or "Covers Mon, Wed and Fri".
    static func coveredDaysText(_ days: [Date], today: Date, calendar: Calendar) -> String {
        let names = days.map { day -> String in
            if calendar.isDate(day, inSameDayAs: today) { return String(localized: "today") }
            return day.formatted(.dateTime.weekday(.abbreviated))
        }
        guard !names.isEmpty else { return "" }
        let joined: String
        if names.count == 1 {
            joined = names[0]
        } else if names.count == 2 {
            joined = String(localized: "\(names[0]) and \(names[1])")
        } else {
            let first = names.dropLast().joined(separator: ", ")
            joined = String(localized: "\(first) and \(names[names.count - 1])")
        }
        return String(localized: "Covers \(joined)")
    }
}
