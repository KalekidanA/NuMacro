// NuMacroKit/Sources/NuMacroKit/Nutrition/FoodSource.swift — where a food's numbers came from.
import Foundation

/// Shown next to the brand in search, recents and favorites. Rules are in plan 2.11 "Where a food comes from".
public enum FoodSource: Codable, Sendable, Equatable {
    /// A bundled USDA or branded food.
    case verified
    /// Open Food Facts (1 confirmation) or a shared food from NuMacro users (their count).
    case community(confirmations: Int)
    /// A custom food, or a food the user fixed.
    case yours
}
