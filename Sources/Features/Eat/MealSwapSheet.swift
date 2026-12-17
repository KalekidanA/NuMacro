// Sources/Features/Eat/MealSwapSheet.swift — sheet with up to five fitting meals to swap in for a planned one.
//
// 1. Objective: pick a different meal for this day that still fits the plan.
// 2. Most important: each choice's name, calories and protein.
// 3. Primary action: tapping a choice swaps it in and closes the sheet.
// 4. Removed: portion editing, ingredients and nutrition tables; those live on the recipe.
// 5. Feedback: a haptic on swap; saving errors show in plain text and the sheet stays open.
import NuMacroKit
import SwiftUI

struct MealSwapSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let planned: PlannedMeal
    let day: Date
    @State private var errorMessage: String?
    @State private var swapCount = 0

    private var choices: [PlannedMeal] {
        model.mealSwaps(for: planned, on: day)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    if let errorMessage {
                        Text(verbatim: errorMessage)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if choices.isEmpty {
                        Text(verbatim: PlanText.noSwaps)
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ForEach(choices, id: \.recipeID) { choice in
                            choiceRow(choice)
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text(verbatim: PlanText.swapTitle(for: planned.meal)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.accentText)
                }
            }
        }
        .presentationDetents([.large])
        .presentationCornerRadius(Theme.Radius.sheet)
        .sensoryFeedback(.success, trigger: swapCount)
    }

    private func choiceRow(_ choice: PlannedMeal) -> some View {
        let name = model.recipe(choice.recipeID)?.name ?? choice.recipeID
        return Button {
            swap(to: choice)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(verbatim: name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: PlanText.swapDetailText(planned: choice))
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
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
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text(verbatim: PlanText.swapDetailText(planned: choice)))
        .accessibilityHint(Text("Swaps this meal and closes."))
    }

    private func swap(to choice: PlannedMeal) {
        errorMessage = nil
        do {
            try model.swapMeal(planned, with: choice, on: day)
            swapCount += 1
            dismiss()
        } catch {
            errorMessage = PlanText.swapFailure
        }
    }
}
