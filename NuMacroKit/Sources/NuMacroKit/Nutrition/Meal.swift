// NuMacroKit/Sources/NuMacroKit/Nutrition/Meal.swift — the four meals, and which one fits the time of day.
import Foundation

public enum Meal: String, Codable, Sendable, CaseIterable {
    case breakfast, lunch, dinner, snack

    public static func suggested(at date: Date, calendar: Calendar) -> Meal {
        switch calendar.component(.hour, from: date) {
        case 4...10: return .breakfast
        case 11...15: return .lunch
        case 17...21: return .dinner
        default: return .snack
        }
    }
}
