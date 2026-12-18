// NuMacroKit/Tests/NuMacroKitTests/LearningTests.swift — the bundled lessons, their checks, progress and coach mode.
import Foundation
import Testing
@testable import NuMacroKit

struct LearningTests {
    private static let catalog: Result<LessonCatalog, Error> = Result {
        let testFile = URL(fileURLWithPath: #filePath)
        let resource = testFile
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Resources/lessons.json")
        return try LessonCatalog.load(contentsOf: resource)
    }

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
    /// Wednesday 2026-01-14 12:00 UTC.
    private let today = Date(timeIntervalSince1970: 1_768_392_000)

    private func day(_ offset: Int) -> Date {
        today.addingTimeInterval(Double(offset) * 86_400)
    }

    private func progress(read: Int, answers: [Bool]) -> LearningProgress {
        var progress = LearningProgress()
        for id in LessonCatalog.expectedIDs.prefix(read) {
            progress.markRead(lessonID: id, on: today)
        }
        for (index, correct) in answers.enumerated() {
            progress.recordAnswer(
                lessonID: LessonCatalog.expectedIDs[0], checkID: "c\(index)",
                optionIndex: correct ? 0 : 1, isCorrect: correct, on: day(index)
            )
        }
        return progress
    }

    // MARK: Catalog

    @Test func bundledLessonsLoadInOrderAndFollowEveryRule() throws {
        let catalog = try Self.catalog.get()
        #expect(catalog.lessons.count == 12)
        #expect(catalog.lessons.map(\.id) == LessonCatalog.expectedIDs)
        #expect(catalog.problems() == [])
        for lesson in catalog.lessons {
            #expect(lesson.wordCount <= 150, "\(lesson.id): \(lesson.wordCount) words")
            #expect((1...3).contains(lesson.checks.count), "\(lesson.id): \(lesson.checks.count) checks")
            for check in lesson.checks {
                #expect(check.options.count == 3, "\(lesson.id)/\(check.id)")
                #expect(check.options.indices.contains(check.answerIndex), "\(lesson.id)/\(check.id)")
                #expect(!check.reason.isEmpty, "\(lesson.id)/\(check.id)")
                #expect(!check.isCorrect((check.answerIndex + 1) % 3), "only one right answer")
            }
        }
    }

    @Test func lessonsHaveNoEmDashOrHarshWords() throws {
        let catalog = try Self.catalog.get()
        let banned = ["error", "invalid", "failed", "unsafe", "warning", "hurry", "wrong", "—", "–"]
        for lesson in catalog.lessons {
            let texts = [lesson.title, lesson.body] + lesson.checks.flatMap {
                [$0.question, $0.reason] + $0.options
            }
            for text in texts {
                let lower = text.lowercased()
                for word in banned {
                    #expect(!lower.contains(word), "\(word) in \(lesson.id): \(text)")
                }
            }
        }
    }

    @Test func brokenLessonsAreCaught() throws {
        var catalog = try Self.catalog.get()
        catalog.lessons[0].body = Array(repeating: "word", count: 151).joined(separator: " ")
        catalog.lessons[1].checks[0] = SkillCheck(
            id: "bad-id", question: "Q?", options: ["A", "A"], answerIndex: 5, reason: ""
        )
        catalog.lessons[2].body += " This is wrong — hurry."
        catalog.lessons[3].body += " Token {unknown} and {protein."
        let problems = catalog.problems().joined(separator: "\n")
        #expect(problems.contains("over 150"))
        #expect(problems.contains("needs 3 options"))
        #expect(problems.contains("options repeat"))
        #expect(problems.contains("answer index out of range"))
        #expect(problems.contains("reason is empty"))
        #expect(problems.contains("'wrong' in text"))
        #expect(problems.contains("'hurry' in text"))
        #expect(problems.contains("em-dash"))
        #expect(problems.contains("unknown token {unknown}"))
        #expect(problems.contains("unclosed token"))
    }

    @Test func everyTokenIsKnownAndFilled() throws {
        let catalog = try Self.catalog.get()
        var used: Set<String> = []
        for lesson in catalog.lessons {
            let texts = [lesson.body] + lesson.checks.flatMap {
                [$0.question, $0.reason] + $0.options
            }
            for text in texts {
                let characters = Array(text)
                var index = 0
                while index < characters.count {
                    guard characters[index] == "{" else {
                        index += 1
                        continue
                    }
                    var end = index + 1
                    while end < characters.count && characters[end] != "}" { end += 1 }
                    if end < characters.count {
                        let token = String(characters[(index + 1)..<end])
                        used.insert(token)
                        #expect(LessonCatalog.allowedTokens.contains(token))
                    }
                    index = end + 1
                }
            }
        }
        #expect(used == ["protein", "calories", "weightUnit"])
    }

    // MARK: Progress

    @Test func readingKeepsTheFirstDateAndAnswersAreKeptInOrder() {
        var progress = LearningProgress()
        progress.markRead(lessonID: "a", on: day(0))
        progress.markRead(lessonID: "a", on: day(2))
        progress.markRead(lessonID: "b", on: day(1))
        #expect(progress.readCount == 2)
        #expect(progress.readLessons["a"] == day(0))
        #expect(progress.isRead("b"))
        #expect(!progress.isRead("c"))

        progress.recordAnswer(lessonID: "a", checkID: "q1", optionIndex: 2, isCorrect: true, on: day(0))
        progress.recordAnswer(lessonID: "a", checkID: "q2", optionIndex: 0, isCorrect: false, on: day(1))
        progress.recordAnswer(lessonID: "a", checkID: "q1", optionIndex: 1, isCorrect: true, on: day(2))
        #expect(progress.answers.count == 3)
        #expect(progress.hasPassed(lessonID: "a", checkID: "q1"))
        #expect(!progress.hasPassed(lessonID: "a", checkID: "q2"))
        #expect(progress.passedCheckIDs == ["a/q1"])
        #expect(progress.recentAccuracy == 2.0 / 3.0)

        let data = try? JSONEncoder().encode(progress)
        let decoded = data.flatMap { try? JSONDecoder().decode(LearningProgress.self, from: $0) }
        #expect(decoded == progress)
    }

    @Test func recentAccuracyUsesOnlyTheLastTenAnswers() {
        let early = progress(read: 0, answers: Array(repeating: false, count: 5))
        #expect(early.recentAnswers.count == 5)
        var mixed = early
        for index in 0..<10 {
            mixed.recordAnswer(
                lessonID: "a", checkID: "late\(index)", optionIndex: 0,
                isCorrect: index < 8, on: day(index)
            )
        }
        #expect(mixed.recentAnswers.count == 10)
        #expect(mixed.recentAccuracy == 0.8)
        #expect(LearningProgress().recentAccuracy == nil)
    }

    @Test func weeklyLessonShowsAtMostOnceAWeek() throws {
        let catalog = try Self.catalog.get()
        var progress = LearningProgress()
        #expect(progress.weeklyLesson(from: catalog, today: today, calendar: calendar)?.id == catalog.lessons[0].id)

        progress.markWeeklyCardShown(lessonID: catalog.lessons[0].id, on: today, calendar: calendar)
        #expect(progress.weeklyLesson(from: catalog, today: today, calendar: calendar) == nil)
        #expect(progress.weeklyLesson(from: catalog, today: day(2), calendar: calendar) == nil)
        #expect(progress.weeklyLesson(from: catalog, today: day(-2), calendar: calendar) == nil)

        // Next week it comes back, still pointing at the first unread lesson.
        #expect(progress.weeklyLesson(from: catalog, today: day(7), calendar: calendar)?.id == catalog.lessons[0].id)
        progress.markRead(lessonID: catalog.lessons[0].id, on: day(7))
        #expect(progress.weeklyLesson(from: catalog, today: day(8), calendar: calendar) == nil)
        #expect(progress.weeklyLesson(from: catalog, today: day(14), calendar: calendar)?.id == catalog.lessons[1].id)
    }

    @Test func weeklyLessonStopsWhenAllAreRead() throws {
        let catalog = try Self.catalog.get()
        var progress = LearningProgress()
        for id in catalog.lessons.map(\.id) { progress.markRead(lessonID: id, on: day(-30)) }
        #expect(progress.weeklyLesson(from: catalog, today: today, calendar: calendar) == nil)
    }

    // MARK: Coach mode

    @Test func advisorNeedsSixLessonsAndEightyPercent() {
        #expect(CoachModeAdvisor.suggestion(progress: progress(read: 5, answers: Array(repeating: true, count: 10)), current: .guided) == nil)
        #expect(CoachModeAdvisor.suggestion(progress: progress(read: 6, answers: []), current: .guided) == nil)
        #expect(CoachModeAdvisor.suggestion(progress: progress(read: 6, answers: Array(repeating: true, count: 10)), current: .guided) == .shared)
        #expect(CoachModeAdvisor.suggestion(progress: progress(read: 6, answers: Array(repeating: true, count: 8) + [false, false]), current: .guided) == .shared)
        #expect(CoachModeAdvisor.suggestion(progress: progress(read: 6, answers: Array(repeating: true, count: 7) + [false, false, false]), current: .guided) == nil)
    }

    @Test func advisorUsesOnlyTheLastTenAnswers() {
        let badStart = Array(repeating: false, count: 5) + Array(repeating: true, count: 10)
        #expect(CoachModeAdvisor.suggestion(progress: progress(read: 6, answers: badStart), current: .guided) == .shared)

        let badEnd = Array(repeating: true, count: 12) + [false, false, false]
        #expect(CoachModeAdvisor.suggestion(progress: progress(read: 8, answers: badEnd), current: .guided) == nil)
    }

    @Test func advisorNeverSkipsALevelAndNeverSuggestsDown() {
        let strong = progress(read: 12, answers: Array(repeating: true, count: 10))
        #expect(CoachModeAdvisor.suggestion(progress: strong, current: .guided) == .shared)
        #expect(CoachModeAdvisor.suggestion(progress: strong, current: .shared) == .independent)
        #expect(CoachModeAdvisor.suggestion(progress: strong, current: .independent) == nil)

        let weak = progress(read: 12, answers: Array(repeating: false, count: 10))
        #expect(CoachModeAdvisor.suggestion(progress: weak, current: .guided) == nil)
        #expect(CoachModeAdvisor.suggestion(progress: weak, current: .shared) == nil)
        #expect(CoachModeAdvisor.suggestion(progress: weak, current: .independent) == nil)

        #expect(CoachMode.guided.next == .shared)
        #expect(CoachMode.shared.next == .independent)
        #expect(CoachMode.independent.next == nil)
    }
}
