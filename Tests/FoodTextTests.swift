// Tests/FoodTextTests.swift — meal titles, amount and nutrient text, "left"/"over" lines and quick add limits.
import Foundation
import NuMacroKit
import Testing
@testable import NuMacro

struct FoodTextTests {
    // MARK: Titles

    @Test func mealTitlesAreReadable() {
        #expect(Meal.breakfast.title == "Breakfast")
        #expect(Meal.lunch.title == "Lunch")
        #expect(Meal.dinner.title == "Dinner")
        #expect(Meal.snack.title == "Snack")
        #expect(Set(Meal.allCases.map(\.title)).count == Meal.allCases.count)
    }

    // MARK: Amounts and nutrients

    @Test func amountTextShowsPortionsAndGrams() {
        let cooked = FoodPortion(label: "cup, cooked", grams: 158)
        #expect(FoodText.amountText(FoodAmount(quantity: 2, portion: cooked)) == "2 × cup, cooked")
        #expect(FoodText.amountText(FoodAmount(quantity: 0.5, portion: cooked)) == "0.5 × cup, cooked")

        let grams = FoodPortion(label: "g", grams: 1)
        #expect(FoodText.amountText(FoodAmount(quantity: 150, portion: grams)) == "150 g")

        let ounces = FoodPortion(label: "oz", grams: 28.35)
        #expect(FoodText.amountText(FoodAmount(quantity: 6, portion: ounces)) == "6 oz")

        let hundred = FoodPortion(label: "100 g", grams: 100)
        #expect(FoodText.amountText(FoodAmount(quantity: 1, portion: hundred)) == "100 g")
        #expect(FoodText.amountText(FoodAmount(quantity: 1.5, portion: hundred)) == "150 g")
    }

    @Test func leftAndOverText() {
        #expect(FoodText.remainingText(left: 1240, unit: "kcal") == "1,240 kcal left")
        #expect(FoodText.remainingText(left: -120, unit: "kcal") == "120 kcal over")
        #expect(FoodText.remainingText(left: 0, unit: "kcal") == "0 kcal left")
        #expect(FoodText.remainingText(left: 60, unit: "g") == "60 g left")
        #expect(FoodText.remainingText(left: -12, unit: "g") == "12 g over")
    }

    @Test func nutrientsTextAndProgress() {
        #expect(FoodText.caloriesText(142.6) == "143 kcal")
        #expect(FoodText.progressText(eaten: 940, target: 2180, unit: "kcal") == "940 of 2,180 kcal")
        #expect(FoodText.progressText(eaten: 61.6, target: 144, unit: "g") == "62 of 144 g")
        #expect(FoodText.progressText(eaten: 10, target: nil, unit: "g") == "—")
        #expect(FoodText.progress(eaten: 1090, target: 2180) == 0.5)
        #expect(FoodText.progress(eaten: 10, target: 0) == 0)
        #expect(FoodText.progress(eaten: 10, target: nil) == 0)
    }

    @Test func dayLabels() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let today = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC
        let yesterday = today.addingTimeInterval(-86_400)
        let older = today.addingTimeInterval(-5 * 86_400)

        #expect(FoodText.dayLabel(for: today, today: today, calendar: calendar) == "Today")
        #expect(FoodText.dayLabel(for: yesterday, today: today, calendar: calendar) == "Yesterday")
        let label = FoodText.dayLabel(for: older, today: today, calendar: calendar)
        #expect(label != "Today" && label != "Yesterday")
        #expect(label.contains("Dec"))
    }

    // MARK: Quick add

    @Test func quickAddNeedsCaloriesWithinRange() {
        var draft = QuickAddDraft(meal: .lunch)
        #expect(draft.problem == "Enter calories, for example 450.")
        #expect(draft.nutrients == nil)

        draft.calories = "   "
        #expect(draft.problem == "Enter calories, for example 450.")

        draft.calories = "5001"
        #expect(draft.problem == "Enter calories from 0 to 5,000.")

        draft.calories = "-5"
        #expect(draft.problem == "Enter calories from 0 to 5,000.")

        draft.calories = "abc"
        #expect(draft.problem == "Enter calories from 0 to 5,000.")

        draft.calories = "0"
        #expect(draft.problem == nil)
        #expect(draft.nutrients?.kcal == 0)

        draft.calories = "5000"
        #expect(draft.problem == nil)
        #expect(draft.nutrients?.kcal == 5000)
    }

    @Test func quickAddMacrosAndName() {
        var draft = QuickAddDraft(meal: .dinner)
        draft.calories = "520"
        draft.protein = "38"
        draft.carbs = "48"
        draft.fat = "19"
        draft.name = "  Chicken wrap  "
        #expect(draft.problem == nil)
        #expect(draft.displayName == "Chicken wrap")
        #expect(draft.nutrients == Nutrients(kcal: 520, protein: 38, carbs: 48, fat: 19))
        #expect(draft.meal == .dinner)

        draft.name = "   "
        #expect(draft.displayName == "Quick add")

        draft.protein = "501"
        #expect(draft.problem == "Enter protein from 0 to 500 g.")
        #expect(draft.nutrients == nil)

        draft.protein = "500"
        #expect(draft.problem == nil)

        draft.carbs = "x"
        #expect(draft.problem == "Enter carbs from 0 to 500 g.")

        draft.carbs = ""
        draft.fat = "500.1"
        #expect(draft.problem == "Enter fat from 0 to 500 g.")

        draft.fat = "12,5"
        #expect(draft.problem == nil)
        #expect(draft.nutrients?.fat == 12.5)

        var bare = QuickAddDraft(meal: .snack)
        bare.calories = "200"
        #expect(bare.problem == nil)
        #expect(bare.nutrients == Nutrients(kcal: 200, protein: 0, carbs: 0, fat: 0))
    }
}
