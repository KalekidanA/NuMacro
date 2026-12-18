// Sources/Features/Onboarding/AboutYouStep.swift — onboarding step 2: the body basics that set starting calories.
import NuMacroKit
import SwiftUI

extension Sex {
    var title: String {
        switch self {
        case .male: String(localized: "Male")
        case .female: String(localized: "Female")
        }
    }
}

struct AboutYouStep: View {
    @Binding var draft: OnboardingDraft
    /// False in Settings, where weight comes from the weigh-in log instead of this field.
    var showsWeight = true

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            OnboardingStepHeader(
                title: "About you",
                subtitle: "A few basics so your starting numbers are right."
            )

            WhyWeAsk("Your age, sex, height and weight set your starting calories. Everything stays on your phone.")

            UnitsPicker(selection: $draft.units)

            OnboardingField(
                label: "Name (optional)",
                placeholder: "What should we call you?",
                text: $draft.name,
                autocapitalization: .words
            )

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                SectionLabel("Sex")
                HStack(spacing: Theme.Spacing.m) {
                    ForEach(Sex.allCases, id: \.self) { sex in
                        OnboardingChoice(
                            title: LocalizedStringKey(sex.title),
                            isSelected: draft.sex == sex
                        ) {
                            draft.sex = sex
                        }
                    }
                }
            }

            birthDateField

            heightField

            if showsWeight {
                OnboardingField(
                    label: "Current weight",
                    placeholder: draft.unitSystem == .metric ? "For example 75.5" : "For example 165",
                    text: $draft.weightText,
                    unit: draft.unitSystem.weightUnit,
                    keyboard: .decimalPad,
                    caption: "Use your weight from this morning if you can. A smart scale can fill this in on the next step."
                )
            } else {
                Text("Your weight comes from your weigh-ins. Log a new one on Today.")
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            OnboardingField(
                label: "Body fat % (optional)",
                placeholder: "For example 22",
                text: bodyFatBinding,
                unit: "%",
                keyboard: .decimalPad,
                caption: "A recent scan or smart scale reading is best. A typed number is saved as your own estimate."
            )

            Text("Not sure about a number? Leave it blank. Apple Health can fill it in next.")
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var heightField: some View {
        switch draft.unitSystem {
        case .metric:
            OnboardingField(
                label: "Height",
                placeholder: "For example 175",
                text: $draft.heightText,
                unit: "cm",
                keyboard: .decimalPad
            )
        case .imperial:
            HStack(alignment: .bottom, spacing: Theme.Spacing.m) {
                OnboardingField(
                    label: "Height, feet",
                    placeholder: "5",
                    text: $draft.heightFeetText,
                    unit: "ft",
                    keyboard: .numberPad
                )
                OnboardingField(
                    label: "Height, inches",
                    placeholder: "9",
                    text: $draft.heightInchesText,
                    unit: "in",
                    keyboard: .numberPad
                )
            }
        }
    }

    @ViewBuilder private var birthDateField: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Birth date")
            if let birthDate = draft.birthDate {
                DatePicker(
                    "Birth date",
                    selection: Binding(
                        get: { birthDate },
                        set: { draft.birthDate = $0 }
                    ),
                    in: ...Date.now,
                    displayedComponents: .date
                )
                .labelsHidden()
                .datePickerStyle(.compact)
                .accessibilityLabel(Text("Birth date"))
                .padding(.horizontal, Theme.Spacing.l)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .stroke(Theme.surfaceBorder, lineWidth: 1)
                )
            } else {
                Button {
                    draft.birthDate = draft.defaultBirthDate
                } label: {
                    HStack(spacing: Theme.Spacing.s) {
                        Image(systemName: "calendar")
                            .scaledFont(size: 16, weight: .semibold)
                            .foregroundStyle(Theme.accentText)
                            .accessibilityHidden(true)
                        Text("Add birth date")
                            .scaledFont(size: 16, weight: .semibold)
                            .foregroundStyle(Theme.textPrimary)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .scaledFont(size: 13, weight: .semibold)
                            .foregroundStyle(Theme.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, Theme.Spacing.l)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                            .fill(Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                            .stroke(Theme.surfaceBorder, lineWidth: 1)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var bodyFatBinding: Binding<String> {
        Binding(
            get: { draft.bodyFatText },
            set: { draft.setBodyFatText($0) }
        )
    }
}

#Preview("Light") {
    @Previewable @State var draft = OnboardingDraft(
        sex: .male,
        birthDate: .now,
        heightText: "178",
        weightText: "81",
        unitSystem: .metric
    )
    ScrollView {
        AboutYouStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    @Previewable @State var draft = OnboardingDraft(unitSystem: .imperial)
    ScrollView {
        AboutYouStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
