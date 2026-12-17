// Sources/Features/Eat/QuickAddSheet.swift — quick add: calories and macros without a food, with a meal and optional name.
import NuMacroKit
import SwiftUI

/// The typed quick add fields. Parsing and limits live here so they're easy to test.
struct QuickAddDraft: Equatable {
    static let maxCalories: Double = 5_000
    static let maxGrams: Double = 500

    var name = ""
    var calories = ""
    var protein = ""
    var carbs = ""
    var fat = ""
    var meal: Meal

    init(meal: Meal = .snack) {
        self.meal = meal
    }

    /// Fills the form from a saved quick add, so it can be edited.
    init(editing entry: FoodEntry) {
        let defaultName = String(localized: "Quick add")
        name = entry.name == defaultName ? "" : entry.name
        calories = Self.text(for: entry.nutrients.kcal)
        protein = Self.text(for: entry.nutrients.protein)
        carbs = Self.text(for: entry.nutrients.carbs)
        fat = Self.text(for: entry.nutrients.fat)
        meal = entry.meal
    }

    /// No grouping: "1,250" would be read back as 1.25.
    private static func text(for value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never))
    }

    /// The name to show, or "Quick add" when left empty.
    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "Quick add") : trimmed
    }

    /// A plain line when a field needs fixing, otherwise nil.
    var problem: String? {
        guard let kcal = Self.number(from: calories) else {
            let empty = calories.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            return empty
                ? String(localized: "Enter calories, for example 450.")
                : String(localized: "Enter calories from 0 to 5,000.")
        }
        guard (0...Self.maxCalories).contains(kcal) else {
            return String(localized: "Enter calories from 0 to 5,000.")
        }
        if let problem = Self.macroProblem(protein, field: String(localized: "protein")) {
            return problem
        }
        if let problem = Self.macroProblem(carbs, field: String(localized: "carbs")) {
            return problem
        }
        return Self.macroProblem(fat, field: String(localized: "fat"))
    }

    /// The numbers to save, or nil while a field has a problem.
    var nutrients: Nutrients? {
        guard problem == nil, let kcal = Self.number(from: calories) else { return nil }
        func grams(_ text: String) -> Double {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? 0 : Self.number(from: trimmed) ?? 0
        }
        return Nutrients(kcal: kcal, protein: grams(protein), carbs: grams(carbs), fat: grams(fat))
    }

    /// Reads a typed number, accepting a comma as the decimal mark.
    static func number(from text: String) -> Double? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }

    private static func macroProblem(_ text: String, field: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        guard let value = number(from: trimmed), (0...maxGrams).contains(value) else {
            return String(localized: "Enter \(field) from 0 to 500 g.")
        }
        return nil
    }
}

struct QuickAddSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let day: Date
    let editing: FoodEntry?
    @State private var draft: QuickAddDraft
    @State private var errorMessage: String?
    @State private var saveSucceeded = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case calories, protein, carbs, fat, name
    }

    init(day: Date = .now, meal: Meal = .snack, editing: FoodEntry? = nil) {
        self.day = day
        self.editing = editing
        if let editing {
            _draft = State(initialValue: QuickAddDraft(editing: editing))
        } else {
            _draft = State(initialValue: QuickAddDraft(meal: meal))
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                mealPicker
                calorieField
                macroFields
                nameField
                if let message = errorMessage {
                    Text(message)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PrimaryButton(
                    editing == nil ? LocalizedStringKey("Log food") : LocalizedStringKey("Save"),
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
        .onChange(of: draft) { _, _ in
            errorMessage = nil
        }
        .sensoryFeedback(.success, trigger: saveSucceeded)
        .onAppear {
            focusedField = .calories
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                SectionLabel(editing == nil ? LocalizedStringKey("Quick add") : LocalizedStringKey("Edit quick add"))
                Text("Quick add")
                    .font(Fonts.display(size: 32, relativeTo: .title))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer(minLength: 0)
            Button("Cancel") {
                dismiss()
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Theme.textSecondary)
            .frame(minWidth: 44, minHeight: 44)
            .buttonStyle(.plain)
        }
    }

    private var mealPicker: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Meal")
            HStack(spacing: Theme.Spacing.xs) {
                ForEach(Meal.allCases, id: \.self) { meal in
                    let selected = draft.meal == meal
                    Button {
                        draft.meal = meal
                    } label: {
                        Text(LocalizedStringKey(meal.title))
                            .font(.system(size: 14, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(selected ? Theme.onAccent : Theme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(Capsule().fill(selected ? Theme.accent : Theme.surface))
                            .overlay(
                                Capsule().stroke(selected ? Color.clear : Theme.surfaceBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private var calorieField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Calories")
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                TextField("For example 450", text: $draft.calories)
                    .keyboardType(.decimalPad)
                    .font(Fonts.display(size: 36, relativeTo: .title))
                    .foregroundStyle(Theme.textPrimary)
                    .focused($focusedField, equals: .calories)
                    .accessibilityLabel(Text("Calories"))
                Text(verbatim: "kcal")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 64)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            Text("Enter the calories from the label or your best guess.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var macroFields: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Macros")
            VStack(spacing: 0) {
                macroRow("Protein", text: $draft.protein, field: .protein)
                rowDivider
                macroRow("Carbs", text: $draft.carbs, field: .carbs)
                rowDivider
                macroRow("Fat", text: $draft.fat, field: .fat)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
        }
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Theme.track)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private func macroRow(_ title: LocalizedStringKey, text: Binding<String>, field: Field) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Theme.Spacing.s)
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .focused($focusedField, equals: field)
                .frame(maxWidth: 120)
                .accessibilityLabel(Text(title))
            Text(verbatim: "g")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(minHeight: 52)
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Name (optional)")
            TextField("Quick add", text: $draft.name)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .focused($focusedField, equals: .name)
                .submitLabel(.done)
                .padding(.horizontal, Theme.Spacing.l)
                .frame(minHeight: 52)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .stroke(Theme.surfaceBorder, lineWidth: 1)
                )
                .accessibilityLabel(Text("Name"))
        }
    }

    // MARK: Saving

    private func save() {
        guard let problem = draft.problem else {
            guard let nutrients = draft.nutrients else { return }
            do {
                if let editing {
                    try model.updateQuickAdd(
                        editing, name: draft.displayName, nutrients: nutrients, meal: draft.meal
                    )
                } else {
                    try model.quickAdd(
                        name: draft.displayName, nutrients: nutrients, meal: draft.meal,
                        on: logDate(for: draft.meal)
                    )
                }
                saveSucceeded = true
                dismiss()
            } catch {
                errorMessage = String(localized: "We couldn't save this food. Please try again.")
            }
            return
        }
        errorMessage = problem
    }

    /// Now on today, or a time that fits the meal on a past day.
    private func logDate(for meal: Meal) -> Date {
        let calendar = model.calendar
        let now = Date.now
        if calendar.isDate(day, inSameDayAs: now) { return now }
        let hour: Int = switch meal {
        case .breakfast: 8
        case .lunch: 12
        case .dinner: 18
        case .snack: 15
        }
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
    }
}

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        QuickAddSheet(day: .now, meal: .lunch)
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        QuickAddSheet(day: .now, meal: .dinner)
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
