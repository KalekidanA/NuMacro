// Sources/Features/Train/WorkoutSummaryView.swift — what the finished workout added up to, with any new records.
import NuMacroKit
import SwiftUI
import UIKit

struct WorkoutSummaryView: View {
    let summary: WorkoutSummary
    let onDone: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var recordFlash = false
    @State private var recordHapticCount = 0

    private var units: UnitSystem {
        model.profile?.unitSystem ?? .regionDefault()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                stats
                completionLine
                if !summary.records.isEmpty {
                    recordsSection
                }
                PrimaryButton("Done", systemImage: "checkmark", action: onDone)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.xxl)
            .padding(.bottom, Theme.Spacing.xxl)
            .motion(summary.records.count, Motion.smooth)
        }
        .background(Theme.background.ignoresSafeArea())
        .sensoryFeedback(.impact(weight: .heavy), trigger: recordHapticCount)
        .task {
            await playRecordHaptics()
        }
    }

    // MARK: Header and stats

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(summary.kind.title)
                .scaledFont(size: 12, weight: .bold)
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
            Text("Workout done")
                .font(Fonts.display(size: 36, relativeTo: .title))
                .textCase(.uppercase)
                .foregroundStyle(Theme.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }

    private var stats: some View {
        VStack(spacing: Theme.Spacing.m) {
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                StatTile(
                    label: "Sets done",
                    value: "\(summary.setsDone)",
                    caption: exercisesCaption
                )
                StatTile(
                    label: "Time",
                    value: timeTile.value,
                    unit: timeTile.unit
                )
            }
            if summary.volumeKg > 0 {
                StatTile(
                    label: "Volume",
                    value: volumeTile.value,
                    unit: volumeTile.unit,
                    caption: "Load times reps for every set"
                )
            }
        }
    }

    private var volumeTile: (value: String, unit: String) {
        let shown = UnitConverter.displayWeight(kg: summary.volumeKg, in: units)
        let text = shown.formatted(.number.precision(.fractionLength(0...1)))
        return (text, units.weightUnit)
    }

    private var exercisesCaption: LocalizedStringKey {
        if summary.plannedExercises > 0 && summary.exercisesDone >= summary.plannedExercises {
            return LocalizedStringKey("All \(summary.plannedExercises) exercises")
        }
        return LocalizedStringKey("\(summary.exercisesDone) of \(summary.plannedExercises) exercises")
    }

    private var timeTile: (value: String, unit: String) {
        let minutes = Int((summary.duration / 60).rounded())
        if summary.duration < 30 {
            return ("< 1", "min")
        }
        return ("\(max(1, minutes))", "min")
    }

    private var completionLine: some View {
        Text(completionText)
            .scaledFont(size: 15, weight: .medium)
            .foregroundStyle(Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var completionText: String {
        if summary.plannedExercises > 0 && summary.exercisesDone >= summary.plannedExercises {
            return String(localized: "Everything planned is logged.")
        }
        return String(
            localized: "You finished early today. \(summary.exercisesDone) of \(summary.plannedExercises) exercises and \(summary.setsDone) sets are saved."
        )
    }

    // MARK: Records

    private var recordsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("New records")
            VStack(spacing: Theme.Spacing.s) {
                ForEach(Array(summary.records.enumerated()), id: \.offset) { _, record in
                    recordRow(record)
                }
            }
        }
    }

    private func recordRow(_ record: PersonalRecord) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Image(systemName: "checkmark.seal.fill")
                .scaledFont(size: 18, weight: .semibold)
                .foregroundStyle(Theme.accent)
                .bounceSymbol(value: recordFlash)
                .accessibilityHidden(true)
            Text(recordLine(record))
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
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
                .fill(Theme.accent.opacity(recordFlash ? 0.2 : 0))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(recordFlash ? Theme.accent : Theme.surfaceBorder, lineWidth: recordFlash ? 2 : 1)
        )
        .animation(Motion.resolved(Motion.snappy, reduceMotion: reduceMotion), value: recordFlash)
        .accessibilityElement(children: .combine)
    }

    private func recordLine(_ record: PersonalRecord) -> String {
        let exercise = model.exercise(record.exerciseID)
        let name = exercise?.name ?? record.exerciseID
        switch record.kind {
        case .estimatedMax:
            let value = UnitConverter.displayWeight(kg: record.value, in: units)
                .formatted(.number.precision(.fractionLength(0...1)))
            return String(localized: "New best on \(name): \(value) \(units.weightUnit) estimated max.")
        case .reps where exercise?.isTimed == true:
            return String(localized: "New best on \(name): \(Int(record.value)) seconds in one set.")
        case .reps:
            return String(localized: "New best on \(name): \(Int(record.value)) reps in one set.")
        }
    }

    /// A short orange flash and a heavy haptic for each new personal record.
    private func playRecordHaptics() async {
        guard !summary.records.isEmpty else { return }
        Motion.run(Motion.snappy, reduceMotion: reduceMotion) {
            recordFlash = true
        }
        try? await Task.sleep(for: .milliseconds(600))
        Motion.run(Motion.smooth, reduceMotion: reduceMotion) {
            recordFlash = false
        }
        for _ in summary.records {
            recordHapticCount += 1
            try? await Task.sleep(for: .milliseconds(400))
        }
    }
}

// MARK: Previews

@MainActor
private func previewSummaryModel() -> AppModel? {
    PreviewData.model()
}

#Preview("Light") {
    if let model = previewSummaryModel() {
        WorkoutSummaryView(
            summary: WorkoutSummary(
                kind: .upperA,
                setsDone: 14,
                exercisesDone: 5,
                plannedExercises: 6,
                duration: 2_340,
                volumeKg: 4_860,
                records: [
                    PersonalRecord(exerciseID: "barbell-back-squat", kind: .estimatedMax, value: 82.5, previous: 77.5),
                    PersonalRecord(exerciseID: "pull-up", kind: .reps, value: 11, previous: 9)
                ]
            ),
            onDone: {}
        )
        .environment(model)
        .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = previewSummaryModel() {
        WorkoutSummaryView(
            summary: WorkoutSummary(
                kind: .push,
                setsDone: 8,
                exercisesDone: 2,
                plannedExercises: 6,
                duration: 1_080,
                volumeKg: 2_400,
                records: []
            ),
            onDone: {}
        )
        .environment(model)
        .preferredColorScheme(.dark)
    }
}
