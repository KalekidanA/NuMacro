// Sources/Features/Train/LoggedSetEditor.swift — edit or delete one logged set with steppers.
//
// 1. Objective: fix a typo in a logged set or remove it.
// 2. Most important: the load and reps of this set, with clear minus and plus steps.
// 3. Primary action: Save set. Delete set sits below as a quiet action.
// 4. Removed: other sets; the logger stays behind and shows the Undo row after a delete.
// 5. Feedback: selection haptics on each step, the numbers update in place, and saving closes the sheet.
import NuMacroKit
import SwiftUI
import UIKit

struct LoggedSetEditor: View {
    let viewModel: WorkoutViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving = false
    @State private var stepCount = 0

    init(viewModel: WorkoutViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        @Bindable var vm = viewModel
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    Text("Set \((viewModel.editingSetIndex ?? 0) + 1)")
                        .font(Fonts.display(size: 32, relativeTo: .title))
                        .textCase(.uppercase)
                        .foregroundStyle(Theme.textPrimary)
                    if viewModel.showsLoad {
                        stepperField(
                            title: String(localized: "Load (\(viewModel.units.weightUnit))"),
                            text: $vm.editLoadInput,
                            keyboard: .decimalPad,
                            singleLabel: String(localized: "load"),
                            decrement: { step { viewModel.adjustEditLoad(by: -1) } },
                            increment: { step { viewModel.adjustEditLoad(by: 1) } }
                        )
                    }
                    stepperField(
                        title: viewModel.isTimed ? String(localized: "Seconds") : String(localized: "Reps"),
                        text: $vm.editRepsInput,
                        keyboard: .numberPad,
                        singleLabel: viewModel.isTimed ? String(localized: "seconds") : String(localized: "reps"),
                        decrement: { step { viewModel.adjustEditReps(by: -1) } },
                        increment: { step { viewModel.adjustEditReps(by: 1) } }
                    )
                    if let message = viewModel.errorMessage {
                        Text(message)
                            .scaledFont(size: 14, weight: .medium)
                            .foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        PrimaryButton("Save set", systemImage: "checkmark") {
                            save()
                        }
                        .disabled(isSaving)
                        .opacity(isSaving ? 0.6 : 1)
                        deleteButton
                    }
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("Edit set"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        viewModel.cancelEditingLoggedSet()
                        dismiss()
                    }
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .sheetStyle()
        .sensoryFeedback(.selection, trigger: stepCount)
    }

    private var deleteButton: some View {
        Button {
            if viewModel.deleteEditingSet() {
                dismiss()
            }
        } label: {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "trash")
                    .scaledFont(size: 15, weight: .semibold)
                    .accessibilityHidden(true)
                Text("Delete set")
                    .scaledFont(size: 15, weight: .semibold)
            }
            .foregroundStyle(Theme.accentText)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func stepperField(
        title: String,
        text: Binding<String>,
        keyboard: UIKeyboardType,
        singleLabel: String,
        decrement: @escaping () -> Void,
        increment: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(title)
                .scaledFont(size: 11, weight: .bold)
                .tracking(1.0)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: Theme.Spacing.s) {
                stepButton(systemImage: "minus", label: String(localized: "Decrease \(singleLabel)"), action: decrement)
                TextField("", text: text)
                    .keyboardType(keyboard)
                    .multilineTextAlignment(.center)
                    .scaledFont(size: 24, weight: .bold)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                            .fill(Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                            .stroke(Theme.surfaceBorder, lineWidth: 1)
                    )
                    .accessibilityLabel(Text(title))
                stepButton(systemImage: "plus", label: String(localized: "Increase \(singleLabel)"), action: increment)
            }
        }
    }

    private func step(_ action: () -> Void) {
        action()
        stepCount += 1
    }

    private func stepButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .scaledFont(size: 15, weight: .heavy)
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 44, height: 44)
                .background(Theme.track, in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        if viewModel.saveEditedSet() {
            dismiss()
        }
        isSaving = false
    }
}
