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
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        draft.goal = .maintain
                    } label: {
                        Text("Choose Maintain")
                            .font(.system(size: 15, weight: .semibold))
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
                    Text(draft.pace.detail)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                OnboardingField(
                    label: "Goal weight (optional)",
                    placeholder: "For example 75",
                    text: $draft.targetWeightText,
                    unit: "kg",
                    keyboard: .decimalPad,
                    caption: "Leave blank if you would rather not set one. A goal weight lets your progress chart show the path ahead."
                )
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
