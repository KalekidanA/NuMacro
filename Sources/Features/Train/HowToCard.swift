// Sources/Features/Train/HowToCard.swift — guide sheet: 01 and 02 pictures, the cue and the muscles worked.
//
// 1. Objective: learn how to do an exercise and which muscles it works.
// 2. Most important: the start and end pictures, the one-line cue and the coloured muscle map.
// 3. Primary action: Done, which closes the guide.
// 4. Removed: sets, loads, history and swap; those live on the exercise card and the workout row.
// 5. Feedback: the muscle map fills the primary muscle in orange and secondary muscles in pale peach, with a legend.
import NuMacroKit
import SwiftUI

struct HowToCard: View {
    let exerciseID: String

    /// Part A shows the male body maps until the female maps are added in Part B.
    static let figureSex: Sex = .male

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    struct LegendItem: Identifiable, Equatable {
        let group: MuscleGroup
        let name: String
        let isPrimary: Bool

        var id: MuscleGroup { group }

        var role: String {
            isPrimary ? String(localized: "Primary") : String(localized: "Secondary")
        }

        var color: Color {
            isPrimary ? MuscleMapView.primaryColor : MuscleMapView.secondaryColor
        }
    }

    /// Primary muscle first, then each secondary muscle once, in catalog order.
    static func legend(for exercise: Exercise) -> [LegendItem] {
        var items: [LegendItem] = [
            LegendItem(group: exercise.primary, name: exercise.primary.title, isPrimary: true)
        ]
        var seen: Set<MuscleGroup> = [exercise.primary]
        for group in exercise.secondary where !seen.contains(group) {
            seen.insert(group)
            items.append(LegendItem(group: group, name: group.title, isPrimary: false))
        }
        return items
    }

    var body: some View {
        NavigationStack {
            Group {
                if let exercise = model.exercise(exerciseID) {
                    content(exercise)
                } else {
                    Text("Exercise details aren't available right now.")
                        .scaledFont(size: 15, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(Theme.Spacing.xl)
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("How to do it"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
    }

    private func content(_ exercise: Exercise) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                picturePair
                cueCard(exercise)
                musclesWorked(exercise)
                PrimaryButton("Done", systemImage: "checkmark") {
                    dismiss()
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var picturePair: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            pictureColumn(kind: .start, number: "01", label: Text("Start"))
            pictureColumn(kind: .end, number: "02", label: Text("End"))
        }
    }

    private func pictureColumn(kind: ExerciseImage.Kind, number: String, label: Text) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            ExerciseImage(exerciseID: exerciseID, kind: kind)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity)
            HStack(spacing: Theme.Spacing.xs) {
                Text(number)
                    .scaledFont(size: 13, weight: .bold)
                    .foregroundStyle(Theme.textPrimary)
                label
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func cueCard(_ exercise: Exercise) -> some View {
        Text(exercise.cue)
            .scaledFont(size: 16, weight: .regular)
            .foregroundStyle(Theme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(CardSurface())
    }

    private func musclesWorked(_ exercise: Exercise) -> some View {
        let items = Self.legend(for: exercise)
        return VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Muscles worked")
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                MuscleMapPair(sex: Self.figureSex, colors: MuscleMapView.colors(for: exercise))
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    ForEach(items) { item in
                        legendRow(item)
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(CardSurface())
        }
    }

    private func legendRow(_ item: LegendItem) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Circle()
                .fill(item.color)
                .frame(width: 12, height: 12)
            Text(item.name)
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Theme.Spacing.s)
            Text(item.role)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct CardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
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

#Preview("How to do it") {
    if let (model, id) = previewModel() {
        HowToCard(exerciseID: id)
            .environment(model)
    }
}
