// Sources/Features/Settings/SettingsView.swift — Settings: appearance, units, your answers, About and delete all data.
//
// 1. Objective: change how the app looks, correct any onboarding answer, or start over safely.
// 2. Most important: your answers and the appearance choice.
// 3. Primary action: editing an answer (a pushed screen with its own Save button); deleting data stays quiet.
// 4. Removed: every setting not used yet; new settings join as their features arrive.
// 5. Feedback: the appearance and units switches apply at once, saved answers update their summary with a calorie note, and a deleted profile returns to onboarding.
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
    @State private var calorieNote: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    appearanceSection
                    unitsSection
                    answersSection
                    coachingSection
                    remindersSection
                    privacySection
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
                    .scaledFont(size: 16, weight: .semibold)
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
                Text("This removes your profile, weigh-ins, workouts and plan from NuMacro. Data already saved in Apple Health stays there.")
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
                .scaledFont(size: 13, weight: .regular)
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
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Changes how weights and heights are shown. Your plan stays the same.")
                    .scaledFont(size: 13, weight: .regular)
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

    // MARK: Your answers

    @ViewBuilder private var answersSection: some View {
        if let profile = model.profile {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                SectionLabel("Your answers")
                VStack(spacing: Theme.Spacing.s) {
                    answerRow("Goal", summary: goalSummary(profile), step: .goal)
                    Divider().background(Theme.surfaceBorder)
                    answerRow("About you", summary: aboutYouSummary(profile), step: .aboutYou)
                    Divider().background(Theme.surfaceBorder)
                    answerRow("Apple Health", summary: healthSummary, step: .health)
                    Divider().background(Theme.surfaceBorder)
                    answerRow("Training", summary: trainingSummary(profile), step: .training)
                    Divider().background(Theme.surfaceBorder)
                    answerRow("Limits", summary: limitsSummary(profile), step: .limits)
                    Divider().background(Theme.surfaceBorder)
                    answerRow("Food", summary: foodSummary(profile), step: .food)
                }
                if let calorieNote {
                    Text(calorieNote)
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .settingsCard()
        }
    }

    private func answerRow(_ title: LocalizedStringKey, summary: String, step: OnboardingStep) -> some View {
        NavigationLink {
            EditAnswersView(step: step) { note in
                calorieNote = note
            }
        } label: {
            HStack(spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(title)
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Text(summary)
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.Spacing.s)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Opens these answers."))
    }

    private func goalSummary(_ profile: UserProfile) -> String {
        var parts = [profile.goal.title]
        if profile.goal.direction != 0 {
            parts.append(profile.pace.title)
            if let target = profile.targetWeightKg {
                let text = profile.unitSystem.weightText(kg: target, trimmed: true)
                parts.append(String(localized: "goal \(text)"))
            }
        }
        return parts.joined(separator: ", ")
    }

    private func aboutYouSummary(_ profile: UserProfile) -> String {
        let age = Age.years(birthDate: profile.birthDate, on: .now)
        let height = UnitConverter.displayHeight(cm: profile.heightCm, in: profile.unitSystem)
        return "\(age), \(profile.sex.title.lowercased()), \(height)"
    }

    private var healthSummary: String {
        switch model.healthStatus {
        case .connected: String(localized: "Connected")
        case .notConnected: String(localized: "Not connected")
        case .unavailable: String(localized: "Not available")
        }
    }

    private func trainingSummary(_ profile: UserProfile) -> String {
        let days = profile.trainingDaysPerWeek == 1
            ? String(localized: "1 day")
            : String(localized: "\(profile.trainingDaysPerWeek) days")
        return [
            days,
            "\(profile.sessionMinutes) min",
            profile.equipment.title.lowercased(),
            profile.experience.title.lowercased(),
            profile.lifestyle.title.lowercased()
        ].joined(separator: ", ")
    }

    private func limitsSummary(_ profile: UserProfile) -> String {
        var parts: [String] = []
        let injuryTitles = Injury.allCases
            .filter { profile.injuries.contains($0) }
            .map(\.title)
        if !injuryTitles.isEmpty {
            parts.append(injuryTitles.joined(separator: ", "))
        }
        let limits = profile.doctorLimits
        if let minCalories = limits.minCalories {
            let value = minCalories.formatted(.number.grouping(.automatic))
            parts.append(String(localized: "\(value) kcal minimum"))
        }
        if let maxCalories = limits.maxCalories {
            let value = maxCalories.formatted(.number.grouping(.automatic))
            parts.append(String(localized: "\(value) kcal maximum"))
        }
        if let sodium = limits.sodiumLimitMg {
            let value = sodium.formatted(.number.grouping(.automatic))
            parts.append(String(localized: "\(value) mg sodium"))
        }
        if let minutes = limits.maxSessionMinutes {
            parts.append(String(localized: "\(minutes) min sessions"))
        }
        if limits.avoidHighImpact {
            parts.append(String(localized: "Avoid high-impact exercise"))
        }
        if limits.avoidHeavyLifting {
            parts.append(String(localized: "Avoid heavy lifting"))
        }
        let notes = limits.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty {
            parts.append(notes)
        }
        return parts.isEmpty ? String(localized: "No injuries or doctor limits") : parts.joined(separator: ", ")
    }

    private func foodSummary(_ profile: UserProfile) -> String {
        var parts: [String] = []
        let diets = DietTag.allCases
            .filter { profile.dietTags.contains($0) }
            .map(\.title)
        if !diets.isEmpty {
            parts.append(diets.joined(separator: ", "))
        }
        let allergens = Allergen.allCases
            .filter { profile.allergens.contains($0) }
            .map(\.title)
        if !allergens.isEmpty {
            parts.append(String(localized: "Avoids \(allergens.joined(separator: ", "))"))
        }
        if !profile.likedFoods.isEmpty {
            let count = profile.likedFoods.count
            parts.append(count == 1 ? String(localized: "1 liked food") : String(localized: "\(count) liked foods"))
        }
        return parts.isEmpty ? String(localized: "No diet, allergies or liked foods") : parts.joined(separator: ", ")
    }

    // MARK: Coaching

    private var coachingSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(LearnText.coachSection))
            VStack(spacing: Theme.Spacing.s) {
                ForEach(CoachMode.allCases, id: \.self) { mode in
                    coachModeRow(mode)
                    if mode != CoachMode.allCases.last {
                        Divider().background(Theme.surfaceBorder)
                    }
                }
            }
            if let suggestion = model.coachModeSuggestion {
                Button {
                    model.acceptCoachModeSuggestion()
                } label: {
                    Text(verbatim: LearnText.suggestionAction(suggestion))
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Text("Coach mode changes how your targets are shown. Targets and safety limits stay the same.")
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .settingsCard()
    }

    private func coachModeRow(_ mode: CoachMode) -> some View {
        let isSelected = model.coachMode == mode
        return Button {
            model.setCoachMode(mode)
        } label: {
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(verbatim: LearnText.coachModeTitle(mode))
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Text(verbatim: LearnText.coachModeDetail(mode))
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.Spacing.s)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 18, weight: .semibold)
                    .foregroundStyle(isSelected ? Theme.accentText : Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: Reminders

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(ReminderText.title))
            NavigationLink {
                RemindersView()
            } label: {
                HStack(spacing: Theme.Spacing.m) {
                    Image(systemName: "bell")
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(verbatim: ReminderText.title)
                            .scaledFont(size: 16, weight: .semibold)
                            .foregroundStyle(Theme.textPrimary)
                        Text(verbatim: reminderSummary)
                            .scaledFont(size: 13, weight: .regular)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: Theme.Spacing.s)
                    Image(systemName: "chevron.right")
                        .scaledFont(size: 13, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens reminder switches and times."))
        }
        .settingsCard()
    }

    private var reminderSummary: String {
        let count = ReminderKind.allCases.filter { model.reminderSettings[$0].enabled }.count
        return ReminderText.rowSummary(enabledCount: count)
    }

    // MARK: Privacy

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Privacy")
            NavigationLink {
                PrivacyView()
            } label: {
                HStack(spacing: Theme.Spacing.m) {
                    Image(systemName: "hand.raised")
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .accessibilityHidden(true)
                    Text("Shared foods")
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.s)
                    Image(systemName: "chevron.right")
                        .scaledFont(size: 13, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens shared foods and what is sent."))
        }
        .settingsCard()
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
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .accessibilityHidden(true)
                    Text("About NuMacro")
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.s)
                    Image(systemName: "chevron.right")
                        .scaledFont(size: 13, weight: .semibold)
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
                    .scaledFont(size: 14, weight: .medium)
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
                            .scaledFont(size: 16, weight: .semibold)
                            .accessibilityHidden(true)
                    }
                    Text("Delete all data")
                        .scaledFont(size: 16, weight: .semibold)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.accentText)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isDeleting)
            Text("This clears your profile, weigh-ins, workouts and plan from NuMacro. Data already saved in Apple Health stays there.")
                .scaledFont(size: 13, weight: .regular)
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
