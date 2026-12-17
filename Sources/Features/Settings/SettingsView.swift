// Sources/Features/Settings/SettingsView.swift — Settings: appearance, units, profile basics, About and delete all data.
//
// 1. Objective: change how the app looks, adjust the basics of the plan, or start over safely.
// 2. Most important: the profile summary and the appearance choice.
// 3. Primary action: editing the profile (a pushed screen with its own Save button); deleting data stays quiet.
// 4. Removed: every setting not used yet; new settings join as their features arrive.
// 5. Feedback: the appearance and units switches apply at once, a saved profile shows its new summary, and a deleted profile returns to onboarding.
import NuMacroKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = AppearanceSetting.system.rawValue
    @State private var showingDeleteConfirmation = false
    @State private var isDeleting = false
    @State private var errorMessage: String?
    @State private var unitsErrorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    appearanceSection
                    unitsSection
                    profileSection
                    aboutSection
                    deleteSection
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.accentText)
                }
            }
            .confirmationDialog(
                "Delete all data?",
                isPresented: $showingDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete everything", role: .destructive) {
                    Task { await deleteAll() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes your profile, weigh-ins and plan from NuMacro. Data already saved in Apple Health stays there.")
            }
        }
    }

    // MARK: Appearance

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Appearance")
            Picker("Appearance", selection: $appearance) {
                ForEach(AppearanceSetting.allCases) { option in
                    Text(option.title).tag(option.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .tint(Theme.accent)
            .accessibilityLabel(Text("Appearance"))
            Text("System follows your iPhone's Light or Dark setting.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .settingsCard()
    }

    // MARK: Units

    @ViewBuilder private var unitsSection: some View {
        if let profile = model.profile {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                UnitsPicker(selection: Binding(
                    get: { profile.unitSystem },
                    set: { saveUnits($0) }
                ))
                .tint(Theme.accent)
                if let unitsErrorMessage {
                    Text(unitsErrorMessage)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Changes how weights and heights are shown. Your plan stays the same.")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .settingsCard()
        }
    }

    private func saveUnits(_ units: UnitSystem) {
        guard var edited = model.profile, edited.unitSystem != units else { return }
        unitsErrorMessage = nil
        edited.unitSystem = units
        do {
            try model.updateProfile(edited)
        } catch {
            unitsErrorMessage = String(localized: "We couldn't save your units. Please try again.")
        }
    }

    // MARK: Profile

    private var profileSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Profile")
            if let profile = model.profile {
                NavigationLink {
                    ProfileEditView()
                } label: {
                    HStack(spacing: Theme.Spacing.m) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text(profile.name.isEmpty ? String(localized: "Your plan") : profile.name)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text(profileSummary(profile))
                                .font(.system(size: 13, weight: .regular))
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: Theme.Spacing.s)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Opens your goal, pace and goal weight."))
            } else {
                Text("No profile yet.")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .settingsCard()
    }

    private func profileSummary(_ profile: UserProfile) -> String {
        var parts = [profile.goal.title]
        if profile.goal.direction != 0 {
            parts.append(String(localized: "\(profile.pace.title) pace"))
        }
        if let target = profile.targetWeightKg, profile.goal.direction != 0 {
            let text = profile.unitSystem.weightText(kg: target, trimmed: true)
            parts.append(String(localized: "\(text) goal"))
        }
        return parts.joined(separator: " · ")
    }

    // MARK: About

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("About")
            NavigationLink {
                AboutView()
            } label: {
                HStack(spacing: Theme.Spacing.m) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.accentText)
                    Text("About NuMacro")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.s)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens the Terms of Use and how NuMacro calculates."))
        }
        .settingsCard()
    }

    // MARK: Delete all data

    private var deleteSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Data")
            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                errorMessage = nil
                showingDeleteConfirmation = true
            } label: {
                HStack(spacing: Theme.Spacing.s) {
                    if isDeleting {
                        ProgressView()
                            .tint(Theme.accentText)
                    } else {
                        Image(systemName: "trash")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    Text("Delete all data")
                        .font(.system(size: 16, weight: .semibold))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.accentText)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isDeleting)
            Text("This clears your profile, weigh-ins and plan from NuMacro. Data already saved in Apple Health stays there.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .settingsCard()
    }

    private func deleteAll() async {
        guard !isDeleting else { return }
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await model.deleteAllData()
            dismiss()
        } catch {
            errorMessage = String(localized: "We couldn't delete your data. Please try again.")
        }
    }
}

// MARK: Profile edit

private struct ProfileEditView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var goal: Goal = .maintain
    @State private var pace: Pace = .standard
    @State private var targetWeightText = ""
    /// The goal weight text as first shown, so saving it unchanged keeps the exact stored value.
    @State private var loadedTargetText = ""
    @State private var loaded = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                OnboardingStepHeader(
                    title: "Your profile",
                    subtitle: "Change your basics here. Your targets update straight away."
                )

                goalSection
                if goal.direction != 0 {
                    paceSection
                    OnboardingField(
                        label: "Goal weight (optional)",
                        placeholder: units == .metric ? "For example 75" : "For example 165",
                        text: $targetWeightText,
                        unit: units.weightUnit,
                        keyboard: .decimalPad,
                        caption: "Leave blank if you would rather not set one."
                    )
                }
                OnboardingField(
                    label: "Name",
                    placeholder: "Your name",
                    text: $name,
                    autocapitalization: .words
                )

                if let errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                PrimaryButton("Save changes", systemImage: "checkmark") {
                    save()
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text("Profile"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadProfile()
        }
    }

    private var units: UnitSystem {
        model.profile?.unitSystem ?? .regionDefault()
    }

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Goal")
            ForEach(Goal.allCases, id: \.self) { option in
                OnboardingChoice(
                    title: LocalizedStringKey(option.title),
                    detail: LocalizedStringKey(option.detail),
                    isSelected: goal == option
                ) {
                    select(option)
                }
            }
            Text("A new goal restarts the plan from today at your current weight.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var paceSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Pace")
            Picker("Pace", selection: $pace) {
                ForEach(Pace.allCases, id: \.self) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .tint(Theme.accent)
            .accessibilityLabel(Text("Pace"))
            Text(pace.detail)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func loadProfile() {
        guard !loaded, let profile = model.profile else { return }
        name = profile.name
        goal = profile.goal
        pace = profile.pace
        if let target = profile.targetWeightKg, profile.goal.direction != 0 {
            targetWeightText = OnboardingDraft.text(forKg: target, in: profile.unitSystem)
            loadedTargetText = targetWeightText
        }
        loaded = true
    }

    private func select(_ newGoal: Goal) {
        goal = newGoal
        if newGoal.direction == 0 {
            targetWeightText = ""
        }
        errorMessage = nil
    }

    private func save() {
        guard let profile = model.profile else { return }
        errorMessage = nil

        var targetKg: Double?
        if goal.direction != 0 {
            let trimmed = targetWeightText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                let typed = trimmed == loadedTargetText
                    ? profile.targetWeightKg
                    : OnboardingDraft.weightKg(from: trimmed, in: profile.unitSystem)
                guard let value = typed, (20...400).contains(value) else {
                    errorMessage = OnboardingDraft.goalWeightEntryProblem(in: profile.unitSystem)
                    return
                }
                let minimum = OnboardingDraft.minimumHealthyKg(heightCm: profile.heightCm)
                if value < minimum {
                    errorMessage = String(localized: "That goal weight is below a healthy range for your height. Choose a higher weight, or pick Maintain if you want to hold steady.")
                    return
                }
                let current = model.currentWeightKg ?? profile.startWeightKg
                if goal.direction < 0, value >= current {
                    errorMessage = String(localized: "For losing fat, your goal weight needs to be below your current weight.")
                    return
                }
                if goal.direction > 0, value <= current {
                    errorMessage = String(localized: "For building up, your goal weight needs to be above your current weight.")
                    return
                }
                targetKg = value
            }
        }

        var edited = profile
        edited.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.goal = goal
        edited.pace = pace
        edited.targetWeightKg = goal.direction == 0 ? nil : targetKg

        do {
            try model.updateProfile(edited)
            dismiss()
        } catch {
            errorMessage = String(localized: "We couldn't save your changes. Please try again.")
        }
    }
}

// MARK: Card style

private extension View {
    func settingsCard() -> some View {
        self
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                    .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
    }
}

// MARK: Previews

@MainActor
private func previewModel() -> AppModel? {
    guard let model = PreviewData.model() else { return nil }
    let now = Date.now
    let profile = UserProfile(
        name: "Alex",
        sex: .male,
        birthDate: Calendar.current.date(byAdding: .year, value: -30, to: now) ?? now,
        heightCm: 180,
        startWeightKg: 82.4,
        lifestyle: .light,
        goal: .loseFat,
        pace: .standard,
        targetWeightKg: 76,
        startDate: now
    )
    try? model.completeOnboarding(profile, termsVersion: "1.0", now: now)
    return model
}

#Preview("Light") {
    if let model = previewModel() {
        SettingsView()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = previewModel() {
        SettingsView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
