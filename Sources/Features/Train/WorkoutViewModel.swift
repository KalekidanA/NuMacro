// Sources/Features/Train/WorkoutViewModel.swift — workout logger logic: sets, rest, RIR, swaps and finishing.
import Foundation
import NuMacroKit
import Observation
import OSLog

/// Plain values shown on the workout summary screen.
struct WorkoutSummary: Equatable, Sendable {
    let kind: DayKind
    let setsDone: Int
    let exercisesDone: Int
    let plannedExercises: Int
    let duration: TimeInterval
    let records: [PersonalRecord]
}

@MainActor
@Observable
final class WorkoutViewModel {
    @ObservationIgnored let model: AppModel
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored let restTimer: RestTimer
    @ObservationIgnored private let logger = Logger(subsystem: "com.upbeamtech.numacro", category: "workout")

    /// The exercise on screen, from 0.
    private(set) var exerciseIndex = 0
    /// The exercise waiting for the "How many more could you do?" answer.
    private(set) var pendingRIRExerciseID: String?
    private(set) var summary: WorkoutSummary?
    private(set) var errorMessage: String?

    /// Editable values for the current set, in the chosen unit.
    var loadInput = ""
    var repsInput = ""

    @ObservationIgnored private var targetCache: [TargetCacheKey: SetTarget] = [:]
    @ObservationIgnored private var targetCacheRevision = -1

    init(model: AppModel, now: @escaping () -> Date = { .now }) {
        self.model = model
        self.now = now
        self.restTimer = RestTimer(now: now)
        restorePosition()
        refreshInputs()
    }

    // MARK: Current exercise

    var planned: [PlannedExercise] {
        model.activeWorkout?.planned ?? []
    }

    var currentPlanned: PlannedExercise? {
        planned.indices.contains(exerciseIndex) ? planned[exerciseIndex] : nil
    }

    var currentExercise: Exercise? {
        currentPlanned.flatMap { model.exercise($0.exerciseID) }
    }

    var currentTarget: SetTarget? {
        guard let currentPlanned else { return nil }
        return target(for: currentPlanned)
    }

    /// Resolves a target once per workout revision, day and prescription.
    private func target(for planned: PlannedExercise) -> SetTarget? {
        let revision = model.dataRevision
        if targetCacheRevision != revision {
            targetCache.removeAll(keepingCapacity: true)
            targetCacheRevision = revision
        }
        let today = now()
        let key = TargetCacheKey(revision: revision, today: today, planned: planned, calendar: model.calendar)
        if let cached = targetCache[key] { return cached }
        let resolved = model.setTarget(for: planned, on: today)
        if let resolved { targetCache[key] = resolved }
        return resolved
    }

    var units: UnitSystem {
        model.profile?.unitSystem ?? .regionDefault()
    }

    /// Bodyweight and band exercises have no load to type.
    var showsLoad: Bool {
        guard let exercise = currentExercise else { return false }
        return exercise.loadType.stepKg > 0
    }

    var isTimed: Bool {
        currentExercise?.isTimed ?? false
    }

    var loggedSets: [LoggedSet] {
        guard let id = currentPlanned?.exerciseID else { return [] }
        return model.activeWorkout?.log(for: id)?.sets ?? []
    }

    var totalSets: Int {
        currentPlanned.map(plannedSets) ?? 0
    }

    /// Sets to do today. One fewer than the prescription in a deload week.
    private func plannedSets(_ planned: PlannedExercise) -> Int {
        target(for: planned)?.sets ?? planned.prescription.sets
    }

    private func isDone(_ planned: PlannedExercise) -> Bool {
        loggedSetCount(for: planned) >= plannedSets(planned)
    }

    /// The set being logged, starting at 1.
    var setNumber: Int {
        loggedSets.count + 1
    }

    var isExerciseComplete: Bool {
        currentPlanned != nil && loggedSets.count >= totalSets
    }

    var isAskingRIR: Bool {
        pendingRIRExerciseID != nil
    }

    var isWorkoutComplete: Bool {
        !planned.isEmpty && planned.allSatisfy(isDone)
    }

    var exercisePositionText: String {
        guard !planned.isEmpty else { return String(localized: "Exercise") }
        let position = min(max(exerciseIndex + 1, 1), planned.count)
        return String(localized: "Exercise \(position) of \(planned.count)")
    }

    // MARK: Progress

    var totalPlannedSets: Int {
        planned.reduce(0) { $0 + plannedSets($1) }
    }

    var completedSets: Int {
        planned.reduce(0) { total, plannedExercise in
            total + min(loggedSetCount(for: plannedExercise), plannedSets(plannedExercise))
        }
    }

    var progress: Double {
        guard totalPlannedSets > 0 else { return 0 }
        return Double(completedSets) / Double(totalPlannedSets)
    }

    func loggedSetCount(for plannedExercise: PlannedExercise) -> Int {
        model.activeWorkout?.log(for: plannedExercise.exerciseID)?.sets.count ?? 0
    }

    // MARK: Set text

    /// "40 kg × 8 reps", "8 reps" or "30 s". Planned targets snap barbell and dumbbell pounds to 5;
    /// logged sets show the exact load the user entered.
    func setSummaryText(loadKg: Double?, reps: Int, snapsLoad: Bool = true) -> String {
        guard let exercise = currentExercise else { return "" }
        let repsText = exercise.isTimed ? String(localized: "\(reps) s") : String(localized: "\(reps) reps")
        guard showsLoad else { return repsText }
        let loadText: String
        if snapsLoad {
            loadText = TrainingText.loadText(kg: loadKg, exercise: exercise, units: units)
        } else if let loadKg {
            let shown = UnitConverter.displayWeight(kg: loadKg, in: units)
            loadText = "\(Self.text(for: shown)) \(units.weightUnit)"
        } else {
            loadText = TrainingText.loadText(kg: nil, exercise: exercise, units: units)
        }
        return "\(loadText) × \(repsText)"
    }

    var targetSummaryText: String {
        let reps = currentTarget?.reps ?? currentPlanned?.prescription.minReps ?? 0
        if let kg = loggedSets.last?.loadKg {
            return setSummaryText(loadKg: kg, reps: reps, snapsLoad: false)
        }
        return setSummaryText(loadKg: currentTarget?.loadKg, reps: reps)
    }

    // MARK: Inputs

    func refreshInputs() {
        guard let exercise = currentExercise else {
            loadInput = ""
            repsInput = ""
            return
        }
        if showsLoad, let kg = loggedSets.last?.loadKg {
            // Someone who changed the load keeps it for the next set.
            loadInput = Self.text(for: UnitConverter.displayWeight(kg: kg, in: units))
        } else if showsLoad, let kg = currentTarget?.loadKg {
            loadInput = Self.loadInputText(kg: kg, exercise: exercise, units: units)
        } else {
            loadInput = ""
        }
        repsInput = String(currentTarget?.reps ?? currentPlanned?.prescription.minReps ?? 0)
    }

    var loadStep: Double {
        guard let exercise = currentExercise else { return 1 }
        return units == .metric ? exercise.loadType.stepKg : 5
    }

    var repsStep: Int {
        isTimed ? 5 : 1
    }

    func adjustLoad(by direction: Int) {
        guard showsLoad else { return }
        let step = max(loadStep, 0.5)
        let current: Double
        if let typed = Self.number(from: loadInput) {
            current = typed
        } else if let kg = currentTarget?.loadKg {
            current = UnitConverter.weight(kg: kg, in: units)
        } else {
            current = 0
        }
        let next = max(step, current + Double(direction) * step)
        loadInput = Self.text(for: next)
    }

    func adjustReps(by direction: Int) {
        let current = Int(repsInput.trimmingCharacters(in: .whitespacesAndNewlines))
            ?? currentTarget?.reps
            ?? 1
        let next = max(1, current + direction * repsStep)
        repsInput = String(next)
    }

    // MARK: Logging sets

    /// Saves the current set. Returns false when the typed values need fixing or saving failed.
    @discardableResult
    func logSet() -> Bool {
        errorMessage = nil
        guard !isAskingRIR,
              let planned = currentPlanned,
              let exercise = currentExercise else { return false }

        let loadKg: Double?
        if showsLoad {
            guard let typed = Self.number(from: loadInput), typed > 0 else {
                errorMessage = units == .metric
                    ? String(localized: "Enter a load in kg.")
                    : String(localized: "Enter a load in lb.")
                return false
            }
            loadKg = UnitConverter.kg(fromDisplay: typed, in: units)
        } else {
            loadKg = nil
        }

        guard let reps = Int(repsInput.trimmingCharacters(in: .whitespacesAndNewlines)), reps > 0 else {
            errorMessage = exercise.isTimed
                ? String(localized: "Enter the seconds for this set.")
                : String(localized: "Enter the reps for this set.")
            return false
        }

        do {
            try model.logSet(
                LoggedSet(loadKg: loadKg, reps: reps),
                exerciseID: planned.exerciseID,
                now: now()
            )
        } catch {
            logger.error("Set not saved: \(error.localizedDescription)")
            errorMessage = String(localized: "We couldn't save that set. Please try again.")
            return false
        }

        restTimer.start(seconds: planned.prescription.restSeconds)
        if !isDone(planned) {
            refreshInputs()
        } else if planned.prescription.targetRIR == nil {
            // Timed exercises have no "more reps" to ask about.
            advance(after: planned.exerciseID)
        } else {
            pendingRIRExerciseID = planned.exerciseID
        }
        return true
    }

    /// Saves the answer after the last set. Nil skips the question.
    func answerRIR(_ rir: Int?) {
        guard let id = pendingRIRExerciseID else { return }
        errorMessage = nil
        do {
            try model.setRIR(rir, exerciseID: id)
        } catch {
            logger.error("RIR not saved: \(error.localizedDescription)")
            errorMessage = String(localized: "We couldn't save that answer. Please try again.")
            return
        }
        pendingRIRExerciseID = nil
        advance(after: id)
    }

    private func advance(after id: String) {
        let planned = planned
        if let currentIndex = planned.firstIndex(where: { $0.exerciseID == id }),
           currentIndex == exerciseIndex,
           let next = planned[(currentIndex + 1)...].firstIndex(where: { !isDone($0) }) {
            exerciseIndex = next
        }
        refreshInputs()
    }

    private func restorePosition() {
        let planned = planned
        guard !planned.isEmpty else {
            exerciseIndex = 0
            return
        }
        if let firstIncomplete = planned.firstIndex(where: { !isDone($0) }) {
            exerciseIndex = firstIncomplete
        } else {
            exerciseIndex = planned.count - 1
        }
    }

    // MARK: Swaps

    /// "This hurts": replaces the exercise in the running workout only.
    @discardableResult
    func swapToday(with replacementID: String) -> Bool {
        errorMessage = nil
        guard let planned = currentPlanned else { return false }
        do {
            try model.swapToday(planned.exerciseID, with: replacementID)
        } catch {
            logger.error("Exercise not swapped: \(error.localizedDescription)")
            errorMessage = String(localized: "We couldn't swap that exercise. Please try again.")
            return false
        }
        pendingRIRExerciseID = nil
        refreshInputs()
        return true
    }

    /// "This hurts" without a replacement: leaves the exercise out of the running workout.
    @discardableResult
    func skipToday() -> Bool {
        errorMessage = nil
        guard let planned = currentPlanned else { return false }
        do {
            try model.skipToday(planned.exerciseID)
        } catch {
            logger.error("Exercise not skipped: \(error.localizedDescription)")
            errorMessage = String(localized: "We couldn't skip that exercise. Please try again.")
            return false
        }
        pendingRIRExerciseID = nil
        restorePosition()
        refreshInputs()
        return true
    }

    // MARK: Finish

    /// Ends the workout and returns the summary. Finishing with no set discards it and returns nil.
    @discardableResult
    func finish() -> WorkoutSummary? {
        errorMessage = nil
        guard let active = model.activeWorkout else { return nil }
        let setsDone = active.logged.reduce(0) { $0 + $1.sets.count }
        let exercisesDone = active.planned.filter { active.log(for: $0.exerciseID) != nil }.count
        let finishedAt = now()
        do {
            let records = try model.finishWorkout(now: finishedAt)
            restTimer.skip()
            pendingRIRExerciseID = nil
            guard setsDone > 0 else { return nil }
            Task { await model.saveWorkoutsToHealth() }
            let summary = WorkoutSummary(
                kind: active.kind,
                setsDone: setsDone,
                exercisesDone: exercisesDone,
                plannedExercises: active.planned.count,
                duration: max(0, finishedAt.timeIntervalSince(active.startedAt)),
                records: records
            )
            self.summary = summary
            return summary
        } catch {
            logger.error("Workout not finished: \(error.localizedDescription)")
            errorMessage = String(localized: "We couldn't finish your workout. Please try again.")
            return nil
        }
    }

    // MARK: Formatting

    /// Text for a load field, in the chosen unit. In lb, barbell and dumbbell loads snap to the nearest 5 lb.
    static func loadInputText(kg: Double, exercise: Exercise, units: UnitSystem) -> String {
        let shown: Double
        switch units {
        case .metric:
            shown = UnitConverter.displayWeight(kg: kg, in: .metric)
        case .imperial:
            let pounds = UnitConverter.weight(kg: kg, in: .imperial)
            if exercise.loadType == .barbell || exercise.loadType == .dumbbell {
                shown = max(5, UnitConverter.roundToStep(pounds, step: 5))
            } else {
                shown = UnitConverter.roundHalfUp(pounds, decimals: 1)
            }
        }
        return text(for: shown)
    }

    /// A number with at most one decimal and no trailing ".0".
    static func text(for value: Double) -> String {
        let rounded = UnitConverter.roundHalfUp(value, decimals: 1)
        if rounded == rounded.rounded() {
            return String(format: "%.0f", rounded)
        }
        return String(format: "%.1f", rounded)
    }

    /// Reads a typed number, accepting a comma as the decimal mark.
    static func number(from text: String) -> Double? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }
}
