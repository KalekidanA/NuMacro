// Tests/LearningAppTests.swift — lessons, progress, coach mode and learning words in the app layer.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct LearningAppTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC
    private let day: Double = 86_400

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        calendar = utc
    }

    private func makeModel() throws -> AppModel {
        try AppModel(
            container: container, health: FakeHealth(), defaults: defaults, calendar: calendar, now: start
        )
    }

    private func relaunch() throws -> AppModel {
        try AppModel(
            container: container, health: FakeHealth(), defaults: defaults, calendar: calendar, now: start
        )
    }

    private func answerAllRight(_ model: AppModel, times: Int) throws {
        let lesson = try #require(model.lessons.first)
        let check = try #require(lesson.checks.first)
        for _ in 0..<times {
            try model.answer(check, in: lesson, optionIndex: check.answerIndex)
        }
    }

    // MARK: Lessons

    @Test func bundledLessonsLoadInTheModel() throws {
        let model = try makeModel()
        #expect(model.lessons.count == 12)
        #expect(model.lessons.map(\.id) == LessonCatalog.expectedIDs)
        #expect(model.lesson("protein-targets")?.title == "Protein targets")
        #expect(model.lesson("missing") == nil)
    }

    @Test func readingAndAnswersSaveAndSurviveRelaunch() throws {
        let model = try makeModel()
        let lesson = try #require(model.lesson("read-a-food-label"))
        let check = try #require(lesson.checks.first)
        let wrongOption = (check.answerIndex + 1) % 3

        #expect(!model.isLessonRead(lesson.id))
        try model.markLessonRead(lesson.id, now: start)
        #expect(model.isLessonRead(lesson.id))
        #expect(model.readLessonCount == 1)

        let right = try model.answer(check, in: lesson, optionIndex: check.answerIndex, now: start)
        let wrong = try model.answer(check, in: lesson, optionIndex: wrongOption, now: start.addingTimeInterval(60))
        #expect(right)
        #expect(!wrong)
        #expect(model.passedCheck(check, in: lesson))
        #expect(model.learningProgress.answers.count == 2)
        #expect(model.learningProgress.answers.last?.optionIndex == wrongOption)
        #expect(model.learningProgress.recentAnswers.count == 2)
        #expect(model.learningProgress.recentAccuracy == 0.5)

        let reopened = try relaunch()
        #expect(reopened.isLessonRead(lesson.id))
        #expect(reopened.learningProgress.answers.count == 2)
        #expect(reopened.readLessonCount == 1)
    }

    // MARK: Weekly card

    @Test func weeklyCardShowsAtMostOnceAWeek() throws {
        let model = try makeModel()
        let first = try #require(model.weeklyLesson(on: start))
        #expect(first.id == LessonCatalog.expectedIDs[0])

        try model.markWeeklyLessonShown(first.id, now: start)
        #expect(model.weeklyLesson(on: start) == nil)
        #expect(model.weeklyLesson(on: start.addingTimeInterval(2 * day)) == nil)

        // Next calendar week.
        let nextWeek = start.addingTimeInterval(7 * day)
        #expect(model.weeklyLesson(on: nextWeek)?.id == LessonCatalog.expectedIDs[0])

        // Reading a lesson this week keeps the card away, then next week moves to the next lesson.
        try model.markLessonRead(first.id, now: nextWeek)
        #expect(model.weeklyLesson(on: nextWeek.addingTimeInterval(day)) == nil)
        let twoWeeks = start.addingTimeInterval(14 * day)
        #expect(model.weeklyLesson(on: twoWeeks)?.id == LessonCatalog.expectedIDs[1])
    }

    // MARK: Coach mode

    @Test func coachModeDefaultsToGuidedAndSavesInDefaults() throws {
        let model = try makeModel()
        #expect(model.coachMode == .guided)
        #expect(defaults.string(forKey: "coachMode") == nil)

        model.setCoachMode(.shared)
        #expect(defaults.string(forKey: "coachMode") == "shared")
        #expect(try relaunch().coachMode == .shared)

        model.setCoachMode(.independent)
        #expect(try relaunch().coachMode == .independent)
    }

    @Test func advisorSuggestsNextLevelAndOnlyAcceptChangesIt() throws {
        let model = try makeModel()
        for id in LessonCatalog.expectedIDs.prefix(5) {
            try model.markLessonRead(id, now: start)
        }
        try answerAllRight(model, times: 10)
        #expect(model.coachModeSuggestion == nil)

        try model.markLessonRead(LessonCatalog.expectedIDs[5], now: start)
        #expect(model.coachModeSuggestion == .shared)
        #expect(model.coachMode == .guided)

        model.acceptCoachModeSuggestion()
        #expect(model.coachMode == .shared)
        #expect(defaults.string(forKey: "coachMode") == "shared")
        #expect(model.coachModeSuggestion == .independent)

        // Switching back is always allowed.
        model.setCoachMode(.guided)
        #expect(model.coachMode == .guided)
    }

    @Test func deleteAllDataClearsProgressAndCoachMode() async throws {
        let model = try makeModel()
        let lesson = try #require(model.lessons.first)
        let check = try #require(lesson.checks.first)
        try model.markLessonRead(lesson.id, now: start)
        try model.answer(check, in: lesson, optionIndex: check.answerIndex, now: start)
        model.setCoachMode(.independent)

        try await model.deleteAllData()

        #expect(model.coachMode == .guided)
        #expect(defaults.string(forKey: "coachMode") == nil)
        #expect(model.learningProgress == LearningProgress())
        #expect(model.readLessonCount == 0)
        #expect(model.learningProgress.answers.isEmpty)

        let reopened = try relaunch()
        #expect(reopened.coachMode == .guided)
        #expect(reopened.learningProgress == LearningProgress())
    }

    // MARK: Text and tokens

    @Test func everyTokenIsReplacedWithAndWithoutNumbers() throws {
        let model = try makeModel()
        for lesson in model.lessons {
            let filled = LearnText.fill(
                lesson.body, proteinGrams: 150, calorieTarget: 2_000, units: .metric
            )
            #expect(!filled.contains("{") && !filled.contains("}"))
            let fallback = LearnText.fill(
                lesson.body, proteinGrams: nil, calorieTarget: nil, units: .imperial
            )
            #expect(!fallback.contains("{") && !fallback.contains("}"))
            #expect(!fallback.isEmpty)
            for check in lesson.checks {
                let texts = [check.question, check.reason] + check.options
                for text in texts {
                    let value = LearnText.fill(
                        text, proteinGrams: 150, calorieTarget: 2_000, units: .metric
                    )
                    #expect(!value.contains("{") && !value.contains("}"))
                }
            }
        }
        let proteinLesson = try #require(model.lesson("protein-targets"))
        let text = LearnText.fill(
            proteinLesson.body, proteinGrams: 150, calorieTarget: 2_000, units: .metric
        )
        #expect(text.contains("\(150.formatted()) g"))

        let caloriesLesson = try #require(model.lesson("calories-vs-trend"))
        let caloriesText = LearnText.fill(
            caloriesLesson.body, proteinGrams: 150, calorieTarget: 2_000, units: .metric
        )
        #expect(caloriesText.contains("\(2_000.formatted()) kcal"))

        let weightLesson = try #require(model.lesson("choose-a-starting-weight"))
        let lbText = LearnText.fill(
            weightLesson.body, proteinGrams: nil, calorieTarget: nil, units: .imperial
        )
        #expect(lbText.contains("lb"))
    }

    @Test func learnAndFoodWordsFollowTheVoiceRules() {
        let banned = ["error", "invalid", "failed", "unsafe", "warning", "hurry", "wrong"]
        var lines = LearnText.allLines
        lines += [
            FoodText.sharedModeNote, FoodText.showTargets,
            FoodText.eatSubtitle(coachMode: .guided, caloriesLeft: 500),
            FoodText.eatSubtitle(coachMode: .guided, caloriesLeft: nil),
            FoodText.eatSubtitle(coachMode: .shared, caloriesLeft: 500),
            FoodText.eatSubtitle(coachMode: .independent, caloriesLeft: 500),
            FoodText.rangeText(target: 160, unit: "g"),
            FoodText.progressText(eaten: 940, target: 2_180, unit: "kcal", coachMode: .shared)
        ]
        for line in lines {
            #expect(!line.isEmpty)
            #expect(!line.contains("—"), "em-dash in \(line)")
            let lower = line.lowercased()
            for word in banned {
                #expect(!lower.contains(word), "\(word) in \(line)")
            }
        }
    }

    // MARK: Shared and Independent wording

    @Test func sharedModeShowsTargetsAsARange() {
        #expect(FoodText.rangeText(target: 160, unit: "g") == "about 150 to 170 g")
        #expect(FoodText.rangeText(target: 150, unit: "g") == "about 140 to 160 g")
        #expect(
            FoodText.rangeText(target: 2_000, unit: "kcal")
                == "about \(1_900.formatted()) to \(2_100.formatted()) kcal"
        )
        #expect(
            FoodText.progressText(eaten: 940, target: 2_180, unit: "kcal", coachMode: .shared)
                == "940 of \(FoodText.rangeText(target: 2_180, unit: "kcal"))"
        )
        #expect(
            FoodText.progressText(eaten: 62, target: 144, unit: "g", coachMode: .shared)
                == "62 of \(FoodText.rangeText(target: 144, unit: "g"))"
        )
        // Guided mode is unchanged.
        #expect(FoodText.progressText(eaten: 940, target: 2_180, unit: "kcal") == "940 of \(2_180.formatted()) kcal")
        #expect(FoodText.progressText(eaten: 62, target: 144, unit: "g", coachMode: .guided) == "62 of 144 g")
    }

    @Test func independentModeHidesTargetsUntilAsked() {
        #expect(FoodText.targetsHiddenUntilAsked(.independent))
        #expect(!FoodText.targetsHiddenUntilAsked(.guided))
        #expect(!FoodText.targetsHiddenUntilAsked(.shared))

        #expect(FoodText.eatSubtitle(coachMode: .guided, caloriesLeft: 500) == "500 kcal left")
        #expect(
            FoodText.eatSubtitle(coachMode: .guided, caloriesLeft: nil)
                == "Log your meals to see what is left."
        )
        #expect(FoodText.eatSubtitle(coachMode: .shared, caloriesLeft: 500) == "Aim for the range below.")
        #expect(FoodText.eatSubtitle(coachMode: .independent, caloriesLeft: 500) == "Your log for today.")
    }
}
