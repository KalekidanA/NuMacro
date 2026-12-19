// Sources/Features/Train/SetRow.swift — one set row: pre-filled and tickable now, logged (tap to edit), or upcoming.
import SwiftUI
import UIKit

struct SetRow: View {
    enum State: Equatable {
        case logged(String)
        case active
        case upcoming(String)
    }

    private enum EditingField: Hashable {
        case load, reps
    }

    let number: Int
    let state: State
    let showsLoad: Bool
    let loadUnit: String
    let isTimed: Bool
    @Binding var loadInput: String
    @Binding var repsInput: String
    let onTick: () -> Void
    let onEditLogged: (() -> Void)?
    let onStepLoad: (Int) -> Void
    let onStepReps: (Int) -> Void
    @State private var stepCount = 0
    @State private var editingField: EditingField?
    @FocusState private var focusedField: EditingField?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            switch state {
            case .logged(let summary):
                completedRow(summary)
            case .upcoming(let summary):
                upcomingRow(summary)
            case .active:
                activeRow
            }
        }
        .sensoryFeedback(.selection, trigger: stepCount)
        .motion(state)
        .onChange(of: state) { _, _ in
            editingField = nil
            focusedField = nil
        }
    }

    // MARK: Logged and upcoming

    private func completedRow(_ summary: String) -> some View {
        Group {
            if let onEditLogged {
                Button(action: onEditLogged) {
                    completedContent(summary)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Tap to edit or delete this set."))
            } else {
                completedContent(summary)
            }
        }
    }

    private func completedContent(_ summary: String) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            setLabel
            Spacer(minLength: Theme.Spacing.s)
            Text(summary)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
            Image(systemName: "pencil")
                .scaledFont(size: 12, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
                .accessibilityHidden(true)
            Image(systemName: "checkmark.circle.fill")
                .scaledFont(size: 18, weight: .semibold)
                .foregroundStyle(Theme.accent)
                .bounceSymbol(value: state)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Set \(number), logged, \(summary)"))
    }

    private func upcomingRow(_ summary: String) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            setLabel
            Spacer(minLength: Theme.Spacing.s)
            Text(summary)
                .scaledFont(size: 16, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.trailing)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Set \(number), planned, \(summary)"))
    }

    private var setLabel: some View {
        Text("Set \(number)")
            .scaledFont(size: 14, weight: .semibold)
            .foregroundStyle(Theme.textSecondary)
    }

    // MARK: Active

    private var activeRow: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.s) {
                setLabel
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Spacing.s)
                tickButton
            }
            HStack(spacing: Theme.Spacing.s) {
                if showsLoad {
                    valueButton(value: loadValueText, label: String(localized: "Load"), field: .load)
                    Text("×")
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityHidden(true)
                }
                valueButton(
                    value: repsValueText,
                    label: isTimed ? String(localized: "Seconds") : String(localized: "Reps"),
                    field: .reps
                )
                Spacer(minLength: 0)
            }
            if let editingField {
                stepperPanel(for: editingField)
                    .transition(Motion.transition(reduceMotion: reduceMotion))
            }
        }
        .padding(Theme.Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.track)
        )
    }

    private var tickButton: some View {
        Button {
            editingField = nil
            focusedField = nil
            onTick()
        } label: {
            Image(systemName: "checkmark")
                .scaledFont(size: 18, weight: .heavy)
                .foregroundStyle(Theme.onAccent)
                .frame(width: 48, height: 48)
                .background(Theme.accent, in: Circle())
                .shadow(color: Theme.accent.opacity(0.35), radius: 8, x: 0, y: 4)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Log set \(number)"))
        .accessibilityHint(Text("Saves this set with the values shown."))
    }

    private var loadValueText: String {
        let trimmed = loadInput.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "Load") : "\(trimmed) \(loadUnit)"
    }

    private var repsValueText: String {
        let trimmed = repsInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return isTimed ? String(localized: "Seconds") : String(localized: "Reps") }
        return isTimed ? "\(trimmed) s" : String(localized: "\(trimmed) reps")
    }

    private func valueButton(value: String, label: String, field: EditingField) -> some View {
        let isEditing = editingField == field
        return Button {
            Motion.run(Motion.snappy, reduceMotion: reduceMotion) {
                editingField = isEditing ? nil : field
            }
            focusedField = nil
        } label: {
            Text(value)
                .scaledFont(size: 18, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, Theme.Spacing.m)
                .frame(minWidth: 64, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .stroke(isEditing ? Theme.accent : Theme.surfaceBorder, lineWidth: isEditing ? 2 : 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(label), \(value)"))
        .accessibilityHint(Text("Edits with a stepper."))
    }

    private func stepperPanel(for field: EditingField) -> some View {
        let title: String
        switch field {
        case .load: title = String(localized: "Load (\(loadUnit))")
        case .reps: title = isTimed ? String(localized: "Seconds") : String(localized: "Reps")
        }
        return VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(title)
                .scaledFont(size: 11, weight: .bold)
                .tracking(1.0)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: Theme.Spacing.s) {
                stepButton(systemImage: "minus", label: String(localized: "Decrease \(title.lowercased())")) {
                    step {
                        switch field {
                        case .load: onStepLoad(-1)
                        case .reps: onStepReps(-1)
                        }
                    }
                }
                TextField("", text: binding(for: field))
                    .keyboardType(field == .load ? .decimalPad : .numberPad)
                    .multilineTextAlignment(.center)
                    .scaledFont(size: 24, weight: .bold)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(minWidth: 64, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                            .fill(Theme.track)
                    )
                    .focused($focusedField, equals: field)
                    .accessibilityLabel(Text(title))
                stepButton(systemImage: "plus", label: String(localized: "Increase \(title.lowercased())")) {
                    step {
                        switch field {
                        case .load: onStepLoad(1)
                        case .reps: onStepReps(1)
                        }
                    }
                }
                Spacer(minLength: 0)
                Button("Done") {
                    focusedField = nil
                    Motion.run(Motion.snappy, reduceMotion: reduceMotion) {
                        editingField = nil
                    }
                }
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
            }
        }
        .padding(Theme.Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
        )
    }

    private func binding(for field: EditingField) -> Binding<String> {
        switch field {
        case .load: $loadInput
        case .reps: $repsInput
        }
    }

    private func step(_ action: () -> Void) {
        action()
        stepCount += 1
    }

    private func stepButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .scaledFont(size: 13, weight: .heavy)
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 36, height: 36)
                .background(Theme.surface, in: Circle())
                .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

// MARK: Previews

#Preview("Light") {
    SetRowPreview().preferredColorScheme(.light)
}

#Preview("Dark") {
    SetRowPreview().preferredColorScheme(.dark)
}

private struct SetRowPreview: View {
    @State private var load = "40"
    @State private var reps = "8"

    var body: some View {
        VStack(spacing: Theme.Spacing.s) {
            SetRow(
                number: 1,
                state: .logged("40 kg × 8 reps"),
                showsLoad: true,
                loadUnit: "kg",
                isTimed: false,
                loadInput: $load,
                repsInput: $reps,
                onTick: {},
                onEditLogged: {},
                onStepLoad: { _ in },
                onStepReps: { _ in }
            )
            SetRow(
                number: 2,
                state: .active,
                showsLoad: true,
                loadUnit: "kg",
                isTimed: false,
                loadInput: $load,
                repsInput: $reps,
                onTick: {},
                onEditLogged: nil,
                onStepLoad: { _ in },
                onStepReps: { _ in }
            )
            SetRow(
                number: 3,
                state: .upcoming("40 kg × 8 reps"),
                showsLoad: true,
                loadUnit: "kg",
                isTimed: false,
                loadInput: $load,
                repsInput: $reps,
                onTick: {},
                onEditLogged: nil,
                onStepLoad: { _ in },
                onStepReps: { _ in }
            )
        }
        .padding(Theme.Spacing.m)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous))
        .padding(Theme.Spacing.xl)
        .background(Theme.background)
    }
}
