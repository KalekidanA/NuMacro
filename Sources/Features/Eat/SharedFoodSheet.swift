// Sources/Features/Eat/SharedFoodSheet.swift — confirm a community food from other NuMacro users: log, confirm, fix or report.
//
// 1. Objective: decide whether to log a food whose numbers were added by other NuMacro users.
// 2. Most important: the food's numbers, its source with the confirmation count and the check-the-label line.
// 3. Primary action: Log, which opens the portion sheet. Quiet actions: This matches the label, Fix numbers and Report.
// 4. Removed: search, meal picker (the portion sheet has it) and extra nutrient details beyond one serving.
// 5. Feedback: a quiet line with a haptic after confirming, a quiet thanks after reporting, and calm lines when a vote isn't sent.
import NuMacroKit
import SwiftUI

struct SharedFoodSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let food: Food
    let day: Date
    let meal: Meal
    @State private var sheet: Sheet?
    @State private var afterFix: Food?
    @State private var confirmed = false
    @State private var reported = false
    @State private var sendingVote = false
    @State private var quietFailure: String?
    @State private var confirmSucceeded = false
    @State private var showingReportReasons = false

    private enum Sheet: Identifiable {
        case portion(Food)
        case fixed(Food)
        case fixNumbers

        var id: String {
            switch self {
            case .portion(let food): "portion-\(food.id)"
            case .fixed(let food): "fixed-\(food.id)"
            case .fixNumbers: "fixNumbers"
            }
        }
    }

    private var confirmations: Int {
        if case .community(let count) = food.displaySource { return count }
        return 0
    }

    private var sourceLine: String {
        SharedFoodText.communityDetail(confirmations: confirmations)
    }

    private var serving: Nutrients {
        food.nutrients(for: food.defaultAmount)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                foodCard
                Text(verbatim: SharedFoodText.confirmSentence)
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let quietFailure {
                    Text(verbatim: quietFailure)
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PrimaryButton(LocalizedStringKey(SharedFoodText.logAction), systemImage: "checkmark") {
                    sheet = .portion(food)
                }
                quietActions
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .onAppear {
            confirmed = model.hasVotedSharedFood(food, kind: .confirm)
            reported = model.hasVotedSharedFood(food, kind: .report)
        }
        .sheet(item: $sheet, onDismiss: handleSheetDismiss) { item in
            sheetContent(item)
        }
        .confirmationDialog(
            LocalizedStringKey(SharedFoodText.reportReasonsTitle),
            isPresented: $showingReportReasons,
            titleVisibility: .visible
        ) {
            Button(SharedFoodText.reportWrongNumbers) { report() }
            Button(SharedFoodText.reportWrongFood) { report() }
            Button(SharedFoodText.reportOther) { report() }
            Button(SharedFoodText.cancel, role: .cancel) {}
        }
        .sensoryFeedback(.success, trigger: confirmSucceeded)
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                SectionLabel(LocalizedStringKey(SharedFoodText.communityEyebrow))
                Text(verbatim: SharedFoodText.communityTitle)
                    .font(Fonts.display(size: 32, relativeTo: .title))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer(minLength: 0)
            Button(SharedFoodText.cancel) {
                dismiss()
            }
            .scaledFont(size: 15, weight: .semibold)
            .foregroundStyle(Theme.textSecondary)
            .frame(minWidth: 44, minHeight: 44)
            .buttonStyle(.plain)
        }
    }

    private var foodCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(verbatim: food.name)
                .scaledFont(size: 22, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let brand = food.brand, !brand.isEmpty {
                Text(verbatim: brand)
                    .scaledFont(size: 14, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
            }
            Text(verbatim: sourceLine)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            divider
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Text(verbatim: FoodText.caloriesText(serving.kcal))
                    .font(Fonts.display(size: 32, relativeTo: .title))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                Spacer(minLength: Theme.Spacing.s)
                Text(verbatim: FoodText.amountText(food.defaultAmount))
                    .scaledFont(size: 13, weight: .medium)
                    .foregroundStyle(Theme.textSecondary)
            }
            HStack(spacing: Theme.Spacing.l) {
                macroItem("Protein", value: serving.protein)
                macroItem("Carbs", value: serving.carbs)
                macroItem("Fat", value: serving.fat)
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

    private func macroItem(_ title: LocalizedStringKey, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .scaledFont(size: 12, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
            Text(verbatim: "\(FoodText.grams(value)) g")
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var quietActions: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            if confirmed {
                noteRow(SharedFoodText.confirmThanks, color: Theme.positive)
            } else {
                quietAction(SharedFoodText.matchesLabel, systemImage: "checkmark.seal") {
                    confirm()
                }
            }
            quietAction(SharedFoodText.fixNumbers, systemImage: "pencil") {
                sheet = .fixNumbers
            }
            if reported {
                noteRow(SharedFoodText.reportThanks, color: Theme.textSecondary)
            } else {
                quietAction(SharedFoodText.report, systemImage: "flag") {
                    showingReportReasons = true
                }
            }
        }
        .disabled(sendingVote)
    }

    private func noteRow(_ text: String, color: Color) -> some View {
        Text(verbatim: text)
            .scaledFont(size: 14, weight: .semibold)
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
    }

    private func quietAction(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: systemImage)
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 48)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.track)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    // MARK: Actions

    private func confirm() {
        guard !confirmed, !sendingVote else { return }
        sendingVote = true
        quietFailure = nil
        Task {
            let sent = await model.confirmSharedFood(food)
            sendingVote = false
            if sent {
                confirmed = true
                confirmSucceeded.toggle()
            } else {
                quietFailure = SharedFoodText.voteNotSent
            }
        }
    }

    private func report() {
        guard !reported, !sendingVote else { return }
        sendingVote = true
        quietFailure = nil
        Task {
            let sent = await model.reportSharedFood(food)
            sendingVote = false
            if sent {
                reported = true
            } else {
                quietFailure = SharedFoodText.voteNotSent
            }
        }
    }

    // MARK: Sheets

    private func handleSheetDismiss() {
        guard let fixed = afterFix else { return }
        afterFix = nil
        sheet = .fixed(fixed)
    }

    @ViewBuilder private func sheetContent(_ item: Sheet) -> some View {
        switch item {
        case .portion(let target):
            PortionSheet(
                food: target, day: day, meal: meal,
                sourceDetailOverride: sourceLine,
                onSaved: { dismiss() }
            )
            .environment(model)
        case .fixed(let target):
            PortionSheet(
                food: target, day: day, meal: meal,
                onSaved: { dismiss() }
            )
            .environment(model)
        case .fixNumbers:
            CustomFoodSheet(
                day: day, meal: meal, prefill: draft(for: food),
                foodID: food.id, notice: SharedFoodText.fixNumbersNotice
            ) { saved in
                afterFix = saved
                sheet = nil
            }
            .environment(model)
        }
    }

    private func draft(for food: Food) -> FoodDraft {
        FoodDraft(
            id: food.id,
            name: food.name,
            brand: food.brand,
            caloriesPer100g: food.per100g.kcal,
            proteinPer100g: food.per100g.protein,
            carbsPer100g: food.per100g.carbs,
            fatPer100g: food.per100g.fat,
            servingGrams: food.portions.first?.grams ?? 100,
            isLiquid: food.isLiquid,
            allergens: food.allergens
        )
    }
}

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        SharedFoodSheet(food: previewSharedFood, day: .now, meal: .lunch)
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        SharedFoodSheet(food: previewSharedFood, day: .now, meal: .dinner)
            .environment(model)
            .preferredColorScheme(.dark)
    }
}

private let previewSharedFood = Food(
    id: "barcode:0012000161155",
    name: "Oat bar",
    brand: "Oats Co",
    per100g: Nutrients(kcal: 250, protein: 10, carbs: 30, fat: 12),
    portions: [FoodPortion(label: "1 bar", grams: 40)],
    source: .community(confirmations: 4)
)
