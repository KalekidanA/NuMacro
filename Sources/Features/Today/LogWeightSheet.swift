// Sources/Features/Today/LogWeightSheet.swift — sheet for logging today's weigh-in.
import SwiftUI

struct LogWeightSheet: View {
    @Bindable var viewModel: TodayViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isWeightFocused: Bool
    @State private var savedCount = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                weightField
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton("Log weight", systemImage: "checkmark") {
                Task {
                    if await viewModel.logWeight() {
                        savedCount += 1
                        dismiss()
                    }
                }
            }
            .disabled(viewModel.isSaving)
            .opacity(viewModel.isSaving ? 0.6 : 1)
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.s)
            .background(Theme.background)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .sheetAppearMotion()
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isWeightFocused = false }
                    .scaledFont(size: 15, weight: .semibold)
            }
        }
        .sensoryFeedback(.success, trigger: savedCount)
        .onAppear {
            isWeightFocused = true
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                SectionLabel("Today's weigh-in")
                Text("Log weight")
                    .font(Fonts.display(size: 32, relativeTo: .title))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer(minLength: 0)
            Button("Cancel") {
                dismiss()
            }
            .scaledFont(size: 15, weight: .semibold)
            .foregroundStyle(Theme.textSecondary)
            .frame(minWidth: 44, minHeight: 44)
            .buttonStyle(.plain)
        }
    }

    private var weightField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Weight")
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                TextField(viewModel.units == .metric ? "For example 81.2" : "For example 165", text: $viewModel.weightInput)
                    .keyboardType(.decimalPad)
                    .font(Fonts.display(size: 36, relativeTo: .title))
                    .foregroundStyle(Theme.textPrimary)
                    .focused($isWeightFocused)
                    .accessibilityLabel(Text("Weight in \(viewModel.units.weightUnit)"))
                Text(verbatim: viewModel.units.weightUnit)
                    .scaledFont(size: 15, weight: .semibold)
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

            Text(verbatim: viewModel.entryCaption)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let message = viewModel.errorMessage {
                Text(message)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

@MainActor
private func previewViewModel() -> TodayViewModel? {
    guard let model = PreviewData.model() else { return nil }
    let viewModel = TodayViewModel(model: model)
    viewModel.prepareEntry()
    return viewModel
}

#Preview("Light") {
    if let viewModel = previewViewModel() {
        LogWeightSheet(viewModel: viewModel)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let viewModel = previewViewModel() {
        LogWeightSheet(viewModel: viewModel)
            .preferredColorScheme(.dark)
    }
}
