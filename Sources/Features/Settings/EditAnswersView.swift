// Sources/Features/Settings/EditAnswersView.swift — edit one onboarding step's answers from Settings.
//
// 1. Objective: correct the answers that shape the plan without redoing onboarding.
// 2. Most important: the current answers, ready to change, with Save in the toolbar.
// 3. Primary action: Save, which updates the plan; Cancel discards.
// 4. Removed: onboarding progress, Back/Continue footer and any step not being edited.
// 5. Feedback: a plain message explains what to fix; a saved change closes the screen and Settings notes new calories.
import NuMacroKit
import SwiftUI

struct EditAnswersView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    let step: OnboardingStep
    var onSaved: (String?) -> Void = { _ in }

    @State private var draft: OnboardingDraft?
    @State private var errorMessage: String?
    @State private var showingGoalConfirmation = false
    @State private var showingScanImport = false
    @State private var isSaving = false
    @State private var savedCount = 0

    /// When `profile` is passed, the draft is built right away so the first frame shows the answers.
    init(
        step: OnboardingStep,
        profile: UserProfile? = nil,
        weightKg: Double? = nil,
        onSaved: @escaping (String?) -> Void = { _ in }
    ) {
        self.step = step
        self.onSaved = onSaved
        if let profile {
            _draft = State(initialValue: OnboardingDraft(profile: profile, weightKg: weightKg))
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                if let draftBinding = Binding($draft) {
                    stepContent(draft: draftBinding)
                } else {
                    ProgressView()
                        .tint(Theme.accent)
                        .frame(maxWidth: .infinity, minHeight: 160)
                        .accessibilityLabel(Text("Loading your answers"))
                }
                if step == .aboutYou {
                    importFromReportRow
                }
                if let errorMessage {
                    Text(errorMessage)
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text(stepTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
                .foregroundStyle(Theme.textSecondary)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    attemptSave()
                }
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .disabled(isSaving)
                .opacity(isSaving ? 0.5 : 1)
            }
        }
        .task {
            if draft == nil, let profile = model.profile {
                // Only the goal is checked against today's weight. Other answers must stay editable
                // after the goal weight is passed.
                draft = OnboardingDraft(profile: profile, weightKg: step == .goal ? model.currentWeightKg : nil)
            }
        }
        .alert("Changing your goal starts a new plan from today.", isPresented: $showingGoalConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Change goal") {
                save()
            }
        }
        .sheet(isPresented: $showingScanImport) {
            AddScanView(onSaved: refreshBodyFatFromProfile)
                .environment(model)
        }
        .sensoryFeedback(.success, trigger: savedCount)
    }

    /// Quiet row under About you: body fat can come straight from a body scan report.
    private var importFromReportRow: some View {
        Button {
            showingScanImport = true
        } label: {
            HStack(spacing: Theme.Spacing.m) {
                Image(systemName: "doc.text")
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text(verbatim: ScanText.importFromReport)
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Spacing.s)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Opens a body scan report to import."))
    }

    /// A saved scan updates the profile by itself; show its body fat in the field without touching other edits.
    private func refreshBodyFatFromProfile() {
        guard let profile = model.profile else { return }
        if let bodyFat = profile.bodyFatPercent {
            draft?.bodyFatText = OnboardingDraft.text(for: bodyFat)
        } else {
            draft?.bodyFatText = ""
        }
        draft?.bodyFatSource = profile.bodyFatSource
    }

    private var stepTitle: String {
        switch step {
        case .goal: String(localized: "Goal")
        case .aboutYou: String(localized: "About you")
        case .health: String(localized: "Apple Health")
        case .training: String(localized: "Training")
        case .limits: String(localized: "Limits")
        case .food: String(localized: "Food")
        case .agreement: String(localized: "Agreement")
        case .summary: String(localized: "Summary")
        }
    }

    @ViewBuilder
    private func stepContent(draft draftBinding: Binding<OnboardingDraft>) -> some View {
        switch step {
        case .goal:
            GoalStep(draft: draftBinding)
        case .aboutYou:
            AboutYouStep(draft: draftBinding, showsWeight: false)
        case .health:
            HealthStep(draft: draftBinding)
        case .training:
            TrainingStep(draft: draftBinding)
        case .limits:
            LimitsStep(draft: draftBinding)
        case .food:
            FoodStep(draft: draftBinding)
        case .agreement, .summary:
            EmptyView()
        }
    }

    private func attemptSave() {
        guard !isSaving else { return }
        errorMessage = nil
        guard let draft, let profile = model.profile else { return }
        if let problem = draft.problem(for: step) {
            errorMessage = problem
            return
        }
        if step == .goal, draft.goal != profile.goal {
            showingGoalConfirmation = true
            return
        }
        save()
    }

    private func save() {
        guard !isSaving else { return }
        errorMessage = nil
        guard let draft, let profile = model.profile else { return }
        guard let edited = draft.applying(to: profile) else {
            errorMessage = String(localized: "Some answers are missing. Go back and check each step.")
            return
        }
        let caloriesBefore = model.targets(on: .now)?.calories
        isSaving = true
        do {
            try model.updateProfile(edited)
            savedCount += 1
            let caloriesAfter = model.targets(on: .now)?.calories
            var note: String?
            if let caloriesBefore, let caloriesAfter, caloriesBefore != caloriesAfter {
                let before = caloriesBefore.formatted(.number.grouping(.automatic))
                let after = caloriesAfter.formatted(.number.grouping(.automatic))
                note = String(localized: "Daily calories: \(before) → \(after) kcal.")
            }
            onSaved(note)
            dismiss()
        } catch {
            isSaving = false
            errorMessage = String(localized: "We couldn't save your changes. Please try again.")
        }
    }
}

#Preview("Light") {
    if let model = PreviewData.model() {
        NavigationStack {
            EditAnswersView(step: .training)
        }
        .environment(model)
        .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.model() {
        NavigationStack {
            EditAnswersView(step: .training)
        }
        .environment(model)
        .preferredColorScheme(.dark)
    }
}
