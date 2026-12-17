// Sources/Store/MealPlanRecord.swift — the planned meals of one calendar week.
import Foundation
import NuMacroKit
import SwiftData

@Model
final class MealPlanRecord {
    /// The day key of the week's first day, like 20261213.
    @Attribute(.unique) private(set) var weekKey: Int
    /// `MealWeek`, encoded.
    private(set) var payload: Data

    init(_ kit: MealWeek, weekKey: Int) throws {
        self.weekKey = weekKey
        self.payload = try JSONEncoder().encode(kit)
    }

    var kit: MealWeek {
        get throws { try JSONDecoder().decode(MealWeek.self, from: payload) }
    }

    func update(_ kit: MealWeek) throws {
        payload = try JSONEncoder().encode(kit)
    }
}
