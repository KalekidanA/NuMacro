// Sources/Features/Train/SwapExerciseSheet.swift — sheet that shows the current exercise's cue and safe replacements, one tap to swap.
import NuMacroKit
import SwiftUI

struct SwapExerciseSheet: View {
    let exerciseID: String

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    if let current = model.exercise(exerciseID) {
                        currentSection(current)
                    }
                    alternativesSection
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("Swap exercise"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.accentText)
                }
            }
        }
        .presentationDetents([.large])
    }

    // MARK: Current exercise

    private func currentSection(_ exercise: Exercise) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Current exercise")
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text(exercise.name)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(exercise.cue)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: Alternatives

    private var alternativesSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Choose a replacement")
            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let alternatives = model.trainingAlternatives(to: exerciseID)
            if alternatives.isEmpty {
                Text("No other safe exercise for this movement. You can keep this one.")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: Theme.Spacing.s) {
                    ForEach(alternatives) { choice in
                        Button {
                            swap(to: choice)
                        } label: {
                            alternativeRow(choice)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func alternativeRow(_ exercise: Exercise) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(exercise.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                Text("\(exercise.primary.title) · \(exercise.loadType.title)")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                Text(exercise.cue)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Spacing.s)
            Image(systemName: "arrow.left.arrow.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.accentText)
                .frame(width: 32, height: 32)
                .background(Theme.track, in: Circle())
                .accessibilityHidden(true)
        }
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
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Swaps to this exercise."))
    }

    private func swap(to choice: Exercise) {
        errorMessage = nil
        do {
            try model.swapExercise(exerciseID, with: choice.id)
            dismiss()
        } catch {
            errorMessage = String(localized: "We couldn't save that swap. Please try again.")
        }
    }
}

// MARK: Previews

@MainActor
private func previewModel() -> (AppModel, String)? {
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
    guard let id = model.nextWorkoutDay(on: now)?.exercises.first?.exerciseID else { return nil }
    return (model, id)
}

#Preview("Light") {
    if let (model, id) = previewModel() {
        SwapExerciseSheet(exerciseID: id)
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let (model, id) = previewModel() {
        SwapExerciseSheet(exerciseID: id)
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
