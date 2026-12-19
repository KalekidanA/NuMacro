// Sources/Features/Eat/GroceryView.swift — the grocery list for the rest of the week, grouped by aisle, with ticks and sharing.
//
// 1. Objective: know what to buy for the rest of the week and tick items off while shopping.
// 2. Most important: the progress line, then each aisle's items with buyable amounts.
// 3. Primary action: tapping an item ticks it off, with a light haptic.
// 4. Removed: recipes and macro math; the list is only what to buy and how much.
// 5. Feedback: "8 of 21" and a bar fill as items are ticked, each aisle shows its own count,
//    ticked items dim and move to the bottom of their aisle, and "Everything is ticked." shows when the list is done.
import NuMacroKit
import SwiftUI

struct GroceryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let startDay: Date

    @State private var errorMessage: String?
    @State private var tickCount = 0
    @State private var prepared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var list: GroceryList { model.groceryList(from: startDay) }
    private var prepareKey: String {
        "\(model.cacheRevision)-\(startDay.timeIntervalSince1970)-\(model.mealPlannerIsReady)"
    }

    var body: some View {
        let list = list
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    if let errorMessage {
                        Text(verbatim: errorMessage)
                            .scaledFont(size: 14, weight: .medium)
                            .foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !model.mealPlannerIsReady || !prepared {
                        loadingRow
                    } else if list.items.isEmpty {
                        Text(verbatim: PlanText.groceryEmpty)
                            .scaledFont(size: 15, weight: .regular)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        summary(list)
                        shareButton(list)
                        ForEach(list.sections) { section in
                            sectionView(section)
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text(verbatim: PlanText.groceryListTitle))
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
        .sensoryFeedback(.impact(weight: .light), trigger: tickCount)
        .motion(tickCount)
        .sheetStyle()
    }

    // MARK: Header

    private func summary(_ list: GroceryList) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Text(verbatim: PlanText.groceryProgress(bought: list.boughtCount, total: list.totalCount))
                    .scaledFont(size: 17, weight: .bold)
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .motion(list.boughtCount)
                Spacer(minLength: Theme.Spacing.s)
                if list.isComplete {
                    Text(verbatim: PlanText.groceryDone)
                        .scaledFont(size: 14, weight: .semibold)
                        .foregroundStyle(Theme.positive)
                        .multilineTextAlignment(.trailing)
                }
            }
            ProgressBar(progress: Double(list.boughtCount) / Double(max(list.totalCount, 1)))
        }
        .accessibilityElement(children: .combine)
    }

    private func shareButton(_ list: GroceryList) -> some View {
        ShareLink(item: PlanText.groceryShareText(list)) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "square.and.arrow.up")
                    .scaledFont(size: 15, weight: .semibold)
                    .accessibilityHidden(true)
                Text(verbatim: PlanText.shareList)
                    .scaledFont(size: 15, weight: .semibold)
            }
            .foregroundStyle(Theme.accentText)
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 44)
            .background(Capsule().fill(Theme.track))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: PlanText.shareList))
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

    // MARK: Sections and rows

    private func sectionView(_ section: GroceryList.Section) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                SectionLabel(LocalizedStringKey(PlanText.sectionTitle(section)))
                Spacer(minLength: Theme.Spacing.s)
                Text(verbatim: PlanText.groceryProgress(bought: section.boughtCount, total: section.totalCount))
                    .scaledFont(size: 12, weight: .bold)
                    .foregroundStyle(Theme.textSecondary)
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .motion(section.boughtCount)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                    row(item)
                    if index < section.items.count - 1 {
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

    private func row(_ item: GroceryList.Item) -> some View {
        let status = item.isBought ? String(localized: "Ticked") : String(localized: "Not ticked")
        let value = [item.amount, status].compactMap { $0 }.joined(separator: ", ")
        return Button {
            toggle(item)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
                Image(systemName: item.isBought ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 20, weight: .semibold)
                    .foregroundStyle(item.isBought ? Theme.positive : Theme.textSecondary)
                    .bounceSymbol(value: item.isBought)
                    .accessibilityHidden(true)
                Text(verbatim: item.name)
                    .scaledFont(size: 15, weight: .regular)
                    .foregroundStyle(item.isBought ? Theme.textSecondary : Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Theme.Spacing.s)
                if let amount = item.amount {
                    Text(verbatim: amount)
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(item.isBought ? Theme.textSecondary : Theme.textPrimary)
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                }
            }
            .padding(.vertical, Theme.Spacing.m)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: item.name))
        .accessibilityValue(Text(verbatim: value))
        .accessibilityAddTraits(item.isBought ? .isSelected : [])
    }

    private var divider: some View {
        HairlineDivider()
    }

    // MARK: Actions

    private func toggle(_ item: GroceryList.Item) {
        errorMessage = nil
        do {
            try model.setBought(!item.isBought, ingredient: item.ingredientID, from: startDay)
            tickCount += 1
        } catch {
            errorMessage = PlanText.groceryFailure
        }
    }
}

// MARK: Previews

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        GroceryView(startDay: .now)
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        GroceryView(startDay: .now)
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
