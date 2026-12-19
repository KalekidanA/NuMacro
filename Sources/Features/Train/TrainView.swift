// Sources/Features/Train/TrainView.swift — Train tab: the next workout, its exercises and the other days of the week.
//
// 1. Objective: see the next workout and start it.
// 2. Most important: the exercises for the next workout with target sets, reps and loads.
// 3. Primary action: Start workout, or Continue workout while one is running.
// 4. Removed: workout history and charts; the workout logger opens full screen from Start or Continue.
// 5. Feedback: starting or continuing opens the logger, the card shows the running workout, and swaps show right away.
import NuMacroKit
import SwiftUI

struct TrainView: View {
    @Environment(AppModel.self) private var model
    @State private var sheetTarget: SheetTarget?
    @State private var pendingSwapID: String?
    @State private var showingDiscardConfirmation = false
    @State private var showingWorkout = false
    @State private var errorMessage: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum SheetTarget: Identifiable {
        case card(String)
        case swap(String)

        var id: String {
            switch self {
            case .card(let exerciseID): "card-\(exerciseID)"
            case .swap(let exerciseID): "swap-\(exerciseID)"
            }
        }

        var exerciseID: String {
            switch self {
            case .card(let exerciseID), .swap(let exerciseID): exerciseID
            }
        }
    }

    private var now: Date { .now }

    var body: some View {
        ScrollView {
            VStack(spacing: -Theme.Radius.sheet) {
                hero
                sheetContent
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $sheetTarget, onDismiss: {
            if let pendingSwapID {
                self.pendingSwapID = nil
                sheetTarget = .swap(pendingSwapID)
            }
        }) { target in
            switch target {
            case .card(let exerciseID):
                ExerciseCard(exerciseID: exerciseID, onSwap: {
                    pendingSwapID = exerciseID
                })
                .environment(model)
            case .swap(let exerciseID):
                SwapExerciseSheet(exerciseID: exerciseID)
                    .environment(model)
            }
        }
        .fullScreenCover(isPresented: $showingWorkout) {
            WorkoutView()
                .environment(model)
        }
        .confirmationDialog(
            "Discard this workout?",
            isPresented: $showingDiscardConfirmation,
            titleVisibility: .visible
        ) {
            Button("Discard workout", role: .destructive) {
                discardWorkout()
            }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("This removes the workout and any sets you logged in it.")
        }
    }

    // MARK: Hero

    private var program: Program? {
        model.program(on: now)
    }

    private var nextDay: ProgramDay? {
        model.nextWorkoutDay(on: now)
    }

    private var activeWorkout: Workout? {
        model.activeWorkout
    }

    private var hero: some View {
        HeroHeader(
            title: LocalizedStringKey(activeWorkout?.kind.title ?? nextDay?.kind.title ?? String(localized: "Train")),
            subtitle: LocalizedStringKey(program?.split.title ?? String(localized: "Your program")),
            badge: positionText.map { LocalizedStringKey($0) }, // dynamic position string
            imageName: HeroImage.name(for: activeWorkout?.kind ?? nextDay?.kind),
            fallbackImageName: HeroImage.name(for: .train),
            height: 300,
            overlap: Theme.Radius.sheet
        )
    }

    private var positionText: String? {
        guard let nextDay, let program, !program.days.isEmpty else { return nil }
        return TrainingText.workoutPosition(index: nextDay.index, count: program.days.count)
    }

    // MARK: Sheet

    private var sheetContent: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            if showsReturnNote {
                returnNote
            }
            primarySection
            if let active = activeWorkout {
                activeSection(active)
            } else if let day = nextDay {
                nextSection(day)
            } else {
                emptyState
            }
            otherDaysSection
        }
        .padding(.top, Theme.Spacing.xxl + 8)
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.xxl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: Theme.Radius.sheet,
                topTrailingRadius: Theme.Radius.sheet,
                style: .continuous
            )
            .fill(Theme.background)
        )
        .motion(model.dataRevision, Motion.smooth)
    }

    private var showsReturnNote: Bool {
        TrainingText.isReturningAfterGap(
            lastFinished: model.workouts.last?.finishedAt,
            today: now,
            calendar: model.calendar
        )
    }

    private var returnNote: some View {
        Text("Picking up where you left off. Loads are a little lighter today.")
            .scaledFont(size: 15, weight: .medium)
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

    private var primaryTitle: LocalizedStringKey {
        activeWorkout == nil ? "Start workout" : "Continue workout"
    }

    private var primarySection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            PrimaryButton(primaryTitle, systemImage: "play.fill", action: startOrContinue)
            if let errorMessage {
                Text(errorMessage)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var emptyState: some View {
        Text("No exercises are planned yet. Check your training answers in Settings.")
            .scaledFont(size: 15, weight: .regular)
            .foregroundStyle(Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Workouts

    private var units: UnitSystem {
        model.profile?.unitSystem ?? .regionDefault()
    }

    private func rows(for planned: [PlannedExercise], on date: Date) -> [WorkoutDayCard.Row] {
        planned.compactMap { plannedExercise in
            guard let exercise = model.exercise(plannedExercise.exerciseID) else { return nil }
            let target = model.setTarget(for: plannedExercise, on: date)
            let detail = TrainingText.targetLine(
                target: target,
                prescription: plannedExercise.prescription,
                exercise: exercise,
                units: units
            )
            return WorkoutDayCard.Row(id: plannedExercise.exerciseID, name: exercise.name, detail: detail)
        }
    }

    private func exerciseCount(_ count: Int) -> String {
        count == 1 ? String(localized: "1 exercise") : String(localized: "\(count) exercises")
    }

    private func nextSection(_ day: ProgramDay) -> some View {
        let dayRows = rows(for: day.exercises, on: now)
        return WorkoutDayCard(
            title: day.kind.title,
            subtitle: exerciseCount(dayRows.count),
            rows: dayRows,
            onOpen: { openCard($0) },
            onSwap: { openSwap($0) }
        )
    }

    private func activeSection(_ workout: Workout) -> some View {
        let dayRows = rows(for: workout.planned, on: now)
        return VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            WorkoutDayCard(
                title: workout.kind.title,
                subtitle: String(localized: "In progress"),
                rows: dayRows,
                onOpen: { openCard($0) },
                onSwap: { openSwap($0) }
            )
            Button {
                showingDiscardConfirmation = true
            } label: {
                Text("Discard workout")
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var otherDaysSection: some View {
        if !otherDays.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                SectionLabel("Other days")
                ForEach(otherDays, id: \.index) { day in
                    WorkoutDayCard(
                        title: day.kind.title,
                        subtitle: exerciseCount(day.exercises.count),
                        rowsProvider: { rows(for: day.exercises, on: now) },
                        isCollapsible: true,
                        onOpen: { openCard($0) }
                    )
                }
            }
        }
    }

    private var otherDays: [ProgramDay] {
        guard let program else { return [] }
        let currentIndex = activeWorkout?.dayIndex ?? nextDay?.index
        return program.days.filter { $0.index != currentIndex }
    }

    // MARK: Actions

    private func startOrContinue() {
        errorMessage = nil
        do {
            if model.activeWorkout == nil {
                try model.startWorkout(now: now)
            }
            guard model.activeWorkout != nil else { return }
            showingWorkout = true
        } catch {
            errorMessage = String(localized: "We couldn't start your workout. Please try again.")
        }
    }

    private func discardWorkout() {
        errorMessage = nil
        do {
            try model.discardWorkout()
        } catch {
            errorMessage = String(localized: "We couldn't discard your workout. Please try again.")
        }
    }

    private func openCard(_ exerciseID: String) {
        sheetTarget = .card(exerciseID)
    }

    private func openSwap(_ exerciseID: String) {
        sheetTarget = .swap(exerciseID)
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
        goal: .buildMuscle,
        pace: .standard,
        targetWeightKg: 86,
        startDate: now
    )
    try? model.completeOnboarding(profile, termsVersion: "1.0", now: now)
    return model
}

#Preview("Light") {
    if let model = previewModel() {
        TrainView()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = previewModel() {
        TrainView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
