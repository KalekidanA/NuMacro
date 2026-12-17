// Sources/Store/SavedFoodRecord.swift — a food kept on this phone: a favorite, a scanned food or a custom food.
import Foundation
import NuMacroKit
import SwiftData

/// A saved food as plain values.
struct SavedFood: Equatable, Sendable {
    let food: Food
    let isFavorite: Bool
}

@Model
final class SavedFoodRecord {
    @Attribute(.unique) private(set) var foodID: String
    var isFavorite: Bool
    private(set) var savedAt: Date
    /// `Food`, encoded.
    private(set) var payload: Data

    init(_ kit: Food, isFavorite: Bool, now: Date) throws {
        self.foodID = kit.id
        self.isFavorite = isFavorite
        self.savedAt = now
        self.payload = try JSONEncoder().encode(kit)
    }

    var kit: SavedFood {
        get throws { SavedFood(food: try JSONDecoder().decode(Food.self, from: payload), isFavorite: isFavorite) }
    }

    func update(_ kit: Food, now: Date) throws {
        payload = try JSONEncoder().encode(kit)
        savedAt = now
    }
}
