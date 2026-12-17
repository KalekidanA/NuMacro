// Sources/Store/FoodEntryRecord.swift — one logged food, filed under the calendar day it was eaten.
import Foundation
import NuMacroKit
import SwiftData

@Model
final class FoodEntryRecord {
    @Attribute(.unique) private(set) var id: UUID
    /// Like 20261216. Fixed when logged, so travel never moves a meal to another day.
    private(set) var dayKey: Int
    private(set) var loggedAt: Date
    /// `FoodEntry`, encoded.
    private(set) var payload: Data

    init(_ kit: FoodEntry, dayKey: Int) throws {
        self.id = kit.id
        self.dayKey = dayKey
        self.loggedAt = kit.loggedAt
        self.payload = try JSONEncoder().encode(kit)
    }

    var kit: FoodEntry {
        get throws { try JSONDecoder().decode(FoodEntry.self, from: payload) }
    }

    func update(_ kit: FoodEntry) throws {
        payload = try JSONEncoder().encode(kit)
    }

    /// Always a Gregorian day in the user's time zone, so changing the phone's calendar type keeps old days findable.
    static func dayKey(for date: Date, calendar: Calendar) -> Int {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }
}
