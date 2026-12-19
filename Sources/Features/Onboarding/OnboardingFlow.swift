// Sources/Features/Onboarding/OnboardingFlow.swift — onboarding container, progress header and shared controls.
// 1. Objective: collect the answers NuMacro needs in a few short, calm steps.
// 2. Most important: the current question and how far along the user is.
// 3. Primary action: Continue, with a quiet Back beside it.
// 4. Removed: navigation chrome, extra explanations and anything not needed for the current step.
// 5. Feedback: a progress bar fills with each step; a plain message explains what to fix before moving on.
import SwiftUI
import UIKit

enum OnboardingStep: Int, CaseIterable {
    case goal
    case aboutYou
    case health
    case training
    case limits
    case food
    case agreement
    case summary

    static let totalSteps = allCases.count

    var number: Int { rawValue + 1 }

    /// Steps with a sensible default answer can be skipped: Health, Training, Limits and Food.
    var canSkip: Bool {
        switch self {
        case .health, .training, .limits, .food: true
        case .goal, .aboutYou, .agreement, .summary: false
        }
    }
}

struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft: OnboardingDraft
    @State private var step: OnboardingStep
    @State private var errorMessage: String?
    @State private var isSaving = false

    /// Resumes from the saved draft and step when the app was closed mid-onboarding.
    init() {
        if let saved = OnboardingProgressStore.standard.load() {
            _draft = State(initialValue: saved.draft)
            _step = State(initialValue: saved.step)
        } else {
            _draft = State(initialValue: OnboardingDraft())
            _step = State(initialValue: .goal)
        }
    }

    private var canAdvance: Bool {
        switch step {
        case .agreement: draft.isAdult
        default: true
        }
    }

    private var primaryTitle: LocalizedStringKey {
        switch step {
        case .agreement: "I agree"
        case .summary: "Start my plan"
        default: "Continue"
        }
    }

    private var primaryIcon: String {
        switch step {
        case .agreement: "checkmark"
        case .summary: "play.fill"
        default: "arrow.right"
        }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollView {
                    stepContent
                        .padding(.horizontal, Theme.Spacing.xl)
                        .padding(.top, Theme.Spacing.m)
                        .padding(.bottom, Theme.Spacing.xxl)
                }
                .scrollDismissesKeyboard(.interactively)
                footer
            }
        }
        .onChange(of: draft) { _, newDraft in
            errorMessage = nil
            OnboardingProgressStore.standard.save(draft: newDraft, step: step)
        }
        .onChange(of: step) { _, newStep in
            OnboardingProgressStore.standard.save(draft: draft, step: newStep)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("Step \(step.number) of \(OnboardingStep.totalSteps)")
                Spacer(minLength: Theme.Spacing.s)
                if step.canSkip {
                    Button("Skip") {
                        skip()
                    }
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Skip this step"))
                    .accessibilityHint(Text("Uses the default answer and moves on."))
                }
            }
            ProgressBar(progress: Double(step.number) / Double(OnboardingStep.totalSteps))
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.top, Theme.Spacing.l)
        .padding(.bottom, Theme.Spacing.m)
    }

    @ViewBuilder private var stepContent: some View {
        switch step {
        case .goal:
            GoalStep(draft: $draft)
        case .aboutYou:
            AboutYouStep(draft: $draft)
        case .health:
            HealthStep(draft: $draft)
        case .training:
            TrainingStep(draft: $draft)
        case .limits:
            LimitsStep(draft: $draft)
        case .food:
            FoodStep(draft: $draft)
        case .agreement:
            AgreementStep(draft: $draft)
        case .summary:
            SummaryStep(draft: $draft)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if let errorMessage {
                Text(errorMessage)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: Theme.Spacing.m) {
                if step != .goal {
                    Button("Back", action: goBack)
                        .buttonStyle(BackButtonStyle())
                        .accessibilityLabel(Text("Back"))
                }
                PrimaryButton(primaryTitle, systemImage: primaryIcon, action: advance)
                    .disabled(!canAdvance || isSaving)
                    .opacity(canAdvance && !isSaving ? 1 : 0.45)
            }
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.top, Theme.Spacing.m)
        .padding(.bottom, Theme.Spacing.s)
        .background(Theme.background)
    }

    private func goBack() {
        errorMessage = nil
        guard let previous = OnboardingStep(rawValue: step.rawValue - 1) else { return }
        Motion.run(Motion.smooth, reduceMotion: reduceMotion) {
            step = previous
        }
    }

    private func advance() {
        if let problem = draft.problem(for: step) {
            errorMessage = problem
            return
        }
        if step == .summary {
            finish()
            return
        }
        goNext()
    }

    /// Moves on from a step that has a default answer without checking its fields.
    private func skip() {
        guard step.canSkip else { return }
        errorMessage = nil
        goNext()
    }

    private func goNext() {
        guard let next = OnboardingStep(rawValue: step.rawValue + 1) else { return }
        errorMessage = nil
        Motion.run(Motion.smooth, reduceMotion: reduceMotion) {
            step = next
        }
    }

    private func finish() {
        guard !isSaving else { return }
        let now = Date.now
        guard let profile = draft.makeProfile(startDate: now) else {
            errorMessage = String(localized: "Some answers are missing. Go back and check each step.")
            return
        }
        isSaving = true
        do {
            try model.completeOnboarding(profile, termsVersion: TermsDocument.version, now: now)
        } catch {
            isSaving = false
            errorMessage = String(localized: "We couldn't save your plan. Please try again.")
        }
    }
}

// MARK: Shared onboarding controls

struct OnboardingStepHeader: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(title)
                .font(Fonts.display(size: 32, relativeTo: .title))
                .textCase(.uppercase)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct WhyWeAsk: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            SectionLabel("Why we ask")
            Text(text)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.l)
        .cardSurface(elevated: false)
    }
}

struct OnboardingChoice: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(title)
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail {
                        Text(detail)
                            .scaledFont(size: 13, weight: .regular)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                // Take the free width and report the full wrapped height, so a two-line detail is never clipped.
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 22, weight: .semibold)
                    .foregroundStyle(isSelected ? Theme.accent : Theme.textSecondary)
                    .bounceSymbol(value: isSelected)
                    .accessibilityHidden(true)
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.cardShadow, radius: 8, x: 0, y: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(isSelected ? Theme.accent : Theme.surfaceBorder, lineWidth: isSelected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct SelectablePill: View {
    let title: LocalizedStringKey
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(isSelected ? Theme.onAccent : Theme.textPrimary)
                .padding(.horizontal, Theme.Spacing.l)
                .frame(minHeight: 44)
                .background(
                    Capsule()
                        .fill(isSelected ? Theme.accent : Theme.surface)
                )
                .overlay(
                    Capsule()
                        .stroke(isSelected ? Theme.accent : Theme.surfaceBorder, lineWidth: 1)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Lays out chips on as many rows as they need, like words in a sentence.
struct PillFlowLayout: Layout {
    var spacing: CGFloat = Theme.Spacing.s

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widestRow: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widestRow = max(widestRow, x - spacing)
        }
        let width = maxWidth.isFinite ? min(widestRow, maxWidth) : widestRow
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > bounds.width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct OnboardingField: View {
    let label: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var text: String
    var unit: String?
    var keyboard: UIKeyboardType = .default
    var autocapitalization: TextInputAutocapitalization = .never
    var caption: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel(label)
            HStack(spacing: Theme.Spacing.s) {
                TextField(placeholder, text: $text)
                    .keyboardType(keyboard)
                    .textInputAutocapitalization(autocapitalization)
                    .autocorrectionDisabled()
                    .scaledFont(size: 17, weight: .regular)
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityLabel(Text(label))
                if let unit {
                    Text(unit)
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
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
            if let caption {
                Text(caption)
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct SecondaryButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.s) {
                if isLoading {
                    ProgressView()
                        .tint(Theme.accentText)
                } else {
                    Image(systemName: systemImage)
                        .scaledFont(size: 16, weight: .heavy)
                        .accessibilityHidden(true)
                }
                Text(title)
            }
            .scaledFont(size: 15, weight: .heavy)
            .tracking(0.6)
            .textCase(.uppercase)
            .foregroundStyle(Theme.accentText)
            .padding(.horizontal, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.accent, lineWidth: 1.5)
            )
        }
        .buttonStyle(SecondaryButtonStyle())
        .disabled(isLoading)
    }
}

private struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SecondaryButtonPress(configuration: configuration)
    }
}

private struct SecondaryButtonPress: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let configuration: ButtonStyleConfiguration

    var body: some View {
        configuration.label
            .scaleEffect(Motion.pressScale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(Motion.resolved(Motion.snappy, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

private struct BackButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaledFont(size: 15, weight: .heavy)
            .tracking(0.6)
            .textCase(.uppercase)
            .foregroundStyle(Theme.textSecondary)
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minWidth: 84, minHeight: 56)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

#Preview("Light") {
    if let model = PreviewData.model() {
        OnboardingFlow()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.model() {
        OnboardingFlow()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
