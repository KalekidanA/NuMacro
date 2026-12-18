// Sources/Features/Eat/PortionSheet.swift — choose the meal, portion and amount for a food, then log or save it.
//
// 1. Objective: set the right amount of a food and confirm it.
// 2. Most important: live calories for the chosen amount, the portion and quantity controls.
// 3. Primary action: Log for a new food, or Save when editing an entry.
// 4. Removed: search, barcode and nutrition tables; only the amount and meal matter here.
// 5. Feedback: calories and macros update as you type or step, the star fills when favorited,
//    a haptic confirms the save, and errors show in plain text.
import NuMacroKit
import SwiftUI

struct PortionSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let food: Food
    let day: Date
    let editing: FoodEntry?
    let sourceDetailOverride: String?
    let onSaved: (() -> Void)?
    @State private var meal: Meal
    @State private var draft: PortionDraft
    @State private var errorMessage: String?
    @State private var saveSucceeded = false
    @FocusState private var quantityFocused: Bool

    init(
        food: Food, day: Date, meal: Meal, initialAmount: FoodAmount? = nil, editing: FoodEntry? = nil,
        sourceDetailOverride: String? = nil, onSaved: (() -> Void)? = nil
    ) {
        self.food = food
        self.day = day
        self.editing = editing
        self.sourceDetailOverride = sourceDetailOverride
        self.onSaved = onSaved
        _meal = State(initialValue: editing?.meal ?? meal)
        _draft = State(initialValue: PortionDraft(food: food, amount: editing?.amount ?? initialAmount))
    }

    private var isFavorite: Bool {
        model.isFavorite(food)
    }

    private var nutrients: Nutrients {
        draft.nutrients
    }

    /// A quiet line when this portion uses over 40% of a doctor's sodium limit.
    private var sodiumLine: String? {
        PlanText.portionSodiumNotice(
            sodiumMg: nutrients.sodiumMg, limitMg: model.profile?.doctorLimits.sodiumLimitMg
        )
    }

    /// "Contains milk" when a food's known allergens share one with the profile. Nil when unknown.
    private var allergenText: String? {
        guard let allergens = food.allergens, !allergens.isEmpty, let profile = model.profile else { return nil }
        let shared = Allergen.allCases.filter { allergens.contains($0) && profile.allergens.contains($0) }
        guard !shared.isEmpty else { return nil }
        let names = shared.map(Self.allergenName).joined(separator: ", ")
        return String(localized: "Contains \(names)")
    }

    private static func allergenName(_ allergen: Allergen) -> String {
        switch allergen {
        case .peanut: String(localized: "peanuts")
        case .treeNut: String(localized: "tree nuts")
        case .dairy: String(localized: "milk")
        case .egg: String(localized: "eggs")
        case .soy: String(localized: "soy")
        case .gluten: String(localized: "gluten")
        case .fish: String(localized: "fish")
        case .shellfish: String(localized: "shellfish")
        case .sesame: String(localized: "sesame")
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                if let allergenText {
                    Text(verbatim: allergenText)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                calorieSummary
                if let sodiumLine {
                    Text(verbatim: sodiumLine)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                MealChipPicker(meal: $meal)
                portionCard
                if let message = errorMessage {
                    Text(verbatim: message)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PrimaryButton(
                    editing == nil ? LocalizedStringKey("Log") : LocalizedStringKey("Save"),
                    systemImage: "checkmark",
                    action: save
                )
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .onChange(of: draft.quantityText) { _, _ in
            errorMessage = nil
        }
        .sensoryFeedback(.success, trigger: saveSucceeded)
    }

    // MARK: Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .center, spacing: Theme.Spacing.s) {
                SectionLabel(editing == nil ? LocalizedStringKey("Log food") : LocalizedStringKey("Edit entry"))
                Spacer(minLength: 0)
                Button("Cancel") {
                    dismiss()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
                .frame(minWidth: 44, minHeight: 44)
                .buttonStyle(.plain)
            }
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(verbatim: food.name)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let brand = food.brand, !brand.isEmpty {
                        Text(verbatim: brand)
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Text(verbatim: sourceDetailOverride ?? SharedFoodText.portionSourceDetail(for: food))
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.Spacing.s)
                Button(action: toggleFavorite) {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(isFavorite ? Theme.accent : Theme.textSecondary)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.surface))
                        .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFavorite ? Text("Remove from favorites") : Text("Add to favorites"))
            }
        }
    }

    private var calorieSummary: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Text(verbatim: FoodText.kcal(nutrients.kcal))
                    .font(Fonts.display(size: 44, relativeTo: .largeTitle))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                Text(verbatim: "kcal")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            HStack(spacing: Theme.Spacing.l) {
                macroItem("Protein", value: nutrients.protein)
                macroItem("Carbs", value: nutrients.carbs)
                macroItem("Fat", value: nutrients.fat)
            }
        }
    }

    private func macroItem(_ title: LocalizedStringKey, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
            Text(verbatim: "\(FoodText.grams(value)) g")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var portionCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Amount")
            HStack(spacing: Theme.Spacing.s) {
                Text("Portion")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Spacing.s)
                Picker("Portion", selection: portionSelection) {
                    ForEach(draft.choices.indices, id: \.self) { index in
                        Text(verbatim: draft.choices[index].label)
                            .tag(index)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.accentText)
                .accessibilityLabel(Text("Portion"))
            }
            divider
            HStack(spacing: Theme.Spacing.m) {
                stepButton(systemImage: "minus", label: "Decrease amount") {
                    draft.adjust(by: -1)
                }
                TextField("1", text: $draft.quantityText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                    .frame(maxWidth: 120, minHeight: 48)
                    .focused($quantityFocused)
                    .accessibilityLabel(Text("Quantity"))
                stepButton(systemImage: "plus", label: "Increase amount") {
                    draft.adjust(by: 1)
                }
                Spacer(minLength: 0)
                Text(verbatim: "\(PortionDraft.text(for: draft.quantity ?? 0)) × \(draft.portion.label)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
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

    private var divider: some View {
        Rectangle()
            .fill(Theme.track)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private var portionSelection: Binding<Int> {
        Binding(
            get: { draft.portionIndex },
            set: { draft.portionIndex = $0 }
        )
    }

    private func stepButton(systemImage: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.background))
                .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    // MARK: Actions

    private func toggleFavorite() {
        errorMessage = nil
        do {
            try model.setFavorite(food, !isFavorite)
        } catch {
            errorMessage = String(localized: "We couldn't save that favorite. Please try again.")
        }
    }

    private func save() {
        guard let problem = draft.problem else {
            guard let amount = draft.amount else { return }
            do {
                if let editing {
                    try model.updateEntry(editing, amount: amount, meal: meal)
                } else {
                    let date = FoodLogTime.date(on: day, meal: meal, calendar: model.calendar, now: .now)
                    try model.logFood(food, amount: amount, meal: meal, on: date)
                }
                saveSucceeded = true
                dismiss()
                onSaved?()
            } catch {
                errorMessage = String(localized: "We couldn't save this food. Please try again.")
            }
            return
        }
        errorMessage = problem
    }
}

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        PortionSheet(food: previewFood, day: .now, meal: .lunch)
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        PortionSheet(food: previewFood, day: .now, meal: .dinner)
            .environment(model)
            .preferredColorScheme(.dark)
    }
}

private let previewFood = Food(
    id: "usda:preview-chicken",
    name: "Chicken breast, grilled",
    per100g: Nutrients(kcal: 165, protein: 31, carbs: 0, fat: 3.6),
    portions: [FoodPortion(label: "cup, chopped", grams: 140), FoodPortion(label: "small breast", grams: 120)]
)
