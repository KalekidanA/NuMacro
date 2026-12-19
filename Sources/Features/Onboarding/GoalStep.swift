// Sources/Features/Onboarding/GoalStep.swift — onboarding step 1: main goal, pace and optional goal weight.
import NuMacroKit
import SwiftUI

extension Goal {
    var title: String {
        switch self {
        case .loseFat: String(localized: "Lose fat")
        case .buildMuscle: String(localized: "Build muscle")
        case .recomp: String(localized: "Recomp")
        case .maintain: String(localized: "Maintain")
        case .strength: String(localized: "Get stronger")
        }
    }

    var detail: String {
        switch self {
        case .loseFat: String(localized: "Drop body fat while keeping muscle.")
        case .buildMuscle: String(localized: "Add size and strength with a small food surplus.")
        case .recomp: String(localized: "Swap fat for muscle around the same weight.")
        case .maintain: String(localized: "Hold your current weight and eat steady.")
        case .strength: String(localized: "Train for strength with steady fuel.")
        }
    }
}

extension Pace {
    var title: String {
        switch self {
        case .slower: String(localized: "Slower")
        case .standard: String(localized: "Standard")
        case .faster: String(localized: "Faster")
        }
    }

    var detail: String {
        switch self {
        case .slower: String(localized: "Gentle and easy to keep.")
        case .standard: String(localized: "The recommended pace for most people.")
        case .faster: String(localized: "The quickest safe pace. Harder to keep.")
        }
    }
}

extension UnitSystem {
    /// Order in the units control.
    static let choices: [UnitSystem] = [.imperial, .metric]

    var title: String {
        switch self {
        case .imperial: String(localized: "lb, ft/in")
        case .metric: String(localized: "kg, cm")
        }
    }

    /// A stored weight with its unit, for example "176.4 lb". `trimmed` drops a trailing ".0".
    func weightText(kg: Double, trimmed: Bool = false) -> String {
        let value = UnitConverter.displayWeight(kg: kg, in: self)
        let number = trimmed
            ? value.formatted(.number.precision(.fractionLength(0...1)))
            : value.formatted(.number.precision(.fractionLength(1)))
        return "\(number) \(weightUnit)"
    }
}

/// The units choice, shared by onboarding and Settings.
struct UnitsPicker: View {
    @Binding var selection: UnitSystem

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Units")
            Picker("Units", selection: $selection) {
                ForEach(UnitSystem.choices, id: \.self) { units in
                    Text(units.title).tag(units)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel(Text("Units"))
            .sensoryFeedback(.selection, trigger: selection)
        }
    }
}

extension Binding where Value == OnboardingDraft {
    /// Units choice that also converts the numbers already typed.
    @MainActor var units: Binding<UnitSystem> {
        Binding<UnitSystem>(
            get: { wrappedValue.unitSystem },
            set: { wrappedValue.setUnitSystem($0) }
        )
    }
}

struct GoalStep: View {
    @Binding var draft: OnboardingDraft

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            OnboardingStepHeader(
                title: "What is your goal?",
                subtitle: "Pick the one that fits where you are now. You can change it later."
            )

            WhyWeAsk("Your goal sets your daily calorie change and how fast your plan moves.")

            VStack(spacing: Theme.Spacing.m) {
                ForEach(Goal.allCases, id: \.self) { goal in
                    OnboardingChoice(
                        title: LocalizedStringKey(goal.title),
                        detail: LocalizedStringKey(goal.detail),
                        isSelected: draft.goal == goal
                    ) {
                        select(goal)
                    }
                }
            }

            if draft.isLoseFatBlocked {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    Text("Your current weight is already in a healthy range for your height, so losing fat isn't a safe goal here. Maintain may suit you better.")
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        draft.goal = .maintain
                    } label: {
                        Text("Choose Maintain")
                            .scaledFont(size: 15, weight: .semibold)
                            .foregroundStyle(Theme.accentText)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .stroke(Theme.accent, lineWidth: 1.5)
                )
            }

            if let goal = draft.goal, goal.direction != 0 {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    SectionLabel("Pace")
                    Picker("Pace", selection: $draft.pace) {
                        ForEach(Pace.allCases, id: \.self) { pace in
                            Text(pace.title).tag(pace)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel(Text("Pace"))
                    .sensoryFeedback(.selection, trigger: draft.pace)
                    Text(draft.pace.detail)
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                UnitsPicker(selection: $draft.units)

                OnboardingField(
                    label: "Goal weight (optional)",
                    placeholder: draft.unitSystem == .metric ? "For example 75" : "For example 165",
                    text: $draft.targetWeightText,
                    unit: draft.unitSystem.weightUnit,
                    keyboard: .decimalPad,
                    caption: "Leave blank if you would rather not set one. A goal weight lets your progress chart show the path ahead."
                )
            }

            if draft.goal != nil {
                eventSection
            }
        }
    }

    private var eventSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Event")
            Toggle(isOn: $draft.hasEvent) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(verbatim: EventText.addEventTitle)
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Text(verbatim: EventText.addEventDetail)
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Theme.accent)
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )

            if draft.hasEvent {
                OnboardingField(
                    label: "Event name (optional)",
                    placeholder: "For example Sam's wedding",
                    text: $draft.eventName,
                    autocapitalization: .words
                )
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    SectionLabel("Event date")
                    DatePicker(selection: $draft.eventDate, displayedComponents: .date) {
                        Text(verbatim: EventText.eventDateLabel)
                    }
                    .datePickerStyle(.compact)
                    .tint(Theme.accent)
                    .scaledFont(size: 17, weight: .regular)
                    .foregroundStyle(Theme.textPrimary)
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
                    Text(verbatim: EventText.dateCaption)
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let problem = draft.eventProblem() {
                        Text(verbatim: problem)
                            .scaledFont(size: 13, weight: .medium)
                            .foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func select(_ goal: Goal) {
        draft.goal = goal
        if goal.direction == 0 {
            draft.targetWeightText = ""
        }
    }
}

#Preview("Light") {
    @Previewable @State var draft = OnboardingDraft()
    ScrollView {
        GoalStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    @Previewable @State var draft = OnboardingDraft(goal: .loseFat)
    ScrollView {
        GoalStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
