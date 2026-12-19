// Sources/Features/Eat/MealSwapSheet.swift — sheet with three to five fitting meals to swap in for a planned one.
//
// 1. Objective: pick a different meal for this day that still fits the plan.
// 2. Most important: each choice's name, calories, protein and how it differs from the meal it replaces.
// 3. Primary action: tapping a choice swaps it in and closes the sheet.
// 4. Removed: portion editing, ingredients and nutrition tables; those live on the recipe.
// 5. Feedback: a haptic on swap, rows dim while saving; saving errors show in plain text and the sheet stays open.
import NuMacroKit
import SwiftUI

struct MealSwapSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let planned: PlannedMeal
    let day: Date
    @State private var errorMessage: String?
    @State private var swapCount = 0
    @State private var isSaving = false
    @State private var choices: [PlannedMeal] = []
    @State private var choicesAreReady = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    if let errorMessage {
                        Text(verbatim: errorMessage)
                            .scaledFont(size: 14, weight: .medium)
                            .foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !choicesAreReady {
                        HStack(spacing: Theme.Spacing.s) {
                            ProgressView()
                                .tint(Theme.accent)
                            Text(verbatim: PlanText.loading)
                                .scaledFont(size: 15, weight: .regular)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, Theme.Spacing.l)
                    } else if choices.isEmpty {
                        Text(verbatim: PlanText.noSwaps)
                            .scaledFont(size: 15, weight: .regular)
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
            .task {
                guard !choicesAreReady else { return }
                choices = model.mealSwaps(for: planned, on: day)
                choicesAreReady = true
            }
            .navigationTitle(Text(verbatim: PlanText.swapTitle(for: planned.meal)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .sheetStyle()
        .sensoryFeedback(.success, trigger: swapCount)
    }

    private func choiceRow(_ choice: PlannedMeal) -> some View {
        let name = model.recipe(choice.recipeID)?.name ?? choice.recipeID
        let detail = PlanText.swapDetailText(planned: choice)
        let difference = PlanText.swapDifferenceText(choice: choice, current: planned)
        return Button {
            swap(to: choice)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(verbatim: name)
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: detail)
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
                Text(verbatim: difference)
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .multilineTextAlignment(.leading)
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .cardSurface()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isSaving)
        .opacity(isSaving ? 0.6 : 1)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text(verbatim: "\(detail), \(difference)"))
        .accessibilityHint(Text("Swaps this meal and closes."))
    }

    private func swap(to choice: PlannedMeal) {
        guard !isSaving else { return }
        isSaving = true
        errorMessage = nil
        do {
            try model.swapMeal(planned, with: choice, on: day)
            swapCount += 1
            dismiss()
        } catch {
            isSaving = false
            errorMessage = PlanText.swapFailure
        }
    }
}
