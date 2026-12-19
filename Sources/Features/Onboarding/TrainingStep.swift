// Sources/Features/Onboarding/TrainingStep.swift — onboarding step 4: experience, schedule, equipment and daily activity.
import NuMacroKit
import SwiftUI

extension Experience {
    var title: String {
        switch self {
        case .beginner: String(localized: "New to training")
        case .returning: String(localized: "Coming back")
        case .experienced: String(localized: "Experienced")
        }
    }

    var detail: String {
        switch self {
        case .beginner: String(localized: "Less than 6 months of steady lifting.")
        case .returning: String(localized: "Trained before, back after a break.")
        case .experienced: String(localized: "A year or more of consistent training.")
        }
    }
}

extension Equipment {
    var title: String {
        switch self {
        case .fullGym: String(localized: "Full gym")
        case .homeDumbbells: String(localized: "Home dumbbells")
        case .bodyweight: String(localized: "Bodyweight only")
        }
    }

    var detail: String {
        switch self {
        case .fullGym: String(localized: "Barbells, machines, dumbbells and cables.")
        case .homeDumbbells: String(localized: "Dumbbells or bands at home.")
        case .bodyweight: String(localized: "No equipment needed.")
        }
    }
}

extension Lifestyle {
    var title: String {
        switch self {
        case .sedentary: String(localized: "Mostly seated")
        case .light: String(localized: "Lightly active")
        case .moderate: String(localized: "Moderately active")
        case .active: String(localized: "Very active")
        }
    }

    var detail: String {
        switch self {
        case .sedentary: String(localized: "Desk job and little walking.")
        case .light: String(localized: "Some walking most days.")
        case .moderate: String(localized: "On your feet a lot.")
        case .active: String(localized: "Physical job or long walks daily.")
        }
    }
}

struct TrainingStep: View {
    @Binding var draft: OnboardingDraft

    private let sessionOptions = [30, 45, 60, 75, 90]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            OnboardingStepHeader(
                title: "Training",
                subtitle: "Tell us how you train now. Your plan follows your schedule."
            )

            WhyWeAsk("Your split, exercise picks and daily calorie burn start from this. You can change it in Settings.")

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                SectionLabel("Experience")
                VStack(spacing: Theme.Spacing.m) {
                    ForEach(Experience.allCases, id: \.self) { experience in
                        OnboardingChoice(
                            title: LocalizedStringKey(experience.title),
                            detail: LocalizedStringKey(experience.detail),
                            isSelected: draft.experience == experience
                        ) {
                            draft.experience = experience
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                SectionLabel("Training days per week")
                HStack {
                    Text("\(draft.trainingDaysPerWeek) \(draft.trainingDaysPerWeek == 1 ? "day" : "days")")
                        .font(Fonts.display(size: 28, relativeTo: .title))
                        .foregroundStyle(Theme.textPrimary)
                        .contentTransition(.numericText())
                        .motion(draft.trainingDaysPerWeek)
                    Spacer(minLength: Theme.Spacing.m)
                    Stepper("Training days per week", value: $draft.trainingDaysPerWeek, in: 1...7)
                        .labelsHidden()
                        .tint(Theme.accent)
                        .accessibilityLabel(Text("Training days per week"))
                        .sensoryFeedback(.selection, trigger: draft.trainingDaysPerWeek)
                }
                .padding(Theme.Spacing.l)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .stroke(Theme.surfaceBorder, lineWidth: 1)
                )
                Text("Pick the number of gym days you can keep most weeks.")
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                SectionLabel("Session length")
                Picker("Session length", selection: $draft.sessionMinutes) {
                    ForEach(sessionOptions, id: \.self) { minutes in
                        Text("\(minutes) min").tag(minutes)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel(Text("Session length"))
                .sensoryFeedback(.selection, trigger: draft.sessionMinutes)
                Text("Minutes per session, including warm-up.")
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                SectionLabel("Equipment")
                VStack(spacing: Theme.Spacing.m) {
                    ForEach(Equipment.allCases, id: \.self) { equipment in
                        OnboardingChoice(
                            title: LocalizedStringKey(equipment.title),
                            detail: LocalizedStringKey(equipment.detail),
                            isSelected: draft.equipment == equipment
                        ) {
                            draft.equipment = equipment
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                SectionLabel("Your day outside the gym")
                VStack(spacing: Theme.Spacing.m) {
                    ForEach(Lifestyle.allCases, id: \.self) { lifestyle in
                        OnboardingChoice(
                            title: LocalizedStringKey(lifestyle.title),
                            detail: LocalizedStringKey(lifestyle.detail),
                            isSelected: draft.lifestyle == lifestyle
                        ) {
                            draft.lifestyle = lifestyle
                        }
                    }
                }
            }
        }
    }
}

#Preview("Light") {
    @Previewable @State var draft = OnboardingDraft(goal: .buildMuscle)
    ScrollView {
        TrainingStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    @Previewable @State var draft = OnboardingDraft(goal: .loseFat)
    ScrollView {
        TrainingStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
