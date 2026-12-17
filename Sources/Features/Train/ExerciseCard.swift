// Sources/Features/Train/ExerciseCard.swift — sheet showing one exercise: name, muscle, load type, start and end figures, and cue.
//
// 1. Objective: see how an exercise is done before or during a workout.
// 2. Most important: the start and end positions and the one-line cue.
// 3. Primary action: Done, which closes the card.
// 4. Removed: sets, loads and history; those live on the row and in the logger.
// 5. Feedback: the card opens in a sheet from the row or the exercise name; Swap exercise is offered only where swapping applies.
import NuMacroKit
import SwiftUI

struct ExerciseCard: View {
    let exerciseID: String
    var onSwap: (() -> Void)?

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let exercise = model.exercise(exerciseID) {
                    content(exercise)
                } else {
                    Text("Exercise details aren't available right now.")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(Theme.Spacing.xl)
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("Exercise"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
    }

    private func content(_ exercise: Exercise) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(exercise.name)
                        .font(Fonts.display(size: 30, relativeTo: .title))
                        .textCase(.uppercase)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(exercise.primary.title) · \(exercise.loadType.title)")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                figurePair
                cueSection(exercise)
                if onSwap != nil {
                    swapButton
                }
                PrimaryButton("Done", systemImage: "checkmark") {
                    dismiss()
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var figurePair: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            figureColumn(kind: .start, label: Text("Start"))
            figureColumn(kind: .end, label: Text("End"))
        }
    }

    private func figureColumn(kind: ExerciseImage.Kind, label: Text) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            ExerciseImage(exerciseID: exerciseID, kind: kind)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity)
            label
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func cueSection(_ exercise: Exercise) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("How to do it")
            Text(exercise.cue)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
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

    private var swapButton: some View {
        Button {
            onSwap?()
            dismiss()
        } label: {
            Text("Swap exercise")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accentText)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
        ExerciseCard(exerciseID: id, onSwap: {})
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let (model, id) = previewModel() {
        ExerciseCard(exerciseID: id)
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
