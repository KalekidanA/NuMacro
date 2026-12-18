// NuMacroKit/Sources/NuMacroKit/Learning/CoachMode.swift — how much guidance the app gives, and when to offer the next level.
import Foundation

/// The three coaching levels, in order from most guidance to most independence.
/// The level only changes wording and what is shown first; targets and safety limits never change.
public enum CoachMode: String, Codable, Sendable, CaseIterable {
    /// The app gives every number. The default.
    case guided
    /// Calories and protein show as a range, and portions are confirmed before they fill in.
    case shared
    /// Targets show only when opened, and the weekly check explains without pushing.
    case independent

    /// 1 for Guided through 3 for Independent.
    public var level: Int {
        switch self {
        case .guided: 1
        case .shared: 2
        case .independent: 3
        }
    }

    /// The next level up. Nil at Independent.
    public var next: CoachMode? {
        switch self {
        case .guided: .shared
        case .shared: .independent
        case .independent: nil
        }
    }
}

/// Decides when to offer the next coaching level. The app only suggests; the user accepts.
public enum CoachModeAdvisor {
    /// Lessons that must be read before any suggestion.
    public static let lessonsRequired = 6
    /// How many recent answers are counted.
    public static let answerWindow = 10
    /// Share of the last answers that must be right (80%).
    public static let correctPercent = 80

    /// The next level to offer, or nil when the user isn't ready or is already at Independent.
    /// Never skips a level and never suggests going down.
    public static func suggestion(progress: LearningProgress, current: CoachMode) -> CoachMode? {
        guard let next = current.next else { return nil }
        guard progress.readCount >= lessonsRequired else { return nil }
        let recent = progress.recentAnswers
        guard !recent.isEmpty else { return nil }
        let correct = recent.filter(\.isCorrect).count
        guard correct * 100 >= recent.count * correctPercent else { return nil }
        return next
    }
}
