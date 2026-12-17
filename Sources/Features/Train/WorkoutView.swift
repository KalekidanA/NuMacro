// Sources/Features/Train/WorkoutView.swift — full-screen workout logger: one exercise at a time, sets, rest and finish.
//
// 1. Objective: log the current exercise's sets without thinking about the rest of the workout.
// 2. Most important: the current set's load and reps, and which exercise and set comes next.
// 3. Primary action: Log set, then Finish workout once every exercise is done.
// 4. Removed: the rest of the program, workout history and settings; swaps here are only for pain today.
// 5. Feedback: a progress bar across the workout, checked-off sets, the rest countdown, and records on the summary.
import NuMacroKit
import SwiftUI

struct WorkoutView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        WorkoutScreen(model: model)
    }
}

private struct WorkoutScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: WorkoutViewModel
    @State private var activeSheet: ActiveSheet?

    private enum ActiveSheet: Identifiable {
        case hurt(String)
        case card(String)

        var id: String {
            switch self {
            case .hurt(let id): "hurt-\(id)"
            case .card(let id): "card-\(id)"
            }
        }
    }

    init(model: AppModel) {
        _viewModel = State(initialValue: WorkoutViewModel(model: model))
    }

    var body: some View {
        Group {
            if let summary = viewModel.summary {
                WorkoutSummaryView(summary: summary) {
                    dismiss()
                }
            } else if viewModel.model.activeWorkout != nil {
                loggerContent
            } else {
                emptyState
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .hurt(let id):
                HurtSwapSheet(
                    exerciseID: id,
                    onSwap: { viewModel.swapToday(with: $0) },
                    onSkip: { viewModel.skipToday() }
                )
                .environment(viewModel.model)
            case .card(let id):
                ExerciseCard(exerciseID: id)
                    .environment(viewModel.model)
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: viewModel.completedSets)
    }

    // MARK: Logger

    private var loggerContent: some View {
        @Bindable var vm = viewModel
        return ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                topBar
                progressSection
                if let exercise = viewModel.currentExercise, let planned = viewModel.currentPlanned {
                    exerciseHeader(exercise: exercise, planned: planned)
                    setCard(planned: planned, loadInput: $vm.loadInput, repsInput: $vm.repsInput)
                    if viewModel.restTimer.isSet {
                        RestTimerBar(timer: viewModel.restTimer)
                    }
                    primaryArea(exercise: exercise)
                    if let message = viewModel.errorMessage {
                        Text(message)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text("No exercises are planned for this workout.")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.m)
            .padding(.bottom, Theme.Spacing.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var topBar: some View {
        HStack(spacing: Theme.Spacing.m) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Theme.surface, in: Circle())
                    .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close workout"))
            Spacer(minLength: Theme.Spacing.s)
            Text(viewModel.model.activeWorkout?.kind.title ?? String(localized: "Workout"))
                .font(.system(size: 12, weight: .bold))
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Spacing.s)
            Button("Finish") {
                finish()
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Theme.accentText)
            .frame(minWidth: 44, minHeight: 44)
            .buttonStyle(.plain)
        }
    }

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel(LocalizedStringKey(viewModel.exercisePositionText))
                Spacer(minLength: Theme.Spacing.s)
                Text("\(viewModel.completedSets) of \(viewModel.totalPlannedSets) sets")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            ProgressBar(progress: viewModel.progress)
        }
    }

    private func exerciseHeader(exercise: Exercise, planned: PlannedExercise) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Button {
                    activeSheet = .card(exercise.id)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                        Text(exercise.name)
                            .font(Fonts.display(size: 32, relativeTo: .title))
                            .textCase(.uppercase)
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "info.circle")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(exercise.name))
                .accessibilityHint(Text("Opens exercise details."))
                Spacer(minLength: Theme.Spacing.s)
                Menu {
                    Button {
                        if let id = viewModel.currentPlanned?.exerciseID {
                            activeSheet = .hurt(id)
                        }
                    } label: {
                        Label("This hurts", systemImage: "bandage")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("Exercise options"))
            }
            Text(exercise.cue)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(targetLine(exercise: exercise, planned: planned))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.accentText)
        }
    }

    private func targetLine(exercise: Exercise, planned: PlannedExercise) -> String {
        TrainingText.targetLine(
            target: viewModel.currentTarget,
            prescription: planned.prescription,
            exercise: exercise,
            units: viewModel.units
        )
    }

    private func setCard(
        planned: PlannedExercise,
        loadInput: Binding<String>,
        repsInput: Binding<String>
    ) -> some View {
        let logged = viewModel.loggedSets
        let total = max(viewModel.totalSets, 0)
        return VStack(spacing: Theme.Spacing.s) {
            ForEach(0..<total, id: \.self) { index in
                SetRow(
                    number: index + 1,
                    state: rowState(index: index, logged: logged, planned: planned),
                    showsLoad: viewModel.showsLoad,
                    loadUnit: viewModel.units.weightUnit,
                    isTimed: viewModel.isTimed,
                    loadInput: loadInput,
                    repsInput: repsInput,
                    onStepLoad: { viewModel.adjustLoad(by: $0) },
                    onStepReps: { viewModel.adjustReps(by: $0) }
                )
                if index < total - 1 {
                    Rectangle()
                        .fill(Theme.surfaceBorder)
                        .frame(height: 1)
                }
            }
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    private func rowState(index: Int, logged: [LoggedSet], planned: PlannedExercise) -> SetRow.State {
        if index < logged.count {
            let set = logged[index]
            return .logged(viewModel.setSummaryText(loadKg: set.loadKg, reps: set.reps, snapsLoad: false))
        }
        if index == logged.count && !viewModel.isExerciseComplete && !viewModel.isAskingRIR {
            return .active
        }
        return .upcoming(viewModel.targetSummaryText)
    }

    // MARK: Primary area

    @ViewBuilder private func primaryArea(exercise: Exercise) -> some View {
        if viewModel.isAskingRIR {
            rirCard(exercise: exercise)
        } else if viewModel.isWorkoutComplete {
            PrimaryButton("Finish workout", systemImage: "checkmark") {
                finish()
            }
        } else {
            PrimaryButton("Log set", systemImage: "checkmark") {
                viewModel.logSet()
            }
        }
    }

    private func rirCard(exercise: Exercise) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Last set done")
            Text("How many more could you do?")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Your answer sets the next load for \(exercise.name).")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Theme.Spacing.s) {
                ForEach(0...3, id: \.self) { value in
                    Button {
                        viewModel.answerRIR(value)
                    } label: {
                        Text(value == 3 ? "3+" : "\(value)")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                                    .fill(Theme.track)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(rirLabel(value)))
                }
            }
            Button("Skip") {
                viewModel.answerRIR(nil)
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Theme.textSecondary)
            .frame(minHeight: 44)
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Skip this question"))
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    private func rirLabel(_ value: Int) -> String {
        switch value {
        case 0: String(localized: "Zero more")
        case 1: String(localized: "One more")
        case 2: String(localized: "Two more")
        default: String(localized: "Three or more")
        }
    }

    private var emptyState: some View {
        VStack(spacing: Theme.Spacing.l) {
            Text("This workout has ended.")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Button("Close") {
                dismiss()
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Theme.accentText)
            .frame(minHeight: 44)
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.Spacing.xl)
    }

    private func finish() {
        viewModel.finish()
        if viewModel.summary == nil && viewModel.errorMessage == nil {
            dismiss()
        }
    }
}

// MARK: Hurt swap sheet

private struct HurtSwapSheet: View {
    let exerciseID: String
    let onSwap: (String) -> Bool
    let onSkip: () -> Bool

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    Text("Stop this exercise for today. Chest pain or dizziness means stop and get medical help.")
                        .font(.system(size: 15, weight: .medium))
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
                    alternativesSection
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("This hurts"))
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

    @ViewBuilder private var alternativesSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Swap for today")
            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let alternatives = model.trainingAlternatives(to: exerciseID)
            if alternatives.isEmpty {
                Text("No other safe exercise for this movement today. Skip this one and go on with the rest.")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: Theme.Spacing.s) {
                    ForEach(alternatives) { choice in
                        Button {
                            choose(choice)
                        } label: {
                            alternativeRow(choice)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Button {
                skip()
            } label: {
                Text("Skip this exercise today")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func skip() {
        errorMessage = nil
        if onSkip() {
            dismiss()
        } else {
            errorMessage = String(localized: "We couldn't skip that exercise. Please try again.")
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
        .accessibilityHint(Text("Swaps to this exercise for today."))
    }

    private func choose(_ choice: Exercise) {
        errorMessage = nil
        if onSwap(choice.id) {
            dismiss()
        } else {
            errorMessage = String(localized: "We couldn't swap that exercise. Please try again.")
        }
    }
}

// MARK: Previews

@MainActor
private func previewWorkoutModel() -> AppModel? {
    guard let model = PreviewData.model() else { return nil }
    let now = Date.now
    let profile = UserProfile(
        name: "Alex",
        sex: .male,
        birthDate: Calendar.current.date(byAdding: .year, value: -30, to: now) ?? now,
        heightCm: 180,
        startWeightKg: 82.4,
        experience: .returning,
        targetWeightKg: 86,
        startDate: now
    )
    try? model.completeOnboarding(profile, termsVersion: "1.0", now: now)
    try? model.startWorkout(now: now)
    return model
}

#Preview("Light") {
    if let model = previewWorkoutModel() {
        WorkoutView()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = previewWorkoutModel() {
        WorkoutView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
