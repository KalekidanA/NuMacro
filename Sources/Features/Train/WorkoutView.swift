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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var viewModel: WorkoutViewModel
    @State private var activeSheet: ActiveSheet?
    @State private var finishPrompt: FinishPrompt?
    @State private var isFinishing = false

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

    private enum FinishPrompt: Identifiable {
        case discard, early

        var id: String {
            switch self {
            case .discard: "discard"
            case .early: "early"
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
        .confirmationDialog(
            finishTitle,
            isPresented: Binding(
                get: { finishPrompt != nil },
                set: { if !$0 { finishPrompt = nil } }
            ),
            titleVisibility: .visible
        ) {
            if finishPrompt == .discard {
                Button("Discard workout", role: .destructive) {
                    discardWorkout()
                }
            } else {
                Button("Finish workout") {
                    performFinish()
                }
            }
            Button("Keep going", role: .cancel) {
                finishPrompt = nil
            }
        } message: {
            Text(finishMessage)
        }
        .sensoryFeedback(.success, trigger: viewModel.completedSets)
        .animation(Motion.resolved(Motion.smooth, reduceMotion: reduceMotion), value: viewModel.summary != nil)
        .animation(Motion.resolved(Motion.smooth, reduceMotion: reduceMotion), value: viewModel.exerciseIndex)
        .animation(Motion.resolved(Motion.snappy, reduceMotion: reduceMotion), value: viewModel.deletedSetUndo != nil)
        .transaction { transaction in
            if reduceMotion { transaction.animation = Motion.fade }
        }
    }

    // MARK: Logger

    private var loggerContent: some View {
        @Bindable var vm = viewModel
        return ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                topBar
                progressSection
                if viewModel.deletedSetUndo != nil {
                    setUndoRow
                        .transition(Motion.transition(reduceMotion: reduceMotion))
                }
                if let exercise = viewModel.currentExercise, let planned = viewModel.currentPlanned {
                    exerciseHeader(exercise: exercise, planned: planned)
                    setCard(planned: planned, loadInput: $vm.loadInput, repsInput: $vm.repsInput)
                    if viewModel.restTimer.isSet {
                        RestTimerBar(timer: viewModel.restTimer)
                    }
                    if let pendingID = viewModel.pendingRIRExerciseID {
                        rirPrompt(exerciseID: pendingID)
                            .transition(Motion.transition(reduceMotion: reduceMotion))
                    }
                    primaryArea
                    if let message = viewModel.errorMessage {
                        Text(message)
                            .scaledFont(size: 14, weight: .medium)
                            .foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text("No exercises are planned for this workout.")
                        .scaledFont(size: 15, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.m)
            .padding(.bottom, Theme.Spacing.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: editingSetBinding) {
            LoggedSetEditor(viewModel: viewModel)
        }
    }

    private var topBar: some View {
        HStack(spacing: Theme.Spacing.m) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .scaledFont(size: 15, weight: .bold)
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
                .scaledFont(size: 12, weight: .bold)
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Spacing.s)
            Button("Finish") {
                requestFinish()
            }
            .scaledFont(size: 15, weight: .semibold)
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
                    .scaledFont(size: 13, weight: .medium)
                    .foregroundStyle(Theme.textSecondary)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .motion(viewModel.completedSets)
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
                            .scaledFont(size: 16, weight: .semibold)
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
                        .scaledFont(size: 22, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("Exercise options"))
            }
            Text(exercise.cue)
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(targetLine(exercise: exercise, planned: planned))
                .scaledFont(size: 14, weight: .semibold)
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
                    onTick: { viewModel.tickCurrentSet() },
                    onEditLogged: { viewModel.beginEditingLoggedSet(at: index) },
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
        .cardSurface(radius: Theme.Radius.cardLarge)
    }

    private func rowState(index: Int, logged: [LoggedSet], planned: PlannedExercise) -> SetRow.State {
        if index < logged.count {
            let set = logged[index]
            return .logged(viewModel.setSummaryText(loadKg: set.loadKg, reps: set.reps, snapsLoad: false))
        }
        if index == logged.count && !viewModel.isExerciseComplete {
            return .active
        }
        return .upcoming(viewModel.targetSummaryText)
    }

    // MARK: Primary area

    @ViewBuilder private var primaryArea: some View {
        if viewModel.isWorkoutComplete {
            PrimaryButton("Finish workout", systemImage: "checkmark") {
                requestFinish()
            }
        }
    }

    /// A small optional RIR prompt. The next exercise stays usable while it shows.
    private func rirPrompt(exerciseID: String) -> some View {
        let name = viewModel.model.exercise(exerciseID)?.name ?? String(localized: "that exercise")
        return VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Last exercise")
            Text("How many more could you do on \(name)?")
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Your answer sets the next load. Skip it if you like.")
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Theme.Spacing.s) {
                ForEach(0...3, id: \.self) { value in
                    Button {
                        viewModel.answerRIR(value)
                    } label: {
                        Text(value == 3 ? "3+" : "\(value)")
                            .scaledFont(size: 17, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 44, height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                                    .fill(Theme.track)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(rirLabel(value)))
                }
                Spacer(minLength: Theme.Spacing.xs)
                Button("Skip") {
                    viewModel.answerRIR(nil)
                }
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Skip this question"))
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(radius: Theme.Radius.card)
    }

    private var setUndoRow: some View {
        HStack(spacing: Theme.Spacing.s) {
            Text("Set removed")
                .scaledFont(size: 14, weight: .medium)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Theme.Spacing.s)
            Button("Undo") {
                viewModel.undoDeleteSet()
            }
            .scaledFont(size: 15, weight: .semibold)
            .foregroundStyle(Theme.accentText)
            .frame(minHeight: 44)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.xs)
        .cardSurface(elevated: false)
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
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
            Button("Close") {
                dismiss()
            }
            .scaledFont(size: 15, weight: .semibold)
            .foregroundStyle(Theme.accentText)
            .frame(minHeight: 44)
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.Spacing.xl)
    }

    // MARK: Finish and edit sheets

    private var editingSetBinding: Binding<Bool> {
        Binding(
            get: { viewModel.editingSetIndex != nil },
            set: { isPresented in
                if !isPresented { viewModel.cancelEditingLoggedSet() }
            }
        )
    }

    private var finishTitle: String {
        finishPrompt == .discard
            ? String(localized: "Discard this workout?")
            : String(localized: "Finish this workout?")
    }

    private var finishMessage: String {
        finishPrompt == .discard
            ? String(localized: "No sets are logged yet. Discarding removes the workout.")
            : String(localized: "Some exercises are still left. Everything you logged is saved.")
    }

    private func requestFinish() {
        switch viewModel.finishCheck {
        case .ready:
            performFinish()
        case .confirmEarly:
            finishPrompt = .early
        case .confirmDiscard:
            finishPrompt = .discard
        }
    }

    private func performFinish() {
        guard !isFinishing else { return }
        isFinishing = true
        finishPrompt = nil
        viewModel.finish()
        if viewModel.summary == nil && viewModel.errorMessage == nil {
            dismiss()
        }
        isFinishing = false
    }

    private func discardWorkout() {
        finishPrompt = nil
        if viewModel.discard() {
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
                        .scaledFont(size: 15, weight: .medium)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(Theme.Spacing.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardSurface()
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
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .sheetStyle()
    }

    @ViewBuilder private var alternativesSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Swap for today")
            if let errorMessage {
                Text(errorMessage)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let alternatives = model.trainingAlternatives(to: exerciseID)
            if alternatives.isEmpty {
                Text("No other safe exercise for this movement today. Skip this one and go on with the rest.")
                    .scaledFont(size: 15, weight: .regular)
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
                    .scaledFont(size: 15, weight: .semibold)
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
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                Text("\(exercise.primary.title) · \(exercise.loadType.title)")
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                Text(exercise.cue)
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Spacing.s)
            Image(systemName: "arrow.left.arrow.right")
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .frame(width: 32, height: 32)
                .background(Theme.track, in: Circle())
                .accessibilityHidden(true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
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
