// Sources/Features/Eat/PlannedMealCard.swift — one meal on the Plan screen: recipe, numbers, logged mark and Swap.
import NuMacroKit
import SwiftUI

struct PlannedMealCard: View {
    let meal: Meal
    let planned: PlannedMeal?
    let recipe: Recipe?
    let isLogged: Bool
    var onOpen: () -> Void = {}
    var onSwap: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            header
            if let planned, let recipe {
                content(planned: planned, recipe: recipe)
            } else {
                Text(verbatim: PlanText.noMeal)
                    .scaledFont(size: 15, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .stroke(isLogged ? Theme.positive.opacity(0.6) : Theme.surfaceBorder, lineWidth: isLogged ? 1.5 : 1)
        )
        .motion(isLogged)
    }

    private var header: some View {
        HStack(spacing: Theme.Spacing.s) {
            SectionLabel(LocalizedStringKey(meal.title))
            Spacer(minLength: Theme.Spacing.s)
            if isLogged {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                        .bounceSymbol(value: isLogged)
                        .accessibilityHidden(true)
                    Text(verbatim: PlanText.logged)
                }
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Theme.positive)
                .accessibilityElement(children: .combine)
                .transition(.opacity)
            }
        }
    }

    private func content(planned: PlannedMeal, recipe: Recipe) -> some View {
        HStack(alignment: .center, spacing: Theme.Spacing.m) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(verbatim: recipe.name)
                        .scaledFont(size: 17, weight: .bold)
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: PlanText.detailText(planned: planned, minutes: recipe.minutes))
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: recipe.name))
            .accessibilityValue(Text(verbatim: PlanText.detailText(planned: planned, minutes: recipe.minutes)))
            .accessibilityHint(Text("Opens the recipe."))
            Button(action: onSwap) {
                Text(verbatim: PlanText.swap)
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .padding(.horizontal, Theme.Spacing.m)
                    .padding(.vertical, Theme.Spacing.s)
                    .background(Capsule().fill(Theme.track))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: PlanText.swapTitle(for: meal)))
        }
    }
}

#Preview("Light") {
    PlannedMealCard(
        meal: .lunch,
        planned: PlannedMeal(
            meal: .lunch, recipeID: "preview",
            items: [PlannedItem(ingredient: "chicken-breast", grams: 150)],
            nutrients: Nutrients(kcal: 620, protein: 38, carbs: 62, fat: 18),
            target: Nutrients(kcal: 600, protein: 36, carbs: 60, fat: 18)
        ),
        recipe: Recipe(
            id: "preview", name: "Chicken rice bowl", meals: [.lunch],
            items: [RecipeItem(ingredient: "chicken-breast", grams: 150)],
            steps: ["Cook the chicken."], minutes: 25
        ),
        isLogged: false
    )
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    VStack(spacing: Theme.Spacing.m) {
        PlannedMealCard(
            meal: .breakfast,
            planned: PlannedMeal(
                meal: .breakfast, recipeID: "preview",
                items: [], nutrients: Nutrients(kcal: 410, protein: 28, carbs: 40, fat: 14),
                target: Nutrients(kcal: 400, protein: 28, carbs: 40, fat: 14)
            ),
            recipe: Recipe(
                id: "preview", name: "Oats with yogurt and berries", meals: [.breakfast],
                items: [], steps: ["Cook the oats."], minutes: 10
            ),
            isLogged: true
        )
        PlannedMealCard(meal: .dinner, planned: nil, recipe: nil, isLogged: false)
    }
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
