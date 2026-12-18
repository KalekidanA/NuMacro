// Sources/Features/Eat/RecipeSheet.swift — a planned meal's recipe: amounts per ingredient, then numbered steps.
//
// 1. Objective: see what to buy and how to cook a planned meal.
// 2. Most important: the ingredient amounts and the numbered steps.
// 3. Primary action: Done, which closes the recipe.
// 4. Removed: editing, nutrition tables and logging; logging happens on Plan.
// 5. Feedback: the meal's calories, protein and time sit above the recipe, with label and meat notes when they apply.
import NuMacroKit
import SwiftUI

struct RecipeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let planned: PlannedMeal

    private var recipe: Recipe? { model.recipe(planned.recipeID) }
    private var units: UnitSystem { model.profile?.unitSystem ?? .metric }

    private var notices: [String] {
        var lines: [String] = []
        if let profile = model.profile {
            if let line = PlanText.allergyNotice(allergens: profile.allergens) {
                lines.append(line)
            }
            if let recipe {
                let parts = recipe.items.compactMap { model.ingredient($0.ingredient) }
                if let line = PlanText.meatNotice(dietTags: profile.dietTags, ingredients: parts) {
                    lines.append(line)
                }
            }
            if let line = PlanText.sodiumOverLimitNotice(
                daySodiumMg: daySodiumMg, limitMg: profile.doctorLimits.sodiumLimitMg
            ) {
                lines.append(line)
            }
        }
        return lines
    }

    /// Sodium of the planned day this meal is on, or of this meal when the day can't be found.
    private var daySodiumMg: Double {
        let calendar = model.calendar
        let today = calendar.startOfDay(for: .now)
        guard let first = calendar.dateInterval(of: .weekOfYear, for: today)?.start else {
            return planned.nutrients.sodiumMg ?? 0
        }
        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: first) else { continue }
            let meals = model.plannedMeals(on: day)
            if meals.contains(planned) {
                return meals.reduce(0) { $0 + ($1.nutrients.sodiumMg ?? 0) }
            }
        }
        return planned.nutrients.sodiumMg ?? 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    header
                    if let recipe {
                        if !notices.isEmpty {
                            noticesView
                        }
                        ingredientsSection
                        stepsSection(recipe)
                    }
                    PrimaryButton(LocalizedStringKey(PlanText.done), systemImage: "checkmark") {
                        dismiss()
                    }
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("Recipe"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(planned.meal.title))
            Text(verbatim: recipe?.name ?? planned.recipeID)
                .font(Fonts.display(size: 30, relativeTo: .title))
                .textCase(.uppercase)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: PlanText.detailText(planned: planned, minutes: recipe?.minutes ?? 0))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Notices

    private var noticesView: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ForEach(notices, id: \.self) { line in
                Text(verbatim: line)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    // MARK: Ingredients

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(PlanText.ingredientsTitle))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(planned.items.enumerated()), id: \.offset) { index, item in
                    ingredientRow(item)
                    if index < planned.items.count - 1 {
                        divider
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                    .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
        }
    }

    private func ingredientRow(_ item: PlannedItem) -> some View {
        let ingredient = model.ingredient(item.ingredient)
        return HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Text(verbatim: ingredient?.name ?? item.ingredient)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Theme.Spacing.s)
            Text(verbatim: PlanText.amountText(grams: item.grams, ingredient: ingredient, units: units))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, Theme.Spacing.m)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.track)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    // MARK: Steps

    private func stepsSection(_ recipe: Recipe) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(PlanText.stepsTitle))
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: Theme.Spacing.m) {
                        Text(verbatim: "\(index + 1)")
                            .font(Fonts.display(size: 18, relativeTo: .headline))
                            .foregroundStyle(Theme.accentText)
                            .frame(minWidth: 22, alignment: .leading)
                            .accessibilityHidden(true)
                        Text(verbatim: step)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text(verbatim: "Step \(index + 1): \(step)"))
                }
            }
        }
    }
}

// MARK: Previews

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        RecipeSheet(
            planned: PlannedMeal(
                meal: .lunch, recipeID: "preview",
                items: [PlannedItem(ingredient: "chicken-breast", grams: 150)],
                nutrients: Nutrients(kcal: 620, protein: 38, carbs: 62, fat: 18),
                target: Nutrients(kcal: 600, protein: 36, carbs: 60, fat: 18)
            )
        )
        .environment(model)
        .preferredColorScheme(.light)
    }
}
