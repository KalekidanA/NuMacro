// Tests/FakeHealth.swift — a scripted stand-in for Apple Health.
import Foundation
@testable import NuMacro

actor FakeHealth: HealthProviding {
    struct Denied: Error {}

    nonisolated let isAvailable: Bool
    private var queue: [HealthWeightChanges] = []
    private let allowsWriting: Bool
    private(set) var receivedAnchors: [Data?] = []
    private(set) var isObserving = false
    private var onChange: (@Sendable () async -> Void)?

    init(isAvailable: Bool = true, allowsWriting: Bool = true) {
        self.isAvailable = isAvailable
        self.allowsWriting = allowsWriting
    }

    func enqueue(_ changes: HealthWeightChanges) { queue.append(changes) }

    /// What HealthKit does when a scale adds a weigh-in.
    func fireObserver() async { await onChange?() }

    func requestAuthorization() async throws {}
    func snapshot() async -> HealthSnapshot { HealthSnapshot() }
    func dailyActivity(days: Int, today: Date, calendar: Calendar) async throws -> [DailyActivity] { [] }

    func weightChanges(since anchor: Data?) async throws -> HealthWeightChanges {
        receivedAnchors.append(anchor)
        return queue.isEmpty ? HealthWeightChanges(added: [], deletedUUIDs: [], anchor: anchor) : queue.removeFirst()
    }

    func saveWeight(kg: Double, date: Date) async throws -> HealthWeight {
        guard allowsWriting else { throw Denied() }
        return HealthWeight(uuid: "own-1", date: date, kg: kg, isFromThisApp: true)
    }

    func startObservingWeight(onChange: @escaping @Sendable () async -> Void) async {
        isObserving = true
        self.onChange = onChange
    }

    func stopObservingWeight() async {
        isObserving = false
        onChange = nil
    }
}
