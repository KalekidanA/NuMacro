// Sources/Features/Eat/DescribedFoodRow.swift — one food from a described meal, with its amount, and the search to replace it.
import NuMacroKit
import SwiftUI

struct DescribedFoodRow: View {
    let row: DescribeMealViewModel.Row
    let onChange: (PortionDraft) -> Void
    let onReplace: () -> Void
    let onRemove: () -> Void
    @State private var stepCount = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .center, spacing: Theme.Spacing.s) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: row.draft?.food.name ?? row.item.food)
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if row.draft == nil {
                        Text("No match yet")
                            .scaledFont(size: 13, weight: .regular)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer(minLength: Theme.Spacing.s)
                if let draft = row.draft {
                    Text(verbatim: FoodText.caloriesText(draft.nutrients.kcal))
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                        .monospacedDigit()
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .motion(draft.quantityText)
                        .motion(draft.portionIndex)
                } else {
                    Button("Search", action: onReplace)
                        .scaledFont(size: 14, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .frame(minHeight: 44)
                        .buttonStyle(.plain)
                }
                moreMenu
            }
            if let draft = row.draft { amountControls(draft) }
        }
        .padding(.leading, Theme.Spacing.l)
        .padding(.trailing, Theme.Spacing.s)
        .padding(.vertical, Theme.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sensoryFeedback(.selection, trigger: stepCount)
        .sensoryFeedback(.selection, trigger: row.draft?.portionIndex ?? 0)
    }

    private var moreMenu: some View {
        Menu {
            Button("Replace", systemImage: "magnifyingglass", action: onReplace)
            Button("Remove", systemImage: "trash", role: .destructive, action: onRemove)
        } label: {
            Image(systemName: "ellipsis")
                .scaledFont(size: 15, weight: .bold)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(Text("Change \(row.draft?.food.name ?? row.item.food)"))
    }

    private func amountControls(_ draft: PortionDraft) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            stepButton("minus", label: "Decrease amount", direction: -1, draft: draft)
            TextField("1", text: Binding(
                get: { draft.quantityText },
                set: { text in
                    var edited = draft
                    edited.quantityText = text
                    onChange(edited)
                }
            ))
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.center)
            .scaledFont(size: 17, weight: .bold)
            .foregroundStyle(Theme.textPrimary)
            .monospacedDigit()
            .frame(width: 64)
            .frame(minHeight: 44)
            .accessibilityLabel(Text("Quantity"))
            stepButton("plus", label: "Increase amount", direction: 1, draft: draft)
            Spacer(minLength: 0)
            portionMenu(draft)
        }
    }

    /// A menu with its own label, because a plain picker outgrows the row at large text sizes.
    private func portionMenu(_ draft: PortionDraft) -> some View {
        Menu {
            Picker("Portion", selection: Binding(
                get: { draft.portionIndex },
                set: { index in
                    var edited = draft
                    edited.portionIndex = index
                    onChange(edited)
                }
            )) {
                ForEach(draft.choices.indices, id: \.self) { index in
                    Text(verbatim: draft.choices[index].label).tag(index)
                }
            }
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                Text(verbatim: draft.portion.label)
                    .scaledFont(size: 15, weight: .medium)
                    .lineLimit(2)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.up.chevron.down")
                    .scaledFont(size: 12, weight: .semibold)
            }
            .foregroundStyle(Theme.accentText)
            .padding(.trailing, Theme.Spacing.s)
            .frame(minHeight: 44)
        }
        .accessibilityLabel(Text("Portion"))
        .accessibilityValue(Text(verbatim: draft.portion.label))
    }

    private func stepButton(
        _ systemImage: String, label: LocalizedStringKey, direction: Int, draft: PortionDraft
    ) -> some View {
        Button {
            var edited = draft
            edited.adjust(by: direction)
            onChange(edited)
            stepCount += 1
        } label: {
            Image(systemName: systemImage)
                .scaledFont(size: 14, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.background).padding(4))
                .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1).padding(4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

/// Searches for the right food for one row. Starts with the words the user used.
struct FoodPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let model: AppModel
    @State var query: String
    let onPick: (Food) -> Void
    @State private var results: [Food] = []

    var body: some View {
        NavigationStack {
            List(results) { food in
                Button {
                    onPick(food)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: food.name)
                            .scaledFont(size: 15, weight: .semibold)
                            .foregroundStyle(Theme.textPrimary)
                        if let brand = food.brand, !brand.isEmpty {
                            Text(verbatim: brand)
                                .scaledFont(size: 13, weight: .regular)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .overlay {
                if results.isEmpty {
                    Text(query.isEmpty ? "Search for the right food." : "No match. Try another word.")
                        .scaledFont(size: 15, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search foods"))
            .autocorrectionDisabled()
            .task(id: query) {
                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    results = []
                    return
                }
                let found = await model.searchFoodsOffMain(trimmed)
                guard !Task.isCancelled else { return }
                results = found
            }
            .navigationTitle(Text("Pick a food"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
