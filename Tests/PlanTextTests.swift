// Tests/PlanTextTests.swift — meal plan copy: ingredient amounts, the primary meal, notices and dashes.
import Foundation
import NuMacroKit
import Testing
@testable import NuMacro

struct PlanTextTests {
    private func ingredient(
        id: String = "test", name: String = "Test", kind: IngredientKind = .plant, unit: FoodPortion? = nil
    ) -> Ingredient {
        Ingredient(
            id: id, name: name, foodID: "usda:test", aisle: .produce, kind: kind, stepGrams: 50, unit: unit
        )
    }

    private func planned(_ meal: Meal, kcal: Double = 620, protein: Double = 38) -> PlannedMeal {
        let nutrients = Nutrients(kcal: kcal, protein: protein, carbs: 62, fat: 18)
        return PlannedMeal(meal: meal, recipeID: "recipe-\(meal.rawValue)", items: [], nutrients: nutrients, target: nutrients)
    }

    // MARK: Amounts

    @Test func amountsUseUnitsWithHalves() {
        let egg = ingredient(id: "egg", name: "Eggs", kind: .egg, unit: FoodPortion(label: "egg", grams: 50))
        let avocado = ingredient(id: "avocado", name: "Avocado", unit: FoodPortion(label: "avocado", grams: 150))
        let oil = ingredient(id: "olive-oil", name: "Olive oil", unit: FoodPortion(label: "tablespoon", grams: 14))

        #expect(PlanText.amountText(grams: 150, ingredient: egg, units: .metric) == "3 eggs")
        #expect(PlanText.amountText(grams: 75, ingredient: avocado, units: .metric) == "0.5 avocado")
        #expect(PlanText.amountText(grams: 150, ingredient: avocado, units: .metric) == "1 avocado")
        #expect(PlanText.amountText(grams: 225, ingredient: avocado, units: .metric) == "1.5 avocados")
        #expect(PlanText.amountText(grams: 28, ingredient: oil, units: .metric) == "2 tablespoons")
        // Units win over oz in lb units too.
        #expect(PlanText.amountText(grams: 150, ingredient: egg, units: .imperial) == "3 eggs")
    }

    @Test func amountsFallBackToGramsOrOunces() {
        let rice = ingredient(id: "rice", name: "Rice")
        #expect(PlanText.amountText(grams: 150, ingredient: rice, units: .metric) == "150 g")
        #expect(PlanText.amountText(grams: 150, ingredient: rice, units: .imperial) == "5.3 oz")
        #expect(PlanText.amountText(grams: 100, ingredient: rice, units: .imperial) == "3.5 oz")
        #expect(PlanText.amountText(grams: 150, ingredient: nil, units: .metric) == "150 g")
        #expect(PlanText.amountText(grams: 150, ingredient: nil, units: .imperial) == "5.3 oz")
    }

    // MARK: Primary meal

    @Test func primaryMealIsTheNextOneTodayNotLogged() {
        let all = Meal.allCases.map { planned($0) }
        #expect(PlanText.primaryMeal(planned: all, logged: []) == .breakfast)
        #expect(PlanText.primaryMeal(planned: all.reversed(), logged: [.breakfast]) == .lunch)
        #expect(PlanText.primaryMeal(planned: all, logged: [.breakfast, .lunch]) == .dinner)
        #expect(PlanText.primaryMeal(planned: all, logged: [.breakfast, .lunch, .dinner]) == .snack)
        #expect(PlanText.primaryMeal(planned: all, logged: Set(Meal.allCases)) == nil)
        // A meal with no plan is skipped.
        #expect(PlanText.primaryMeal(planned: [planned(.lunch), planned(.dinner)], logged: []) == .lunch)
        #expect(PlanText.primaryMeal(planned: [planned(.dinner)], logged: [.dinner]) == nil)
        #expect(PlanText.primaryMeal(planned: [], logged: []) == nil)
    }

    // MARK: Lines and titles

    @Test func detailLinesAndTitles() {
        let lunch = planned(.lunch, kcal: 620, protein: 38)
        #expect(PlanText.detailText(planned: lunch, minutes: 25) == "620 kcal · 38 g protein · 25 min")
        #expect(PlanText.detailText(planned: lunch, minutes: 25, portions: 2) == "1,240 kcal · 76 g protein · 25 min")
        #expect(PlanText.swapDetailText(planned: lunch) == "620 kcal · 38 g protein")
        #expect(PlanText.logTitle(for: .breakfast) == "Log breakfast")
        #expect(PlanText.logTitle(for: .snack) == "Log snack")
        #expect(PlanText.swapTitle(for: .dinner) == "Swap dinner")
        #expect(PlanText.loggedMealMessage(meal: .lunch) == "Logged lunch")
        #expect(PlanText.loggedMealMessage(meal: .snack) == "Logged snack")
    }

    // MARK: Swap differences

    @Test func swapDifferenceShowsCaloriesAndProtein() {
        let current = planned(.dinner, kcal: 620, protein: 38)
        let richer = planned(.dinner, kcal: 770, protein: 42)
        let lighter = planned(.dinner, kcal: 500, protein: 30)
        let same = planned(.dinner, kcal: 640, protein: 38)
        let proteinOnly = planned(.dinner, kcal: 630, protein: 48)
        #expect(PlanText.swapDifferenceText(choice: richer, current: current) == "150 kcal more · 4 g protein more")
        #expect(PlanText.swapDifferenceText(choice: lighter, current: current) == "120 kcal fewer · 8 g protein less")
        #expect(PlanText.swapDifferenceText(choice: same, current: current) == "Same calories")
        #expect(PlanText.swapDifferenceText(choice: proteinOnly, current: current) == "Same calories · 10 g protein more")
        #expect(PlanText.swapDifferenceText(choice: current, current: current) == "Same calories")
    }

    // MARK: Recipe day and portions

    @Test func recipeHeadingNamesTheDayAndMeal() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let wednesday = calendar.date(from: DateComponents(year: 2026, month: 1, day: 14, hour: 12)) ?? .now
        let thursday = calendar.date(from: DateComponents(year: 2026, month: 1, day: 15, hour: 12)) ?? .now
        #expect(PlanText.recipeHeading(meal: .lunch, day: wednesday, today: wednesday, calendar: calendar) == "Today · Lunch")
        let other = PlanText.recipeHeading(meal: .dinner, day: thursday, today: wednesday, calendar: calendar)
        #expect(other.contains("Thu"))
        #expect(other.hasSuffix("Dinner"))
    }

    @Test func portionsScaleIngredients() {
        #expect(PlanText.scaledGrams(150, portions: 1) == 150)
        #expect(PlanText.scaledGrams(150, portions: 2) == 300)
        #expect(PlanText.scaledGrams(150, portions: 0.5) == 75)
        #expect(PlanText.scaledGrams(150, portions: 0) == 0)
        #expect(PlanText.portionCountText(1) == "1 portion")
        #expect(PlanText.portionCountText(0.5) == "0.5 portions")
        #expect(PlanText.portionCountText(1.5) == "1.5 portions")
        #expect(PlanText.portionCountText(2) == "2 portions")
        #expect(PlanText.minimumPortions == 0.5)
        #expect(PlanText.maximumPortions == 4)
    }

    @Test func prepTimeText() {
        #expect(PlanText.prepTimeText(minutes: 25) == "About 25 min")
    }

    // MARK: Notices

    @Test func allergyAndMeatNotices() {
        #expect(PlanText.allergyNotice(allergens: []) == nil)
        #expect(PlanText.allergyNotice(allergens: [.peanut]) == "Check labels for your allergies.")

        let chicken = ingredient(id: "chicken-breast", name: "Chicken breast", kind: .poultry)
        let beans = ingredient(id: "beans", name: "Beans", kind: .plant)

        #expect(PlanText.meatNotice(dietTags: [.halal], ingredients: [chicken]) == "Choose halal-certified meat.")
        #expect(PlanText.meatNotice(dietTags: [.kosher], ingredients: [chicken]) == "Choose kosher-certified meat.")
        #expect(PlanText.meatNotice(dietTags: [.halal], ingredients: [beans]) == nil)
        #expect(PlanText.meatNotice(dietTags: [.vegetarian], ingredients: [chicken]) == nil)
        #expect(PlanText.meatNotice(dietTags: [], ingredients: [chicken]) == nil)
        // Halal and kosher together still show one line.
        #expect(PlanText.meatNotice(dietTags: [.halal, .kosher], ingredients: [chicken]) == "Choose halal-certified meat.")
    }

    // MARK: Week range

    @Test func lastDayOfWeekFollowsTheCalendar() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        calendar.firstWeekday = 1
        let wednesday = calendar.date(from: DateComponents(year: 2026, month: 1, day: 14, hour: 12)) ?? .now
        let last = PlanText.lastDayOfWeek(containing: wednesday, calendar: calendar)
        #expect(calendar.component(.year, from: last) == 2026)
        #expect(calendar.component(.month, from: last) == 1)
        #expect(calendar.component(.day, from: last) == 17)
        #expect(calendar.component(.hour, from: last) == 0)
    }

    // MARK: Voice

    @Test func copyHasNoEmDash() {
        let lunch = planned(.lunch)
        var texts = [
            PlanText.logged, PlanText.swap, PlanText.loading, PlanText.noMeal, PlanText.noSwaps,
            PlanText.logFailure, PlanText.swapFailure, PlanText.ingredientsTitle, PlanText.stepsTitle,
            PlanText.done, PlanText.cancel, PlanText.allergyLine, PlanText.halalMeatLine, PlanText.kosherMeatLine,
            PlanText.detailText(planned: lunch, minutes: 25), PlanText.swapDetailText(planned: lunch),
            PlanText.undoLogFailure, PlanText.portionsTitle, PlanText.fewerPortions, PlanText.morePortions,
            PlanText.plannedPortionNote, PlanText.prepTimeText(minutes: 25),
            PlanText.portionCountText(1), PlanText.portionCountText(2),
            PlanText.swapDifferenceText(choice: planned(.lunch, kcal: 770, protein: 42), current: lunch),
            PlanText.swapDifferenceText(choice: planned(.lunch, kcal: 500, protein: 30), current: lunch),
            PlanText.swapDifferenceText(choice: lunch, current: lunch)
        ]
        for meal in Meal.allCases {
            texts.append(meal.title)
            texts.append(PlanText.logTitle(for: meal))
            texts.append(PlanText.loggedMealMessage(meal: meal))
            texts.append(PlanText.swapTitle(for: meal))
        }
        for text in texts {
            #expect(!text.isEmpty)
            #expect(!text.contains("—"))
        }
    }
}
