// Sources/Features/Onboarding/HealthStep.swift — onboarding step 3: connect Apple Health and fill empty answers.
import NuMacroKit
import SwiftUI

struct HealthStep: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: OnboardingDraft

    @State private var isConnecting = false
    @State private var filledCount: Int?
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            OnboardingStepHeader(
                title: "Health and your scale",
                subtitle: "Pull in what Apple Health already knows. You can skip this and enter numbers by hand."
            )

            WhyWeAsk("Apple Health fills empty answers from your scale and reports, so you do not type the same numbers twice.")

            healthStatusCard

            scaleTip

            bodyDataCard
        }
        .task {
            guard model.healthStatus == .connected else { return }
            await loadSnapshot()
        }
    }

    // MARK: Cards

    @ViewBuilder private var healthStatusCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            switch model.healthStatus {
            case .unavailable:
                HStack(alignment: .top, spacing: Theme.Spacing.m) {
                    Image(systemName: "heart.slash")
                        .scaledFont(size: 20, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Apple Health is not available on this device.")
                            .scaledFont(size: 16, weight: .semibold)
                            .foregroundStyle(Theme.textPrimary)
                        Text("You can enter your numbers by hand on the previous step.")
                            .scaledFont(size: 13, weight: .regular)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            case .notConnected:
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    Text("NuMacro reads your weight, body fat, height, sex and birth date. Weigh-ins you log and workouts you finish here are saved to Apple Health too.")
                        .scaledFont(size: 14, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let errorMessage {
                        Text(errorMessage)
                            .scaledFont(size: 14, weight: .medium)
                            .foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    SecondaryButton(
                        title: "Connect Apple Health",
                        systemImage: "heart.fill",
                        isLoading: isConnecting,
                        action: connect
                    )
                }
            case .connected:
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    HStack(spacing: Theme.Spacing.s) {
                        Image(systemName: "checkmark.circle.fill")
                            .scaledFont(size: 20, weight: .semibold)
                            .foregroundStyle(Theme.positive)
                            .bounceSymbol(value: true)
                            .accessibilityHidden(true)
                        Text("Apple Health is connected")
                            .scaledFont(size: 16, weight: .semibold)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    Text("Your scale weigh-ins sync on their own.")
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                    if let filledCount, filledCount > 0 {
                        Text("Filled in \(filledCount) \(filledCount == 1 ? "answer" : "answers") from Apple Health.")
                            .scaledFont(size: 14, weight: .medium)
                            .foregroundStyle(Theme.positive)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 8, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    private var scaleTip: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                Image(systemName: "scalemass")
                    .scaledFont(size: 20, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text("Don't have a smart scale? An affordable one like RENPHO syncs your weight to Apple Health.")
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Any scale that writes to Apple Health works. You can also type weigh-ins here.")
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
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
    }

    private var bodyDataCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Your body data")
            BodyDataRow(label: "Sex", value: draft.sex?.title)
            BodyDataRow(label: "Birth date", value: birthDateText)
            BodyDataRow(label: "Height", value: heightText)
            BodyDataRow(label: "Current weight", value: weightText)
            BodyDataRow(label: "Body fat", value: bodyFatText, detail: bodyFatDetail)
            Text("Missing something? Go back to add it by hand.")
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 8, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    // MARK: Values

    private var birthDateText: String? {
        draft.birthDate?.formatted(date: .abbreviated, time: .omitted)
    }

    private var heightText: String? {
        guard let cm = draft.heightCm, (100...250).contains(cm) else { return nil }
        return UnitConverter.displayHeight(cm: cm, in: draft.unitSystem)
    }

    private var weightText: String? {
        guard let kg = draft.weightKg, (20...400).contains(kg) else { return nil }
        return draft.unitSystem.weightText(kg: kg, trimmed: true)
    }

    private var bodyFatText: String? {
        guard let percent = draft.bodyFatPercent, (3...60).contains(percent) else { return nil }
        return "\(OnboardingDraft.text(for: percent)) %"
    }

    private var bodyFatDetail: String? {
        guard bodyFatText != nil else { return nil }
        return draft.bodyFatSource == .smartScale
            ? String(localized: "From Apple Health")
            : String(localized: "Your own estimate")
    }

    // MARK: Actions

    private func connect() {
        isConnecting = true
        errorMessage = nil
        Task {
            do {
                try await model.connectHealth()
                await loadSnapshot()
            } catch {
                errorMessage = String(localized: "Apple Health didn't connect. You can try again, or continue without it.")
            }
            isConnecting = false
        }
    }

    private func loadSnapshot() async {
        let snapshot = await model.health.snapshot()
        let filled = draft.prefill(from: snapshot)
        if filled > 0 {
            filledCount = filled
        }
    }
}

private struct BodyDataRow: View {
    let label: LocalizedStringKey
    let value: String?
    var detail: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Text(label)
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Spacing.s)
            VStack(alignment: .trailing, spacing: 2) {
                Text(value ?? String(localized: "Not set"))
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(value == nil ? Theme.textSecondary : Theme.textPrimary)
                    .multilineTextAlignment(.trailing)
                if let detail {
                    Text(detail)
                        .scaledFont(size: 12, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light") {
    @Previewable @State var draft = OnboardingDraft(
        sex: .female,
        birthDate: .now,
        heightText: "168",
        weightText: "64.5",
        bodyFatText: "27",
        bodyFatSource: .selfEstimate,
        unitSystem: .metric
    )
    if let model = PreviewData.model() {
        ScrollView {
            HealthStep(draft: $draft)
                .padding(Theme.Spacing.xl)
        }
        .background(Theme.background)
        .environment(model)
        .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    @Previewable @State var draft = OnboardingDraft()
    if let model = PreviewData.model() {
        ScrollView {
            HealthStep(draft: $draft)
                .padding(Theme.Spacing.xl)
        }
        .background(Theme.background)
        .environment(model)
        .preferredColorScheme(.dark)
    }
}
