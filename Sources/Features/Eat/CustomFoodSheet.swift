// Sources/Features/Eat/CustomFoodSheet.swift — create a custom food from a label: name, serving size and macros.
//
// 1. Objective: add a food that isn't in the database so it can be logged with any amount.
// 2. Most important: name, serving size and calories per serving.
// 3. Primary action: Save food, which stores it per 100 g and opens its portion sheet.
// 4. Removed: barcode and label scanning (P23), allergens and other details; typing the label is enough now.
// 5. Feedback: plain field errors, a haptic on save, and the portion sheet opens right after.
import NuMacroKit
import SwiftUI

struct CustomFoodSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let day: Date
    let meal: Meal
    let onSaved: (Food) -> Void
    @State private var draft = CustomFoodDraft()
    @State private var errorMessage: String?
    @State private var saveSucceeded = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case name, serving, calories, protein, carbs, fat
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                nameField
                servingField
                calorieField
                macroFields
                if let message = errorMessage {
                    Text(verbatim: message)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PrimaryButton("Save food", systemImage: "checkmark", action: save)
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
            focusedField = .name
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                SectionLabel("Custom food")
                Text("New food")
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

    private var nameField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Name")
            TextField("For example Homemade granola", text: $draft.name)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .focused($focusedField, equals: .name)
                .submitLabel(.next)
                .onSubmit { focusedField = .serving }
                .padding(.horizontal, Theme.Spacing.l)
                .frame(minHeight: 52)
                .background(cardBackground)
                .accessibilityLabel(Text("Name"))
        }
    }

    private var servingField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Serving size")
            HStack(spacing: Theme.Spacing.s) {
                TextField("For example 30", text: $draft.servingGrams)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .focused($focusedField, equals: .serving)
                    .accessibilityLabel(Text("Serving size in grams"))
                Text(verbatim: "g")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 52)
            .background(cardBackground)
            Text("The weight of one serving. We save it per 100 g so any amount works.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var calorieField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Calories per serving")
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                TextField("For example 120", text: $draft.calories)
                    .keyboardType(.decimalPad)
                    .font(Fonts.display(size: 32, relativeTo: .title))
                    .foregroundStyle(Theme.textPrimary)
                    .focused($focusedField, equals: .calories)
                    .accessibilityLabel(Text("Calories per serving"))
                Text(verbatim: "kcal")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 60)
            .background(cardBackground)
        }
    }

    private var macroFields: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Macros per serving")
            VStack(spacing: 0) {
                macroRow("Protein", text: $draft.protein, field: .protein)
                divider
                macroRow("Carbs", text: $draft.carbs, field: .carbs)
                divider
                macroRow("Fat", text: $draft.fat, field: .fat)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .background(cardBackground)
        }
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
            .fill(Theme.surface)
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

    // MARK: Saving

    private func save() {
        guard let problem = draft.problem else {
            guard let food = draft.makeFood() else { return }
            do {
                try model.saveFood(food)
                saveSucceeded = true
                onSaved(food)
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
        CustomFoodSheet(day: .now, meal: .lunch) { _ in }
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        CustomFoodSheet(day: .now, meal: .dinner) { _ in }
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
