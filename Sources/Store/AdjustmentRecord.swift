// Sources/Store/AdjustmentRecord.swift — the result of one finished weekly check.
import Foundation
import NuMacroKit
import SwiftData

@Model
final class AdjustmentRecord {
    /// Weeks since the plan's start date (`WeeklyCheck.weekIndex`).
    @Attribute(.unique) private(set) var weekIndex: Int
    private(set) var offsetKcal: Int
    /// `AdjusterReason` raw value.
    private(set) var reason: String
    private(set) var createdAt: Date

    init(_ kit: WeeklyAdjustment, weekIndex: Int, now: Date) {
        self.weekIndex = weekIndex
        self.offsetKcal = kit.offsetKcal
        self.reason = kit.reason.rawValue
        self.createdAt = now
    }

    var kit: WeeklyAdjustment {
        WeeklyAdjustment(offsetKcal: offsetKcal, reason: AdjusterReason(rawValue: reason) ?? .onTrack)
    }
}
