// Sources/Features/Learn/LearnText.swift — words for Learn, lessons, skill checks and coach modes.
import Foundation
import NuMacroKit

enum LearnText {
    static let rowTitle = String(localized: "Learn")
    static let rowSubtitle = String(localized: "Short lessons on food, training and habits")
    static let weeklyCardLabel = String(localized: "This week's lesson")
    static let readAction = String(localized: "Read")
    static let listTitle = String(localized: "Learn")
    static let done = String(localized: "Done")
    static let readThis = String(localized: "I've read this")
    static let skillCheckLabel = String(localized: "Skill check")
    static let nextCheck = String(localized: "Next check")
    static let finishLesson = String(localized: "Finished")
    static let progressSection = String(localized: "Your progress")
    static let allRead = String(localized: "All lessons read. Come back any time to review one.")
    static let coachSection = String(localized: "Coaching")
    static let notNow = String(localized: "Not now")
    static let lessonsUnavailable = String(localized: "Lessons couldn't be loaded on this phone.")
    static let saveError = String(localized: "We couldn't save your progress. Please try again.")
    static let answerHint = String(localized: "Reason")

    // MARK: User numbers

    /// Fills the lesson's tokens with the user's own numbers. Every token is always replaced.
    static func fill(
        _ text: String, proteinGrams: Int?, calorieTarget: Int?, units: UnitSystem
    ) -> String {
        let protein = proteinGrams.map { String(localized: "\($0.formatted()) g") }
            ?? String(localized: "an amount based on your weight and goal")
        let calories = calorieTarget.map { String(localized: "\($0.formatted()) kcal") }
            ?? String(localized: "a target based on your energy needs")
        return text
            .replacingOccurrences(of: "{protein}", with: protein)
            .replacingOccurrences(of: "{calories}", with: calories)
            .replacingOccurrences(of: "{weightUnit}", with: units.weightUnit)
    }

    // MARK: Lessons and checks

    /// "3 of 12 lessons read".
    static func progressText(read: Int, total: Int) -> String {
        String(localized: "\(read) of \(total) lessons read")
    }

    /// "Lesson 3 of 12".
    static func lessonNumber(current: Int, total: Int) -> String {
        String(localized: "Lesson \(current) of \(total)")
    }

    /// "Check 1 of 2".
    static func checkNumber(current: Int, total: Int) -> String {
        String(localized: "Check \(current) of \(total)")
    }

    /// The second line on a lesson row.
    static func lessonSubtitle(read: Bool, checkCount: Int) -> String {
        if read { return String(localized: "Read") }
        if checkCount == 1 { return String(localized: "1 skill check") }
        return String(localized: "\(checkCount) skill checks")
    }

    // MARK: Coach mode

    static func coachModeTitle(_ mode: CoachMode) -> String {
        switch mode {
        case .guided: String(localized: "Guided")
        case .shared: String(localized: "Shared")
        case .independent: String(localized: "Independent")
        }
    }

    static func coachModeDetail(_ mode: CoachMode) -> String {
        switch mode {
        case .guided:
            String(localized: "The app gives you every number, from targets to portions.")
        case .shared:
            String(localized: "Calories and protein show as a range, and you check portions before logging them.")
        case .independent:
            String(localized: "Targets show when you open them. You make more of the calls on your own.")
        }
    }

    static func suggestionTitle(_ mode: CoachMode) -> String {
        switch mode {
        case .guided: String(localized: "Ready for Guided mode?")
        case .shared: String(localized: "Ready for Shared mode?")
        case .independent: String(localized: "Ready for Independent mode?")
        }
    }

    static func suggestionDetail(_ mode: CoachMode) -> String {
        switch mode {
        case .guided:
            String(localized: "Guided mode gives every number in full. You can switch back any time.")
        case .shared:
            String(localized: "You've read 6 lessons and your recent answers are going well. Shared mode shows a range instead of exact targets. You can switch back any time.")
        case .independent:
            String(localized: "You've read 6 lessons and your recent answers are going well. Independent mode shows targets when you open them. You can switch back any time.")
        }
    }

    static func suggestionAction(_ mode: CoachMode) -> String {
        String(localized: "Try \(coachModeTitle(mode)) mode")
    }

    /// Every static and sample line, for copy checks.
    static var allLines: [String] {
        var lines: [String] = [
            rowTitle, rowSubtitle, weeklyCardLabel, readAction, listTitle, done, readThis,
            skillCheckLabel, nextCheck, finishLesson, progressSection, allRead, coachSection, notNow,
            lessonsUnavailable, saveError, answerHint,
            progressText(read: 3, total: 12), lessonNumber(current: 3, total: 12),
            checkNumber(current: 1, total: 2), lessonSubtitle(read: false, checkCount: 1),
            lessonSubtitle(read: false, checkCount: 2), lessonSubtitle(read: true, checkCount: 2),
            fill("Your plan sets protein at {protein} a day.", proteinGrams: 150, calorieTarget: 2_000, units: .metric),
            fill("Your target is {calories} a day.", proteinGrams: nil, calorieTarget: nil, units: .imperial),
            fill("Weights show in {weightUnit}.", proteinGrams: nil, calorieTarget: nil, units: .imperial)
        ]
        for mode in CoachMode.allCases {
            lines += [
                coachModeTitle(mode), coachModeDetail(mode), suggestionTitle(mode),
                suggestionDetail(mode), suggestionAction(mode)
            ]
        }
        return lines
    }
}
