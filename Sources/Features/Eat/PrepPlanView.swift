// Sources/Features/Eat/PrepPlanView.swift — batches to cook ahead for the rest of the week, with days, amounts and steps.
//
// 1. Objective: see which recipes to cook ahead and how to cook each batch in order.
// 2. Most important: each batch's recipe, cook day and days it covers, then its amounts, time and steps.
// 3. Primary action: Done, which closes the sheet; the list is for reading while cooking.
// 4. Removed: per-day portions and nutrition numbers; the recipe sheet and plan have those.
// 5. Feedback: an empty week says so plainly, and each batch groups its days, time, amounts and steps in order under one card.
import NuMacroKit
import SwiftUI

struct PrepPlanView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let startDay: Date

    @State private var prepared = false

    private var calendar: Calendar { model.calendar }
    private var today: Date { calendar.startOfDay(for: .now) }
    private var plan: PrepPlan { model.prepPlan(from: startDay) }
    private var units: UnitSystem { model.profile?.unitSystem ?? .metric }
    private var prepareKey: String {
        "\(model.cacheRevision)-\(startDay.timeIntervalSince1970)-\(model.mealPlannerIsReady)"
    }

    var body: some View {
        let plan = plan
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    if !model.mealPlannerIsReady || !prepared {
                        loadingRow
                    } else if plan.batches.isEmpty {
                        Text(verbatim: PlanText.prepEmpty)
                            .scaledFont(size: 15, weight: .regular)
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
        .task(id: prepareKey) {
            await model.loadMealPlanner()
            model.prepareMealPlan(on: startDay)
            prepared = true
        }
        .sheetStyle()
    }

    // MARK: Batch

    private func batchCard(_ batch: PrepPlan.Batch) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(verbatim: batch.name)
                .scaledFont(size: 17, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: PlanText.cookDayText(batch.cookDay, today: today, calendar: calendar))
                .scaledFont(size: 14, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: PlanText.coveredDaysText(batch.days, today: today, calendar: calendar))
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if batch.minutes > 0 {
                Text(verbatim: PlanText.prepTimeText(minutes: batch.minutes))
                    .scaledFont(size: 14, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            divider.padding(.vertical, Theme.Spacing.xs)
            ForEach(Array(batch.items.enumerated()), id: \.offset) { index, item in
                ingredientRow(item)
                if index < batch.items.count - 1 {
                    divider
                }
            }
            if !batch.steps.isEmpty {
                divider.padding(.vertical, Theme.Spacing.xs)
                stepsSection(batch.steps)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func stepsSection(_ steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(PlanText.stepsTitle))
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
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
        .padding(.top, Theme.Spacing.xs)
    }

    private func ingredientRow(_ item: PlannedItem) -> some View {
        let ingredient = model.ingredient(item.ingredient)
        return HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Text(verbatim: ingredient?.name ?? item.ingredient)
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Theme.Spacing.s)
            Text(verbatim: PlanText.amountText(grams: item.grams, ingredient: ingredient, units: units))
                .scaledFont(size: 15, weight: .semibold)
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
                .scaledFont(size: 15, weight: .medium)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    private var divider: some View {
        HairlineDivider()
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
