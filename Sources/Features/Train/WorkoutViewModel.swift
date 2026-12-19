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
    /// Load times reps across every loaded set, in kg.
    let volumeKg: Double
    let records: [PersonalRecord]
}

/// What tapping Finish should do right now.
enum FinishCheck: Equatable, Sendable {
    /// Every exercise is done, so finish right away.
    case ready
    /// Some sets are logged, but exercises are still left: ask before finishing early.
    case confirmEarly
    /// Nothing is logged yet: ask before discarding the workout.
    case confirmDiscard
}

@MainActor
@Observable
final class WorkoutViewModel {
    /// Taps on the set tick within this many seconds are treated as one tap.
    static let logCooldown: TimeInterval = 0.6
    static let undoDuration: Duration = .seconds(5)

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
    /// The logged set open in the edit sheet, from 0.
    private(set) var editingSetIndex: Int?
    /// The last removed set, while Undo is still offered.
    private(set) var deletedSetUndo: DeletedSet?

    /// Editable values for the current set, in the chosen unit.
    var loadInput = ""
    var repsInput = ""
    /// Editable values while a logged set is open in the edit sheet.
    var editLoadInput = ""
    var editRepsInput = ""

    @ObservationIgnored private var lastLoggedAt: Date?
    @ObservationIgnored private var undoTask: Task<Void, Never>?
    @ObservationIgnored private var targetCache: [TargetCacheKey: SetTarget] = [:]
    @ObservationIgnored private var targetCacheRevision = -1

    init(model: AppModel, now: @escaping () -> Date = { .now }) {
        self.model = model
        self.now = now
        self.restTimer = RestTimer(now: now, endsAt: model.restEndsAt, onChange: { [weak model] date in
            model?.restTimerChanged(to: date)
        })
        restorePosition()
        restorePendingRIR()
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

    var pendingRIRExerciseName: String? {
        pendingRIRExerciseID.flatMap { model.exercise($0)?.name }
    }

    var isWorkoutComplete: Bool {
        !planned.isEmpty && planned.allSatisfy(isDone)
    }

    var hasLoggedAnySet: Bool {
        model.activeWorkout?.logged.contains { !$0.sets.isEmpty } ?? false
    }

    /// What Finish should do: confirm when nothing is logged or exercises remain, else finish right away.
    var finishCheck: FinishCheck {
        guard hasLoggedAnySet else { return .confirmDiscard }
        return isWorkoutComplete ? .ready : .confirmEarly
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

    /// One tap on the set tick. Ignores quick repeat taps so one set is never logged twice.
    @discardableResult
    func tickCurrentSet() -> Bool {
        let date = now()
        if let lastLoggedAt, date.timeIntervalSince(lastLoggedAt) < Self.logCooldown { return false }
        guard logSet() else { return false }
        lastLoggedAt = date
        return true
    }

    /// Saves the current set. Returns false when the typed values need fixing or saving failed.
    @discardableResult
    func logSet() -> Bool {
        errorMessage = nil
        guard !isExerciseComplete,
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
        } else {
            if planned.prescription.targetRIR != nil {
                // The RIR question stays available as a small inline prompt; it never blocks the next exercise.
                pendingRIRExerciseID = planned.exerciseID
                model.setPendingRIR(planned.exerciseID)
            }
            advance(after: planned.exerciseID)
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
        // The logger already moved on when the last set was logged, so answering never changes the exercise
        // or the values typed for the next set.
        clearPendingRIR()
    }

    // MARK: Editing and deleting logged sets

    func beginEditingLoggedSet(at index: Int) {
        guard loggedSets.indices.contains(index) else { return }
        errorMessage = nil
        let set = loggedSets[index]
        editingSetIndex = index
        if showsLoad, let kg = set.loadKg {
            editLoadInput = Self.text(for: UnitConverter.displayWeight(kg: kg, in: units))
        } else {
            editLoadInput = ""
        }
        editRepsInput = String(set.reps)
    }

    func cancelEditingLoggedSet() {
        editingSetIndex = nil
        errorMessage = nil
    }

    func adjustEditLoad(by direction: Int) {
        guard showsLoad, let index = editingSetIndex, loggedSets.indices.contains(index) else { return }
        let step = max(loadStep, 0.5)
        let current: Double
        if let typed = Self.number(from: editLoadInput) {
            current = typed
        } else if let kg = loggedSets[index].loadKg {
            current = UnitConverter.weight(kg: kg, in: units)
        } else {
            current = 0
        }
        let next = max(step, current + Double(direction) * step)
        editLoadInput = Self.text(for: next)
    }

    func adjustEditReps(by direction: Int) {
        guard let index = editingSetIndex, loggedSets.indices.contains(index) else { return }
        let current = Int(editRepsInput.trimmingCharacters(in: .whitespacesAndNewlines)) ?? loggedSets[index].reps
        let next = max(1, current + direction * repsStep)
        editRepsInput = String(next)
    }

    /// Saves the open logged set with its new load and reps.
    @discardableResult
    func saveEditedSet() -> Bool {
        errorMessage = nil
        guard let index = editingSetIndex,
              let planned = currentPlanned,
              let exercise = currentExercise else { return false }

        let loadKg: Double?
        if showsLoad {
            guard let typed = Self.number(from: editLoadInput), typed > 0 else {
                errorMessage = units == .metric
                    ? String(localized: "Enter a load in kg.")
                    : String(localized: "Enter a load in lb.")
                return false
            }
            loadKg = UnitConverter.kg(fromDisplay: typed, in: units)
        } else {
            loadKg = nil
        }

        guard let reps = Int(editRepsInput.trimmingCharacters(in: .whitespacesAndNewlines)), reps > 0 else {
            errorMessage = exercise.isTimed
                ? String(localized: "Enter the seconds for this set.")
                : String(localized: "Enter the reps for this set.")
            return false
        }

        do {
            try model.updateSet(
                LoggedSet(loadKg: loadKg, reps: reps),
                at: index,
                exerciseID: planned.exerciseID,
                now: now()
            )
        } catch {
            logger.error("Set not updated: \(error.localizedDescription)")
            errorMessage = String(localized: "We couldn't save that set. Please try again.")
            return false
        }
        editingSetIndex = nil
        refreshInputs()
        return true
    }

    /// Deletes the open logged set, offering Undo for a few seconds.
    @discardableResult
    func deleteEditingSet() -> Bool {
        errorMessage = nil
        guard let index = editingSetIndex, let planned = currentPlanned else { return false }
        do {
            guard let removed = try model.deleteSet(at: index, exerciseID: planned.exerciseID) else { return false }
            editingSetIndex = nil
            deletedSetUndo = removed
            scheduleUndoExpiry(for: removed)
            refreshInputs()
            return true
        } catch {
            logger.error("Set not deleted: \(error.localizedDescription)")
            errorMessage = String(localized: "We couldn't delete that set. Please try again.")
            return false
        }
    }

    /// Puts the last removed set back where it was.
    func undoDeleteSet() {
        guard let removed = deletedSetUndo else { return }
        errorMessage = nil
        do {
            try model.restoreSet(removed)
        } catch {
            logger.error("Set not restored: \(error.localizedDescription)")
            errorMessage = String(localized: "We couldn't put that set back. Please try again.")
            return
        }
        undoTask?.cancel()
        deletedSetUndo = nil
        refreshInputs()
    }

    private func scheduleUndoExpiry(for removed: DeletedSet) {
        undoTask?.cancel()
        undoTask = Task { [weak self] in
            try? await Task.sleep(for: Self.undoDuration)
            guard !Task.isCancelled else { return }
            if self?.deletedSetUndo == removed { self?.deletedSetUndo = nil }
        }
    }

    // MARK: Swaps

    /// "This hurts": replaces the exercise in the running workout only. Sets logged for the old one stay.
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
        clearPendingRIR()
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
        clearPendingRIR()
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
        let volume = Self.volumeKg(of: active.logged) { model.exercise($0)?.isTimed ?? false }
        let finishedAt = now()
        do {
            let records = try model.finishWorkout(now: finishedAt)
            restTimer.skip()
            clearPendingRIR()
            clearEditingAndUndo()
            guard setsDone > 0 else { return nil }
            Task { await model.saveWorkoutsToHealth() }
            let summary = WorkoutSummary(
                kind: active.kind,
                setsDone: setsDone,
                exercisesDone: exercisesDone,
                plannedExercises: active.planned.count,
                duration: max(0, finishedAt.timeIntervalSince(active.startedAt)),
                volumeKg: volume,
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

    /// Discards the running workout without counting it.
    @discardableResult
    func discard() -> Bool {
        errorMessage = nil
        guard model.activeWorkout != nil else { return true }
        do {
            try model.discardWorkout()
        } catch {
            logger.error("Workout not discarded: \(error.localizedDescription)")
            errorMessage = String(localized: "We couldn't discard your workout. Please try again.")
            return false
        }
        restTimer.skip()
        clearPendingRIR()
        clearEditingAndUndo()
        return true
    }

    // MARK: Helpers

    /// Load times reps across loaded sets, skipping timed holds where reps are seconds.
    static func volumeKg(of logged: [LoggedExercise], isTimed: (String) -> Bool) -> Double {
        logged.reduce(0) { total, log in
            guard !isTimed(log.exerciseID) else { return total }
            return total + log.sets.reduce(0) { $0 + ($1.loadKg ?? 0) * Double($1.reps) }
        }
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

    /// Brings back the RIR prompt after a relaunch when the exercise still has its logged sets.
    private func restorePendingRIR() {
        guard let id = model.pendingRIRExerciseID else { return }
        let stillWaiting = model.activeWorkout?.planned.contains { $0.exerciseID == id } == true
            && (model.activeWorkout?.log(for: id)?.sets.isEmpty == false)
        if stillWaiting {
            pendingRIRExerciseID = id
        } else {
            model.setPendingRIR(nil)
        }
    }

    private func clearPendingRIR() {
        pendingRIRExerciseID = nil
        model.setPendingRIR(nil)
    }

    private func clearEditingAndUndo() {
        editingSetIndex = nil
        undoTask?.cancel()
        deletedSetUndo = nil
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
