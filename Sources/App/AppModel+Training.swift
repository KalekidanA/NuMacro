// Sources/App/AppModel+Training.swift — the program, workouts and exercise swaps.
import Foundation
import NuMacroKit
import OSLog
import SwiftData

private let trainingLogger = Logger(subsystem: "com.upbeamtech.numacro", category: "training")

/// One removed set and where it sat, so Undo puts it back exactly.
struct DeletedSet: Equatable, Sendable {
    let exerciseID: String
    let index: Int
    let set: LoggedSet
    /// The exercise's log before the set was removed.
    let originalLog: LoggedExercise
}

extension AppModel {
    /// Every bundled exercise, sorted by id.
    static let catalog: [Exercise] = {
        do {
            return try ExerciseCatalog.load()
        } catch {
            trainingLogger.fault("Could not load exercises: \(error.localizedDescription)")
            return []
        }
    }()

    private static let exercisesByID = Dictionary(catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    /// Name, cue and load type of an exercise.
    func exercise(_ id: String) -> Exercise? { Self.exercisesByID[id] }

    // MARK: Program

    /// Built from the profile and swaps once and cached until either changes.
    func program(on today: Date = .now) -> Program? {
        guard let profile else { return nil }
        let program: Program
        if let cached = programCache, cached.profile == profile, cached.swaps == swaps {
            program = cached.program
        } else {
            program = ProgramBuilder.make(profile: profile, catalog: Self.catalog, swaps: swaps)
            programCache = ProgramCache(profile: profile, swaps: swaps, program: program)
        }
        guard isEasingIn(on: today) else { return program }
        return Program(split: program.split, days: program.days.map { day in
            ProgramDay(index: day.index, kind: day.kind, exercises: day.exercises.map {
                PlannedExercise(exerciseID: $0.exerciseID, prescription: easedIn($0.prescription))
            })
        })
    }

    /// The day after the last finished workout, whatever the date, so a missed day never creates a backlog.
    func nextWorkoutDay(on today: Date = .now) -> ProgramDay? {
        guard let days = program(on: today)?.days, !days.isEmpty else { return nil }
        guard let last = workouts.last else { return days[0] }
        return days[(last.dayIndex + 1) % days.count]
    }

    /// Load, reps and sets for an exercise, from what was logged in finished workouts.
    /// Cached per data revision, day and prescription, so views can read it while drawing.
    func setTarget(for planned: PlannedExercise, on today: Date = .now) -> SetTarget? {
        guard let profile, let currentWeightKg, let exercise = exercise(planned.exerciseID) else { return nil }
        let revision = dataRevision
        if targetCacheRevision != revision {
            targetCache.removeAll(keepingCapacity: true)
            targetCacheRevision = revision
        }
        let key = TargetCacheKey(revision: revision, today: today, planned: planned, calendar: calendar)
        if let cached = targetCache[key] { return cached }
        let target = Progression.next(
            exercise: exercise,
            prescription: planned.prescription,
            history: workouts.compactMap { $0.log(for: planned.exerciseID) },
            bodyWeightKg: currentWeightKg,
            today: today,
            isDeload: activeWorkout?.isDeload ?? isDeloadWeek(on: today),
            calendar: calendar,
            experience: profile.experience
        )
        targetCache[key] = target
        return target
    }

    /// Counted from the first workout, not the plan start, because a new goal doesn't undo training weeks.
    func isDeloadWeek(on today: Date = .now) -> Bool {
        guard let first = workouts.first else { return false }
        return Deload.isDeload(
            programStart: first.startedAt,
            sessions: workouts.map(\.startedAt),
            today: today,
            calendar: calendar
        )
    }

    /// A beginner's first 14 days of training, counted from the first finished workout.
    private func isEasingIn(on today: Date) -> Bool {
        guard profile?.experience == .beginner else { return false }
        guard let first = workouts.first else { return true }
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: first.startedAt),
            to: calendar.startOfDay(for: today)
        ).day ?? 0
        return days < 14
    }

    private func easedIn(_ full: Prescription) -> Prescription {
        Prescription(
            sets: max(full.sets - 1, 2),
            minReps: full.minReps,
            maxReps: full.maxReps,
            targetRIR: full.targetRIR,
            restSeconds: full.restSeconds
        )
    }

    // MARK: Workouts

    /// Starts the next workout. Does nothing when one is already running.
    func startWorkout(now: Date = .now) throws {
        guard activeWorkout == nil, let day = nextWorkoutDay(on: now) else { return }
        let workout = Workout(
            id: UUID(),
            startedAt: now,
            dayIndex: day.index,
            payload: Workout.Payload(kind: day.kind, isDeload: isDeloadWeek(on: now), planned: day.exercises)
        )
        try commit({ context.insert(try WorkoutRecord(workout)) }, reload: .workouts)
        setPendingRIR(nil)
    }

    /// Saves one finished set right away, so closing the app loses nothing.
    func logSet(_ set: LoggedSet, exerciseID: String, now: Date = .now) throws {
        try updateActiveWorkout { workout in
            if let index = workout.logged.firstIndex(where: { $0.exerciseID == exerciseID }) {
                workout.payload.logged[index].sets.append(set)
                workout.payload.logged[index].date = now
            } else if let planned = workout.planned.first(where: { $0.exerciseID == exerciseID }) {
                workout.payload.logged.append(LoggedExercise(
                    exerciseID: exerciseID,
                    date: now,
                    minReps: planned.prescription.minReps,
                    maxReps: planned.prescription.maxReps,
                    sets: [set],
                    isDeload: workout.isDeload
                ))
            }
        }
    }

    /// Saves how many more reps were possible. Needs at least one logged set.
    func setRIR(_ rir: Int?, exerciseID: String) throws {
        try updateActiveWorkout { workout in
            guard let index = workout.logged.firstIndex(where: { $0.exerciseID == exerciseID }) else { return }
            workout.payload.logged[index].rir = rir
        }
    }

    /// Fixes a logged set in place (load or reps).
    func updateSet(_ set: LoggedSet, at index: Int, exerciseID: String, now: Date = .now) throws {
        try updateActiveWorkout { workout in
            guard let logIndex = workout.logged.firstIndex(where: { $0.exerciseID == exerciseID }),
                  workout.payload.logged[logIndex].sets.indices.contains(index) else { return }
            workout.payload.logged[logIndex].sets[index] = set
            workout.payload.logged[logIndex].date = now
        }
    }

    /// Removes one logged set. Taking the last set of an exercise drops its log entry,
    /// so the exercise counts as unfinished again. Returns what was removed for Undo.
    @discardableResult
    func deleteSet(at index: Int, exerciseID: String) throws -> DeletedSet? {
        guard let original = activeWorkout?.log(for: exerciseID),
              original.sets.indices.contains(index) else { return nil }
        let removed = DeletedSet(
            exerciseID: exerciseID,
            index: index,
            set: original.sets[index],
            originalLog: original
        )
        try updateActiveWorkout { workout in
            guard let logIndex = workout.logged.firstIndex(where: { $0.exerciseID == exerciseID }) else { return }
            workout.payload.logged[logIndex].sets.remove(at: index)
            if workout.payload.logged[logIndex].sets.isEmpty {
                workout.payload.logged.remove(at: logIndex)
            }
        }
        return removed
    }

    /// Puts a removed set back in its old place with the same RIR.
    func restoreSet(_ removed: DeletedSet) throws {
        try updateActiveWorkout { workout in
            if let logIndex = workout.logged.firstIndex(where: { $0.exerciseID == removed.exerciseID }) {
                let position = min(max(removed.index, 0), workout.payload.logged[logIndex].sets.count)
                workout.payload.logged[logIndex].sets.insert(removed.set, at: position)
            } else {
                workout.payload.logged.append(removed.originalLog)
            }
        }
    }

    // MARK: Rest timer

    /// Saves the rest-timer end and refreshes the local notification.
    func restTimerChanged(to date: Date?) {
        storeRestEnd(date)
        restNotificationTask?.cancel()
        let clock = Date.now
        restNotificationTask = Task { [weak self] in
            await self?.syncRestNotification(endsAt: date, now: clock)
        }
    }

    /// Saves the rest-timer end and waits for the notification to be set or cancelled. Used by tests.
    func setRestEnd(_ date: Date?, now: Date = .now) async {
        storeRestEnd(date)
        restNotificationTask?.cancel()
        await syncRestNotification(endsAt: date, now: now)
    }

    /// Cancels any old rest notification and sets one for the end time when notifications are allowed.
    func syncRestNotification(endsAt: Date?, now: Date = .now) async {
        await scheduler.cancel(ids: [ReminderCatalog.restTimerID])
        guard let endsAt, endsAt > now else { return }
        guard await scheduler.permission() == .allowed else { return }
        await scheduler.schedule([ReminderRequest(
            id: ReminderCatalog.restTimerID,
            title: ReminderText.restDoneTitle,
            body: ReminderText.restDoneBody,
            trigger: .once(date: endsAt)
        )])
    }

    /// Remembers the exercise waiting for an RIR answer so relaunch shows the prompt again.
    func setPendingRIR(_ exerciseID: String?) {
        pendingRIRExerciseID = exerciseID
        if let exerciseID {
            defaults.set(exerciseID, forKey: Key.pendingRIR)
        } else {
            defaults.removeObject(forKey: Key.pendingRIR)
        }
    }

    private func storeRestEnd(_ date: Date?) {
        restEndsAt = date
        if let date {
            defaults.set(date.timeIntervalSince1970, forKey: Key.restEndsAt)
        } else {
            defaults.removeObject(forKey: Key.restEndsAt)
        }
    }

    private func clearRestTimerIfNeeded() {
        guard restEndsAt != nil else { return }
        restTimerChanged(to: nil)
    }

    /// Finishes the running workout and returns its new records. Without a single logged set it is discarded,
    /// so it doesn't count as training.
    @discardableResult
    func finishWorkout(now: Date = .now) throws -> [PersonalRecord] {
        guard let active = activeWorkout else { return [] }
        guard !active.logged.isEmpty else {
            try discardWorkout()
            return []
        }
        let records = PersonalRecords.new(in: active.logged, previous: workouts.flatMap(\.logged))
        try updateActiveWorkout { $0.finishedAt = now }
        setPendingRIR(nil)
        clearRestTimerIfNeeded()
        return records
    }

    func discardWorkout() throws {
        guard let record = try activeRecord() else { return }
        try commit({ context.delete(record) }, reload: .workouts)
        setPendingRIR(nil)
        clearRestTimerIfNeeded()
    }

    private func activeRecord() throws -> WorkoutRecord? {
        try context.fetch(FetchDescriptor<WorkoutRecord>(predicate: #Predicate { $0.finishedAt == nil })).first
    }

    private func updateActiveWorkout(_ change: (inout Workout) -> Void) throws {
        guard var workout = activeWorkout, let record = try activeRecord() else { return }
        change(&workout)
        guard workout != activeWorkout else { return }
        try commit({ try record.update(workout) }, reload: .workouts)
    }

    /// Takes an exercise out of the running workout only. Sets already logged for it are kept.
    func skipToday(_ exerciseID: String) throws {
        try updateActiveWorkout { workout in
            workout.payload.planned.removeAll { $0.exerciseID == exerciseID }
        }
    }

    // MARK: Apple Health

    /// Saves every finished workout that isn't in Apple Health yet. Call it when a workout ends: people who
    /// connected before workouts existed see Apple's permission sheet then, once.
    func saveWorkoutsToHealth() async {
        guard healthStatus == .connected else { return }
        do {
            let unsaved = try context.fetch(FetchDescriptor<WorkoutRecord>(
                predicate: #Predicate { $0.finishedAt != nil && $0.healthKitUUID == nil },
                sortBy: [SortDescriptor(\.startedAt)]
            )).compactMap { try Self.healthWorkout($0.workout) }
            guard !unsaved.isEmpty, try await health.canSaveWorkouts() else { return }
            for workout in unsaved {
                // Data may have been deleted while waiting.
                guard healthStatus == .connected else { return }
                let uuid = try await health.saveWorkout(workout)
                let id = workout.id
                try commit({
                    try context.fetch(FetchDescriptor<WorkoutRecord>(predicate: #Predicate { $0.id == id }))
                        .first?.healthKitUUID = uuid
                }, reload: [])
            }
        } catch {
            // The workout is safe in the app. The next finished workout tries again.
            trainingLogger.error("Workout not saved to Apple Health: \(error.localizedDescription)")
        }
    }

    /// Ends soon after the last set, so a workout someone forgot to finish doesn't add hours of exercise.
    /// Nil when it still spans over 6 hours, like one continued the next day.
    private static func healthWorkout(_ workout: Workout) -> HealthWorkout? {
        guard let finishedAt = workout.finishedAt, let lastSet = workout.logged.map(\.date).max() else { return nil }
        let end = min(finishedAt, lastSet.addingTimeInterval(10 * 60))
        let duration = end.timeIntervalSince(workout.startedAt)
        guard duration > 0, duration <= 6 * 3_600 else { return nil }
        return HealthWorkout(id: workout.id, start: workout.startedAt, end: end)
    }

    // MARK: Progress

    /// Share of planned workouts done since the plan started. Nil until it can be judged.
    func trainingAdherence(on today: Date = .now) -> Double? {
        guard let profile, let program = program(on: today) else { return nil }
        return StrengthProjection.adherence(
            workouts: workouts.map(\.startedAt),
            planStart: profile.startDate,
            workoutsPerWeek: program.days.count,
            today: today,
            calendar: calendar
        )
    }

    /// Sets, levels and up to three lines for the muscles trained this week (Monday to Sunday).
    /// Nil until a profile and program exist.
    func weeklyMuscleSummary(on today: Date = .now) -> WeeklyMuscleSummary? {
        let key = CacheKey(revision: dataRevision, dayKey: dayCacheKey(for: today))
        if let cached = muscleSummaryCache, cached.key == key { return cached.value }
        guard let plan = program(on: today) else {
            muscleSummaryCache = MuscleSummaryCache(key: key, value: nil)
            return nil
        }
        let logs = workouts.map { workout in
            WorkoutLog(startedAt: workout.startedAt, finishedAt: workout.finishedAt, logged: workout.logged)
        }
        let summary = WeeklyMuscleSummary.make(
            workouts: logs,
            catalog: Self.catalog,
            plan: plan,
            today: today,
            calendar: calendar
        )
        muscleSummaryCache = MuscleSummaryCache(key: key, value: summary)
        return summary
    }

    /// The main lift of each big pattern, with its three paths. Empty until one is logged with a load.
    func strengthLifts(on today: Date = .now) -> [StrengthLift] {
        let key = CacheKey(revision: dataRevision, dayKey: dayCacheKey(for: today))
        if let cached = strengthLiftsCache, cached.key == key { return cached.value }
        guard let profile, let program = program(on: today) else {
            strengthLiftsCache = StrengthLiftsCache(key: key, value: [])
            return []
        }
        let lifts = StrengthProjection.make(
            profile: profile,
            logs: workouts.flatMap(\.logged),
            catalog: Self.catalog,
            currentIDs: Set(program.days.flatMap(\.exercises).map(\.exerciseID)),
            adherence: trainingAdherence(on: today),
            today: today,
            calendar: calendar
        )
        strengthLiftsCache = StrengthLiftsCache(key: key, value: lifts)
        return lifts
    }

    // MARK: Swaps

    /// Up to 5 safe exercises for the same movement, best first. Leaves out the ones already on the same day.
    func trainingAlternatives(to exerciseID: String) -> [Exercise] {
        guard let profile, let exercise = exercise(exerciseID) else { return [] }
        var plans = program()?.days.map(\.exercises) ?? []
        if let activeWorkout { plans.append(activeWorkout.planned) }
        let taken = Set(
            plans
                .map { $0.map(\.exerciseID) }
                .filter { $0.contains(exerciseID) }
                .joined()
        )
        return ProgramBuilder.alternatives(
            to: exercise,
            profile: profile,
            catalog: Self.catalog.filter { !taken.contains($0.id) }
        )
    }

    /// Replaces an exercise everywhere in the program, and in the running workout if it has no sets yet.
    func swapExercise(_ exerciseID: String, with replacementID: String) throws {
        guard let profile, exerciseID != replacementID, isAllowed(replacementID) else { return }
        // The program looks swaps up once, from its own pick. So when the exercise on screen is itself
        // a replacement, the earlier swap is pointed at the new choice.
        var updated = swaps.mapValues { $0 == exerciseID ? replacementID : $0 }
            .filter { $0.key != $0.value }
        let remaining = ProgramBuilder.make(profile: profile, catalog: Self.catalog, swaps: updated)
        if updated == swaps || remaining.days.contains(where: { day in
            day.exercises.contains { $0.exerciseID == exerciseID }
        }) {
            updated[exerciseID] = replacementID
        }

        try commit({
            for record in try context.fetch(FetchDescriptor<SwapRecord>()) {
                if let replacement = updated.removeValue(forKey: record.exerciseID) {
                    record.replacementID = replacement
                } else {
                    context.delete(record)
                }
            }
            for (id, replacement) in updated {
                context.insert(SwapRecord(exerciseID: id, replacementID: replacement))
            }
        }, reload: [.swaps, .workouts])
        if activeWorkout?.log(for: exerciseID) == nil {
            try swapToday(exerciseID, with: replacementID)
        }
    }

    /// Replaces an exercise in the running workout only. Sets already logged for the old one are kept.
    func swapToday(_ exerciseID: String, with replacementID: String) throws {
        guard let profile, isAllowed(replacementID), let replacement = exercise(replacementID) else { return }
        let full = ProgramBuilder.prescription(for: replacement, profile: profile)
        try updateActiveWorkout { workout in
            guard !workout.planned.contains(where: { $0.exerciseID == replacementID }),
                  let index = workout.planned.firstIndex(where: { $0.exerciseID == exerciseID })
            else { return }
            workout.payload.planned[index] = PlannedExercise(
                exerciseID: replacementID,
                prescription: isEasingIn(on: workout.startedAt) ? easedIn(full) : full
            )
        }
    }

    private func isAllowed(_ exerciseID: String) -> Bool {
        guard let profile, let exercise = exercise(exerciseID) else { return false }
        return !ExerciseFilter.allowed([exercise], for: profile).isEmpty
    }
}
