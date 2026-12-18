// NuMacroKit/Sources/NuMacroKit/Nutrition/Tips.swift — at most one short, specific tip for today, from the rules in plan 2.10.
import Foundation

/// The six tips, in the order they are checked.
public enum TipKind: String, Codable, Sendable, CaseIterable {
    case sodium, protein, weekend, fiber, weighIns, logging
}

/// One tip with the numbers its words use. Screens never work these out themselves.
public enum Tip: Sendable, Equatable {
    /// A doctor sodium limit is set and the average is above it.
    case sodium(averageMg: Double, overMg: Double)
    /// Five or more logged days averaging at least 15 g of protein under the target.
    case protein(gapGrams: Double, ingredient: String)
    /// One or more logged weekend days average 400+ kcal above three or more logged weekdays.
    case weekend(extraKcal: Double)
    /// Five or more logged days averaging under 12 g of fiber per 1,000 kcal.
    case fiber(perDayGrams: Double, per1000Kcal: Double)
    /// Under 4 weigh-ins in the last 7 days.
    case weighIns(count: Int)
    /// 1 to 4 logged days in the last 7 full days.
    case logging(days: Int)

    public var kind: TipKind {
        switch self {
        case .sodium: .sodium
        case .protein: .protein
        case .weekend: .weekend
        case .fiber: .fiber
        case .weighIns: .weighIns
        case .logging: .logging
        }
    }
}

/// Everything the tip rules read. `logged` is `Intake.loggedDays` over the last 7 full days.
public struct TipFacts: Sendable, Equatable {
    public var logged: [DayIntake]
    public var weighInsLast7: Int
    public var goal: Goal
    public var targets: Targets
    /// Average over the logged days, nil when under 80% of their calories came from foods with known fiber.
    public var fiberPerDay: Double?
    /// Average over the logged days, nil when under 80% of their calories came from foods with known sodium.
    public var sodiumPerDay: Double?
    public var sodiumLimitMg: Int?
    public var allowedProteinIngredient: String?
    /// The day each kind was first shown, for the 7-day cooldown.
    public var recentTips: [TipKind: Date]
    public var today: Date
    public var calendar: Calendar

    public init(
        logged: [DayIntake] = [],
        weighInsLast7: Int = 0,
        goal: Goal = .loseFat,
        targets: Targets,
        fiberPerDay: Double? = nil,
        sodiumPerDay: Double? = nil,
        sodiumLimitMg: Int? = nil,
        allowedProteinIngredient: String? = nil,
        recentTips: [TipKind: Date] = [:],
        today: Date,
        calendar: Calendar = .current
    ) {
        self.logged = logged
        self.weighInsLast7 = weighInsLast7
        self.goal = goal
        self.targets = targets
        self.fiberPerDay = fiberPerDay
        self.sodiumPerDay = sodiumPerDay
        self.sodiumLimitMg = sodiumLimitMg
        self.allowedProteinIngredient = allowedProteinIngredient
        self.recentTips = recentTips
        self.today = today
        self.calendar = calendar
    }
}

public enum Tips {
    public static let minimumLoggedDays = 5
    public static let proteinGapGrams = 15.0
    public static let weekendExtraKcal = 400.0
    public static let minimumWeekdays = 3
    public static let fiberPer1000Kcal = 12.0
    public static let desiredWeighIns = 4
    public static let maximumLoggingDays = 4
    public static let cooldownDays = 7

    /// Protein foods that close a shortfall, in the order they are tried.
    public static let proteinIngredients = [
        "greek-yogurt", "chicken-breast", "egg", "tuna", "tofu", "lentils"
    ]

    /// The first rule that fits and isn't cooling down, in the order of `TipKind`.
    public static func today(_ facts: TipFacts) -> Tip? {
        for kind in TipKind.allCases where !isCoolingDown(kind, in: facts) {
            if let tip = tip(kind, facts) { return tip }
        }
        return nil
    }

    /// The first of the six protein foods that fits every diet and allergy. Nil when none does or the catalog lacks it.
    public static func allowedProteinIngredient(
        dietTags: Set<DietTag>,
        allergens: Set<Allergen>,
        ingredients: [Ingredient]
    ) -> String? {
        let byID = Dictionary(ingredients.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for id in proteinIngredients {
            guard let ingredient = byID[id] else { continue }
            guard dietTags.allSatisfy({ $0.allows([ingredient]) }),
                  allergens.isDisjoint(with: ingredient.allergens) else { continue }
            return id
        }
        return nil
    }

    // MARK: Rules

    private static func tip(_ kind: TipKind, _ facts: TipFacts) -> Tip? {
        switch kind {
        case .sodium: sodium(facts)
        case .protein: protein(facts)
        case .weekend: weekend(facts)
        case .fiber: fiber(facts)
        case .weighIns: weighIns(facts)
        case .logging: logging(facts)
        }
    }

    private static func sodium(_ facts: TipFacts) -> Tip? {
        guard let limit = facts.sodiumLimitMg, let average = facts.sodiumPerDay,
              average > Double(limit) else { return nil }
        return .sodium(averageMg: average, overMg: average - Double(limit))
    }

    private static func protein(_ facts: TipFacts) -> Tip? {
        guard facts.logged.count >= minimumLoggedDays, let ingredient = facts.allowedProteinIngredient else { return nil }
        let gap = Double(facts.targets.proteinGrams) - average(facts.logged) { $0.proteinGrams }
        guard gap >= proteinGapGrams else { return nil }
        return .protein(gapGrams: gap, ingredient: ingredient)
    }

    private static func weekend(_ facts: TipFacts) -> Tip? {
        var weekendKcal = 0.0
        var weekendDays = 0
        var weekdayKcal = 0.0
        var weekdays = 0
        for day in facts.logged {
            if isWeekend(day.day, calendar: facts.calendar) {
                weekendKcal += day.kcal
                weekendDays += 1
            } else {
                weekdayKcal += day.kcal
                weekdays += 1
            }
        }
        guard weekendDays >= 1, weekdays >= minimumWeekdays else { return nil }
        let extra = weekendKcal / Double(weekendDays) - weekdayKcal / Double(weekdays)
        guard extra >= weekendExtraKcal else { return nil }
        return .weekend(extraKcal: extra)
    }

    private static func fiber(_ facts: TipFacts) -> Tip? {
        guard facts.logged.count >= minimumLoggedDays, let fiber = facts.fiberPerDay else { return nil }
        let kcal = average(facts.logged) { $0.kcal }
        guard kcal > 0 else { return nil }
        let per1000 = fiber * 1000 / kcal
        guard per1000 < fiberPer1000Kcal else { return nil }
        return .fiber(perDayGrams: fiber, per1000Kcal: per1000)
    }

    private static func weighIns(_ facts: TipFacts) -> Tip? {
        guard facts.weighInsLast7 < desiredWeighIns else { return nil }
        return .weighIns(count: max(0, facts.weighInsLast7))
    }

    private static func logging(_ facts: TipFacts) -> Tip? {
        let count = facts.logged.count
        guard (1...maximumLoggingDays).contains(count) else { return nil }
        return .logging(days: count)
    }

    // MARK: Helpers

    /// Shown today stays all day; not again for the next 6 days; back on the seventh day after.
    private static func isCoolingDown(_ kind: TipKind, in facts: TipFacts) -> Bool {
        guard let shown = facts.recentTips[kind] else { return false }
        let start = facts.calendar.startOfDay(for: facts.today)
        let shownDay = facts.calendar.startOfDay(for: shown)
        guard let days = facts.calendar.dateComponents([.day], from: shownDay, to: start).day else { return false }
        return days != 0 && days < cooldownDays
    }

    private static func isWeekend(_ day: Date, calendar: Calendar) -> Bool {
        let weekday = calendar.component(.weekday, from: day)
        return weekday == 1 || weekday == 7
    }

    private static func average(_ days: [DayIntake], _ value: (DayIntake) -> Double) -> Double {
        days.reduce(0) { $0 + value($1) } / Double(days.count)
    }
}
