// Sources/Features/Eat/DescribeMealSheet.swift — describe a meal in words, check the foods found, then log them together.
//
// 1. Objective: log a whole meal from one sentence.
// 2. Most important: the text field, then the foods found with their amounts and calories.
// 3. Primary action: Find foods, which becomes "Log 3 foods" once they are listed.
// 4. Removed: macros per food and favorites; the portion sheet has those.
// 5. Feedback: a reading row while the model works, calories that follow every change, a haptic when logged,
//    and plain errors. Nothing is logged before the user confirms.
import NuMacroKit
import SwiftUI

struct DescribeMealSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: DescribeMealViewModel
    @State private var replacing: DescribeMealViewModel.Row?
    @State private var readTask: Task<Void, Never>?
    @State private var logged = false
    @FocusState private var textFocused: Bool

    init(model: AppModel, day: Date, meal: Meal) {
        _viewModel = State(initialValue: DescribeMealViewModel(model: model, day: day, meal: meal))
    }

    var body: some View {
        @Bindable var vm = viewModel
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                header
                MealChipPicker(meal: $vm.meal)
                textCard
                if viewModel.isReading { readingRow }
                if !viewModel.rows.isEmpty { foodList }
                if let message = viewModel.errorMessage {
                    Text(verbatim: message)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        // Always in reach, also under a long list.
        .safeAreaInset(edge: .bottom) {
            primaryButton
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.s)
                .background(Theme.background)
        }
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .onAppear { textFocused = true }
        .onDisappear { readTask?.cancel() }
        .sheet(item: $replacing) { row in
            FoodPickerSheet(model: viewModel.model, query: row.item.food) { food in
                viewModel.replace(row.id, with: food)
            }
        }
        .sensoryFeedback(.success, trigger: logged)
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                SectionLabel("Log food")
                Text("Describe it")
                    .font(Fonts.display(size: 32, relativeTo: .title))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer(minLength: 0)
            Button("Cancel") { dismiss() }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
                .frame(minWidth: 44, minHeight: 44)
                .buttonStyle(.plain)
        }
    }

    private var textCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            TextField("Two eggs, a slice of toast and a banana", text: $viewModel.text, axis: .vertical)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(3...8)
                .focused($textFocused)
                .padding(Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(DescribeCard())
                .accessibilityLabel(Text("What did you eat?"))
            Text("Type it, or tap the microphone on the keyboard. NuMacro reads it on your phone.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var readingRow: some View {
        HStack(spacing: Theme.Spacing.s) {
            ProgressView()
            Text("Finding your foods...")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.vertical, Theme.Spacing.s)
        .accessibilityElement(children: .combine)
    }

    private var foodList: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack {
                SectionLabel("Check the amounts")
                Spacer(minLength: Theme.Spacing.s)
                Text(verbatim: FoodText.caloriesText(viewModel.totalCalories))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
            }
            ForEach(viewModel.rows) { row in
                DescribedFoodRow(
                    row: row,
                    onChange: { viewModel.setDraft($0, for: row.id) },
                    onReplace: { replacing = row },
                    onRemove: { viewModel.remove(row.id) }
                )
                .modifier(DescribeCard())
            }
        }
    }

    @ViewBuilder private var primaryButton: some View {
        if viewModel.isReadyToLog {
            PrimaryButton(
                viewModel.foodCount == 1 ? "Log 1 food" : "Log \(viewModel.foodCount) foods", systemImage: "checkmark"
            ) {
                guard viewModel.log() else { return }
                logged = true
                dismiss()
            }
        } else {
            PrimaryButton("Find foods", systemImage: "magnifyingglass") {
                textFocused = false
                readTask = Task { await viewModel.read() }
            }
            .disabled(!viewModel.canRead)
            .opacity(viewModel.canRead ? 1 : 0.5)
        }
    }
}

/// The card look shared by the text field and the food rows.
private struct DescribeCard: ViewModifier {
    func body(content: Content) -> some View {
        content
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

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        DescribeMealSheet(model: model, day: .now, meal: .breakfast)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        DescribeMealSheet(model: model, day: .now, meal: .dinner)
            .preferredColorScheme(.dark)
    }
}
