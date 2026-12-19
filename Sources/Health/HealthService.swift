// Sources/Health/HealthService.swift — the only file that talks to HealthKit. Passes plain values out.
import Foundation
import HealthKit
import NuMacroKit
import OSLog

actor HealthService: HealthProviding {
    private let store = HKHealthStore()
    private let logger = Logger(subsystem: "com.upbeamtech.numacro", category: "health")
    private var weightObserver: HKObserverQuery?

    private let weightType = HKQuantityType(.bodyMass)
    private let kilograms = HKUnit.gramUnit(with: .kilo)

    /// How far back weigh-ins are imported.
    private let historyDays = 365

    nonisolated var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAuthorization() async throws {
        let read: Set<HKObjectType> = [
            weightType,
            HKQuantityType(.bodyFatPercentage),
            HKQuantityType(.height),
            HKQuantityType(.stepCount),
            HKQuantityType(.activeEnergyBurned),
            HKCharacteristicType(.biologicalSex),
            HKCharacteristicType(.dateOfBirth)
        ]
        try await store.requestAuthorization(toShare: [weightType, .workoutType()], read: read)
    }

    func weightWriteAuthorized() async -> Bool {
        store.authorizationStatus(for: weightType) == .sharingAuthorized
    }

    // MARK: Reading

    func snapshot() async -> HealthSnapshot {
        HealthSnapshot(
            sex: readSex(),
            birthDate: readBirthDate(),
            heightCm: await latestValue(.height, unit: .meterUnit(with: .centi)),
            weightKg: await latestValue(.bodyMass, unit: kilograms),
            bodyFatPercent: await latestValue(.bodyFatPercentage, unit: .percent()).map { $0 * 100 }
        )
    }

    func dailyActivity(days: Int, today: Date, calendar: Calendar) async throws -> [DailyActivity] {
        let todayStart = calendar.startOfDay(for: today)
        guard days > 0,
              let start = calendar.date(byAdding: .day, value: 1 - days, to: todayStart),
              let end = calendar.date(byAdding: .day, value: 1, to: todayStart)
        else { return [] }
        let steps = try await dailySums(.stepCount, unit: .count(), from: start, to: end)
        let energy = try await dailySums(.activeEnergyBurned, unit: .kilocalorie(), from: start, to: end)
        return Set(steps.keys).union(energy.keys).sorted().map {
            DailyActivity(day: $0, steps: steps[$0] ?? 0, activeKcal: energy[$0] ?? 0)
        }
    }

    func weightChanges(since anchor: Data?) async throws -> HealthWeightChanges {
        let start = Calendar.current.date(byAdding: .day, value: -historyDays, to: .now)
        let recent = HKQuery.predicateForSamples(withStart: start, end: nil)
        let query = HKAnchoredObjectQueryDescriptor(
            predicates: [.quantitySample(type: weightType, predicate: recent)],
            anchor: try anchor.flatMap {
                try NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: $0)
            }
        )
        let result = try await query.result(for: store)
        return HealthWeightChanges(
            added: result.addedSamples.map(plainWeight),
            deletedUUIDs: result.deletedObjects.map(\.uuid.uuidString),
            anchor: try NSKeyedArchiver.archivedData(withRootObject: result.newAnchor, requiringSecureCoding: true)
        )
    }

    // MARK: Writing

    func saveWeight(kg: Double, date: Date) async throws -> HealthWeight {
        let quantity = HKQuantity(unit: kilograms, doubleValue: kg)
        let sample = HKQuantitySample(type: weightType, quantity: quantity, start: date, end: date)
        try await store.save(sample)
        return HealthWeight(uuid: sample.uuid.uuidString, date: date, kg: kg, isFromThisApp: true)
    }

    func canSaveWorkouts() async throws -> Bool {
        let type = HKObjectType.workoutType()
        if store.authorizationStatus(for: type) == .notDetermined {
            try await store.requestAuthorization(toShare: [type], read: [])
        }
        return store.authorizationStatus(for: type) == .sharingAuthorized
    }

    func saveWorkout(_ workout: HealthWorkout) async throws -> String {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        try await builder.beginCollection(at: workout.start)
        // Health replaces a workout with the same sync id instead of adding a copy.
        try await builder.addMetadata([
            HKMetadataKeySyncIdentifier: workout.id.uuidString,
            HKMetadataKeySyncVersion: 1
        ])
        try await builder.endCollection(at: workout.end)
        guard let saved = try await builder.finishWorkout() else { throw WorkoutSaveError.notSaved }
        return saved.uuid.uuidString
    }

    /// Health returns no workout when the phone locks while saving.
    private enum WorkoutSaveError: Error {
        case notSaved
    }

    // MARK: Live updates

    func startObservingWeight(onChange: @escaping @Sendable () async -> Void) async {
        guard weightObserver == nil else { return }
        let logger = logger
        let query = HKObserverQuery(sampleType: weightType, predicate: nil) { _, completion, error in
            if let error {
                logger.error("Weight observer failed: \(error.localizedDescription)")
                completion()
                return
            }
            // HealthKit needs `completion` after the work is done, or it stops background delivery.
            // SAFETY: called exactly once, and HealthKit allows calling it from any thread.
            nonisolated(unsafe) let finish = completion
            Task {
                await onChange()
                finish()
            }
        }
        weightObserver = query
        store.execute(query)
        do {
            try await store.enableBackgroundDelivery(for: weightType, frequency: .immediate)
        } catch {
            // Weigh-ins still arrive while the app is open and each time it opens.
            logger.error("Background delivery is off: \(error.localizedDescription)")
        }
    }

    func stopObservingWeight() async {
        if let weightObserver { store.stop(weightObserver) }
        weightObserver = nil
        do {
            try await store.disableBackgroundDelivery(for: weightType)
        } catch {
            logger.error("Could not turn off background delivery: \(error.localizedDescription)")
        }
    }

    // MARK: Helpers

    private func plainWeight(_ sample: HKQuantitySample) -> HealthWeight {
        HealthWeight(
            uuid: sample.uuid.uuidString,
            date: sample.startDate,
            kg: sample.quantity.doubleValue(for: kilograms),
            isFromThisApp: sample.sourceRevision.source == HKSource.default()
        )
    }

    private func readSex() -> Sex? {
        switch try? store.biologicalSex().biologicalSex {
        case .female: return .female
        case .male: return .male
        default: return nil
        }
    }

    private func readBirthDate() -> Date? {
        guard let components = try? store.dateOfBirthComponents() else { return nil }
        return Calendar(identifier: .gregorian).date(
            from: DateComponents(year: components.year, month: components.month, day: components.day)
        )
    }

    private func latestValue(_ id: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id))],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)],
            limit: 1
        )
        do {
            return try await query.result(for: store).first?.quantity.doubleValue(for: unit)
        } catch {
            logger.error("Could not read \(id.rawValue, privacy: .public): \(error.localizedDescription)")
            return nil
        }
    }

    /// Totals per day. HealthKit merges overlapping phone and watch data.
    private func dailySums(
        _ id: HKQuantityTypeIdentifier, unit: HKUnit, from start: Date, to end: Date
    ) async throws -> [Date: Double] {
        let range = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: range),
            options: .cumulativeSum,
            anchorDate: start,
            intervalComponents: DateComponents(day: 1)
        )
        var sums: [Date: Double] = [:]
        for statistics in try await query.result(for: store).statistics() {
            sums[statistics.startDate] = statistics.sumQuantity()?.doubleValue(for: unit)
        }
        return sums
    }
}
