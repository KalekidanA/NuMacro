// Sources/Features/Eat/FoodText.swift — user-facing titles for meals and text for amounts, nutrients and days.
import Foundation
import NuMacroKit

extension Meal {
    var title: String {
        switch self {
        case .breakfast: String(localized: "Breakfast")
        case .lunch: String(localized: "Lunch")
        case .dinner: String(localized: "Dinner")
        case .snack: String(localized: "Snack")
        }
    }
}

enum FoodText {
    /// Units that sit after a number without a times sign, like "150 g" or "8 fl oz".
    private static let plainUnits: Set<String> = ["g", "ml", "oz", "fl oz"]

    /// Whole calories with grouping, for example "1,240".
    static func kcal(_ value: Double) -> String {
        Int(value.rounded()).formatted()
    }

    /// Whole grams with grouping, for example "38".
    static func grams(_ value: Double) -> String {
        Int(value.rounded()).formatted()
    }

    /// "143 kcal".
    static func caloriesText(_ value: Double) -> String {
        String(localized: "\(kcal(value)) kcal")
    }

    /// A portion as people read it: "2 × cup, cooked" or "150 g".
    static func amountText(_ amount: FoodAmount) -> String {
        let label = amount.portion.label
        if label == "100 g" {
            return "\(grams(amount.grams)) g"
        }
        let quantity = quantityText(amount.quantity)
        if plainUnits.contains(label) {
            return "\(quantity) \(label)"
        }
        return "\(quantity) × \(label)"
    }

    /// What is left of a daily target, or how far over it is. Going over is a number, never a scold.
    static func remainingText(left: Int, unit: String) -> String {
        if left < 0 {
            return String(localized: "\((-left).formatted()) \(unit) over")
        }
        return String(localized: "\(left.formatted()) \(unit) left")
    }

    /// "940 of 2,180 kcal" or "62 of 144 g". In Shared mode the target is a range.
    static func progressText(
        eaten: Double, target: Int?, unit: String, coachMode: CoachMode = .guided
    ) -> String {
        guard let target else { return "—" }
        let amount = unit == "kcal" ? kcal(eaten) : grams(eaten)
        switch coachMode {
        case .shared:
            return "\(amount) of \(rangeText(target: target, unit: unit))"
        case .guided, .independent:
            return "\(amount) of \(target.formatted()) \(unit)"
        }
    }

    /// Shared mode shows a target as a range, like "about 150 to 170 g".
    static func rangeText(target: Int, unit: String) -> String {
        let step = unit == "kcal" ? 50.0 : 5.0
        let low = Int(floor(Double(target) * 0.95 / step) * step)
        let high = Int(ceil(Double(target) * 1.05 / step) * step)
        return String(localized: "about \(low.formatted()) to \(high.formatted()) \(unit)")
    }

    /// The Eat hero line for the coach mode. Shared points to the range; Independent hides the number until asked.
    static func eatSubtitle(coachMode: CoachMode, caloriesLeft: Int?) -> String {
        switch coachMode {
        case .guided:
            guard let left = caloriesLeft else {
                return String(localized: "Log your meals to see what is left.")
            }
            return remainingText(left: left, unit: "kcal")
        case .shared:
            return String(localized: "Aim for the range below.")
        case .independent:
            return String(localized: "Your log for today.")
        }
    }

    /// Quiet line under the bars in Shared mode.
    static let sharedModeNote = String(localized: "Shared mode: check the portion before you log it.")
    /// Quiet row that reveals targets in Independent mode.
    static let showTargets = String(localized: "Show today's targets")

    /// In Independent mode, targets stay behind a tap.
    static func targetsHiddenUntilAsked(_ mode: CoachMode) -> Bool {
        mode == .independent
    }

    /// Progress from 0 to 1 for the bars. Unknown or zero targets stay empty.
    static func progress(eaten: Double, target: Int?) -> Double {
        guard let target, target > 0 else { return 0 }
        return eaten / Double(target)
    }

    // MARK: Sources

    /// The short source word on a food row, next to the brand. Rules are in plan 2.11.
    static func sourceLabel(_ source: FoodSource) -> String {
        switch source {
        case .verified:
            String(localized: "USDA")
        case .community(let confirmations):
            if confirmations <= 1 {
                String(localized: "Open Food Facts")
            } else {
                String(localized: "Community, \(confirmations) people confirmed")
            }
        case .yours:
            String(localized: "Yours")
        }
    }

    /// The brand and source on the second line of a food row: "Chobani · USDA", or just the source.
    static func brandAndSource(brand: String?, source: FoodSource) -> String {
        let label = sourceLabel(source)
        if let brand, !brand.isEmpty {
            return "\(brand) · \(label)"
        }
        return label
    }

    /// The plain source line on the portion sheet.
    static func sourceDetail(_ source: FoodSource) -> String {
        switch source {
        case .verified:
            String(localized: "From the USDA FoodData Central database")
        case .community(let confirmations):
            if confirmations <= 1 {
                String(localized: "From Open Food Facts, written by its users. Check the label")
            } else {
                String(localized: "Added by NuMacro users, \(confirmations) confirmed. Check the label")
            }
        case .yours:
            String(localized: "Your food")
        }
    }

    /// "Today", "Yesterday" or a short date like "Mon, Dec 15".
    static func dayLabel(for day: Date, today: Date, calendar: Calendar) -> String {
        if calendar.isDate(day, inSameDayAs: today) {
            return String(localized: "Today")
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: today)),
           calendar.isDate(day, inSameDayAs: yesterday) {
            return String(localized: "Yesterday")
        }
        return day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    private static func quantityText(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }
}
