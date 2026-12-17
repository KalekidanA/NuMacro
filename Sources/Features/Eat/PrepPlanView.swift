// Sources/Features/Eat/PrepPlanView.swift — batches to cook ahead for the rest of the week, with days and total amounts.
//
// 1. Objective: see which recipes to cook ahead and what to cook for each batch.
// 2. Most important: each batch's recipe, cook day and the days it covers, then its ingredient amounts.
// 3. Primary action: Done, which closes the sheet; the list is for reading while cooking.
// 4. Removed: steps and per-day portions; the recipe sheet has those.
// 5. Feedback: an empty week says so plainly, and each batch groups its days under one card.
import NuMacroKit
import SwiftUI

struct PrepPlanView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let startDay: Date

    private var calendar: Calendar { model.calendar }
    private var today: Date { calendar.startOfDay(for: .now) }
    private var plan: PrepPlan { model.prepPlan(from: startDay) }
    private var units: UnitSystem { model.profile?.unitSystem ?? .metric }

    var body: some View {
        let plan = plan
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    if !model.mealPlannerIsReady {
                        loadingRow
                    } else if plan.batches.isEmpty {
                        Text(verbatim: PlanText.prepEmpty)
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ForEach(plan.batches) { batch in
                            batchCard(batch)
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text(verbatim: PlanText.cookAheadTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.accentText)
                }
            }
        }
        .task {
            await model.loadMealPlanner()
        }
        .presentationDetents([.large])
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    // MARK: Batch

    private func batchCard(_ batch: PrepPlan.Batch) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(verbatim: batch.name)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: PlanText.cookDayText(batch.cookDay, today: today, calendar: calendar))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.accentText)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: PlanText.coveredDaysText(batch.days, today: today, calendar: calendar))
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            divider.padding(.vertical, Theme.Spacing.xs)
            ForEach(Array(batch.items.enumerated()), id: \.offset) { index, item in
                ingredientRow(item)
                if index < batch.items.count - 1 {
                    divider
                }
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardSurface)
        .overlay(cardBorder)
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

    private var loadingRow: some View {
        HStack(spacing: Theme.Spacing.m) {
            ProgressView()
                .tint(Theme.accent)
            Text(verbatim: PlanText.loading)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .background(cardSurface)
        .overlay(cardBorder)
        .accessibilityElement(children: .combine)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.track)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private var cardSurface: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
            .fill(Theme.surface)
            .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
            .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
    }

    private var cardBorder: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
            .stroke(Theme.surfaceBorder, lineWidth: 1)
    }
}

// MARK: Previews

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        PrepPlanView(startDay: .now)
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        PrepPlanView(startDay: .now)
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
