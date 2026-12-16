// Sources/Features/Onboarding/LimitsStep.swift — onboarding step 5: injuries and doctor limits the plan must respect.
import NuMacroKit
import SwiftUI

extension Injury {
    var title: String {
        switch self {
        case .shoulder: String(localized: "Shoulder")
        case .elbow: String(localized: "Elbow")
        case .wrist: String(localized: "Wrist")
        case .neck: String(localized: "Neck")
        case .lowerBack: String(localized: "Lower back")
        case .hip: String(localized: "Hip")
        case .knee: String(localized: "Knee")
        case .ankle: String(localized: "Ankle")
        }
    }
}

struct LimitsStep: View {
    @Binding var draft: OnboardingDraft

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            OnboardingStepHeader(
                title: "Limits",
                subtitle: "Tell us about injuries and any limits from your doctor. We plan around them."
            )

            WhyWeAsk("Your workouts avoid movements that could hurt an injured area. Limits from your doctor always win over our estimates.")

            injurySection
            doctorSection
        }
    }

    private var injurySection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Injuries or areas to protect")
            PillFlowLayout(spacing: Theme.Spacing.s) {
                ForEach(Injury.allCases, id: \.self) { injury in
                    SelectablePill(title: LocalizedStringKey(injury.title), isSelected: draft.injuries.contains(injury)) {
                        toggle(injury)
                    }
                }
            }
            Text("Pick every area that applies. Leave it blank if none.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var doctorSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            SectionLabel("Doctor guidance (optional)")
            Text("Only fill this in if your doctor gave you specific limits. You can add or change them later in Settings.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            OnboardingField(
                label: "Calorie minimum (optional)",
                placeholder: "For example 1500",
                text: $draft.doctorMinCaloriesText,
                unit: "kcal",
                keyboard: .numberPad
            )

            OnboardingField(
                label: "Calorie maximum (optional)",
                placeholder: "For example 2200",
                text: $draft.doctorMaxCaloriesText,
                unit: "kcal",
                keyboard: .numberPad
            )

            OnboardingField(
                label: "Sodium limit (optional)",
                placeholder: "For example 2000",
                text: $draft.doctorSodiumText,
                unit: "mg",
                keyboard: .numberPad
            )

            OnboardingField(
                label: "Session length limit (optional)",
                placeholder: "For example 45",
                text: $draft.doctorMaxSessionText,
                unit: "min",
                keyboard: .numberPad
            )

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Toggle(isOn: $draft.doctorLimits.avoidHighImpact) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Avoid high-impact exercise")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text("Jumps, running and other hard landings.")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(Theme.accent)
                .frame(minHeight: 44)

                Divider()
                    .background(Theme.surfaceBorder)

                Toggle(isOn: $draft.doctorLimits.avoidHeavyLifting) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Avoid heavy lifting")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text("Keep weights light and reps higher.")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(Theme.accent)
                .frame(minHeight: 44)
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )

            OnboardingField(
                label: "Notes from your doctor (optional)",
                placeholder: "For example, no overhead pressing",
                text: $draft.doctorLimits.notes,
                autocapitalization: .sentences
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func toggle(_ injury: Injury) {
        if draft.injuries.contains(injury) {
            draft.injuries.remove(injury)
        } else {
            draft.injuries.insert(injury)
        }
    }
}

#Preview("Light") {
    @Previewable @State var draft = OnboardingDraft(injuries: [.shoulder, .knee])
    ScrollView {
        LimitsStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    @Previewable @State var draft = OnboardingDraft()
    ScrollView {
        LimitsStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
