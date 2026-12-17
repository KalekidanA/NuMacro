// Sources/Features/Eat/MealSection.swift — one meal's rows on Eat: its title, calorie sum and entries with swipe to delete.
import NuMacroKit
import SwiftUI

struct MealSection: View {
    let meal: Meal
    let entries: [FoodEntry]
    var onTap: (FoodEntry) -> Void = { _ in }
    let onDelete: (FoodEntry) -> Void

    var body: some View {
        Group {
            header
            ForEach(entries) { entry in
                row(entry)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            SectionLabel(LocalizedStringKey(meal.title))
            Spacer(minLength: Theme.Spacing.s)
            Text(verbatim: FoodText.caloriesText(entries.reduce(0) { $0 + $1.nutrients.kcal }))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.top, Theme.Spacing.l)
        .padding(.bottom, Theme.Spacing.xs)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func row(_ entry: FoodEntry) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: entry.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                if let amount = entry.amount {
                    Text(verbatim: FoodText.amountText(amount))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: Theme.Spacing.s)
            Text(verbatim: FoodText.caloriesText(entry.nutrients.kcal))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.vertical, Theme.Spacing.s)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .onTapGesture { onTap(entry) }
        .accessibilityAction(named: Text("Change amount or meal")) { onTap(entry) }
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                onDelete(entry)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens the portion sheet to change the amount or meal."))
    }
}
