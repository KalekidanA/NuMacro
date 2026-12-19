// Sources/Features/Eat/RecipeSheet.swift — a planned meal's recipe: amounts per ingredient, then numbered steps.
//
// 1. Objective: see what to buy and how to cook a planned meal, scaled to a chosen number of portions.
// 2. Most important: the day and meal it belongs to, then the ingredient amounts and the numbered steps.
// 3. Primary action: Done, which closes the recipe.
// 4. Removed: editing, nutrition tables and logging; logging happens on Plan.
// 5. Feedback: the meal's day, calories, protein and time sit above the recipe with label and meat notes when
//    they apply, and the ingredient amounts scale live from the planned portion.
import NuMacroKit
import SwiftUI

struct RecipeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let planned: PlannedMeal
    /// The planned day this meal is shown on, passed by Plan.
    let day: Date
    /// That day's planned meals, passed by Plan so the sheet reads the plan once.
    let dayMeals: [PlannedMeal]
    @State private var portions: Double = 1
    @State private var stepCount = 0

    private var recipe: Recipe? { model.recipe(planned.recipeID) }
    private var units: UnitSystem { model.profile?.unitSystem ?? .metric }
    private var today: Date { model.calendar.startOfDay(for: .now) }

    private func notices(daySodiumMg: Double) -> [String] {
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

    /// Sodium of the planned day this meal is on, from the day's meals passed by Plan, or this meal when not found.
    private func daySodiumMg(in meals: [PlannedMeal]) -> Double {
        meals.contains(planned) ? meals.reduce(0) { $0 + ($1.nutrients.sodiumMg ?? 0) } : (planned.nutrients.sodiumMg ?? 0)
    }

    var body: some View {
        let notices = notices(daySodiumMg: daySodiumMg(in: dayMeals))
        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    header
                    if let recipe {
                        if !notices.isEmpty {
                            noticesView(notices)
                        }
                        portionsControl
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
        .sheetStyle()
        .sensoryFeedback(.selection, trigger: stepCount)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text(verbatim: PlanText.recipeHeading(
                meal: planned.meal, day: day, today: today, calendar: model.calendar
            ))
            .scaledFont(size: 12, weight: .bold)
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundStyle(Theme.textSecondary)
            .accessibilityAddTraits(.isHeader)
            Text(verbatim: recipe?.name ?? planned.recipeID)
                .font(Fonts.display(size: 30, relativeTo: .title))
                .textCase(.uppercase)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: PlanText.detailText(
                planned: planned, minutes: recipe?.minutes ?? 0, portions: portions
            ))
            .scaledFont(size: 15, weight: .semibold)
            .foregroundStyle(Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.numericText())
        }
    }

    // MARK: Portions

    private var portionsControl: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(spacing: Theme.Spacing.m) {
                Text(verbatim: PlanText.portionsTitle)
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                Spacer(minLength: Theme.Spacing.s)
                stepButton(
                    systemImage: "minus", label: LocalizedStringKey(PlanText.fewerPortions),
                    disabled: portions <= PlanText.minimumPortions
                ) {
                    adjustPortions(by: -0.5)
                }
                Text(verbatim: PlanText.portionCountText(portions))
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                    .frame(minWidth: 92)
                    .multilineTextAlignment(.center)
                    .contentTransition(.numericText())
                stepButton(
                    systemImage: "plus", label: LocalizedStringKey(PlanText.morePortions),
                    disabled: portions >= PlanText.maximumPortions
                ) {
                    adjustPortions(by: 0.5)
                }
            }
            if portions == 1 {
                Text(verbatim: PlanText.plannedPortionNote)
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(elevated: false)
    }

    private func stepButton(
        systemImage: String, label: LocalizedStringKey, disabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .scaledFont(size: 16, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.background))
                .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
        .accessibilityLabel(Text(label))
    }

    private func adjustPortions(by amount: Double) {
        let next = min(max(portions + amount, PlanText.minimumPortions), PlanText.maximumPortions)
        guard next != portions else { return }
        portions = next
        stepCount += 1
    }

    // MARK: Notices

    private func noticesView(_ notices: [String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ForEach(notices, id: \.self) { line in
                Text(verbatim: line)
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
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
            .cardSurface()
        }
    }

    private func ingredientRow(_ item: PlannedItem) -> some View {
        let ingredient = model.ingredient(item.ingredient)
        let grams = PlanText.scaledGrams(item.grams, portions: portions)
        return HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Text(verbatim: ingredient?.name ?? item.ingredient)
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Theme.Spacing.s)
            Text(verbatim: PlanText.amountText(grams: grams, ingredient: ingredient, units: units))
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .contentTransition(.numericText())
        }
        .padding(.vertical, Theme.Spacing.m)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private var divider: some View {
        HairlineDivider()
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
                            .scaledFont(size: 16, weight: .regular)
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
        let planned = PlannedMeal(
            meal: .lunch, recipeID: "preview",
            items: [PlannedItem(ingredient: "chicken-breast", grams: 150)],
            nutrients: Nutrients(kcal: 620, protein: 38, carbs: 62, fat: 18),
            target: Nutrients(kcal: 600, protein: 36, carbs: 60, fat: 18)
        )
        RecipeSheet(planned: planned, day: .now, dayMeals: [planned])
            .environment(model)
            .preferredColorScheme(.light)
    }
}
