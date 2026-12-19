// Sources/Features/Train/SetRow.swift — one set row: logged with a checkmark, upcoming, or editable now.
import SwiftUI
import UIKit

struct SetRow: View {
    enum State: Equatable {
        case logged(String)
        case active
        case upcoming(String)
    }

    let number: Int
    let state: State
    let showsLoad: Bool
    let loadUnit: String
    let isTimed: Bool
    @Binding var loadInput: String
    @Binding var repsInput: String
    let onStepLoad: (Int) -> Void
    let onStepReps: (Int) -> Void
    @State private var stepCount = 0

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
    }

    // MARK: Logged and upcoming

    private func completedRow(_ summary: String) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            setLabel
            Spacer(minLength: Theme.Spacing.s)
            Text(summary)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
            Image(systemName: "checkmark.circle.fill")
                .scaledFont(size: 18, weight: .semibold)
                .foregroundStyle(Theme.accent)
                .bounceSymbol(value: state)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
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
            HStack {
                setLabel
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
            }
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                if showsLoad {
                    stepperField(
                        title: String(localized: "Load (\(loadUnit))"),
                        text: $loadInput,
                        keyboard: .decimalPad,
                        singleLabel: String(localized: "load"),
                        decrement: { step { onStepLoad(-1) } },
                        increment: { step { onStepLoad(1) } }
                    )
                }
                stepperField(
                    title: isTimed ? String(localized: "Seconds") : String(localized: "Reps"),
                    text: $repsInput,
                    keyboard: .numberPad,
                    singleLabel: isTimed ? String(localized: "seconds") : String(localized: "reps"),
                    decrement: { step { onStepReps(-1) } },
                    increment: { step { onStepReps(1) } }
                )
            }
        }
        .padding(Theme.Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.track)
        )
    }

    private func stepperField(
        title: String,
        text: Binding<String>,
        keyboard: UIKeyboardType,
        singleLabel: String,
        decrement: @escaping () -> Void,
        increment: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(title)
                .scaledFont(size: 11, weight: .bold)
                .tracking(1.0)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: Theme.Spacing.xs) {
                stepButton(systemImage: "minus", label: String(localized: "Decrease \(singleLabel)"), action: decrement)
                TextField("", text: text)
                    .keyboardType(keyboard)
                    .multilineTextAlignment(.center)
                    .scaledFont(size: 20, weight: .bold)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(minWidth: 44)
                    .accessibilityLabel(Text(title))
                stepButton(systemImage: "plus", label: String(localized: "Increase \(singleLabel)"), action: increment)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
