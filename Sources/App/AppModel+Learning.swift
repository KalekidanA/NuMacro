// Sources/App/AppModel+Learning.swift — lessons, skill-check answers, the weekly lesson card and coach mode.
import Foundation
import NuMacroKit
import OSLog
import SwiftData

private let learningLogger = Logger(subsystem: "com.upbeamtech.numacro", category: "learning")

/// Loads the bundled lessons from `lessons.json` in the app bundle.
enum LessonCatalogLoader {
    static func load(bundle: Bundle = .main) -> LessonCatalog {
        guard let url = bundle.url(forResource: "lessons", withExtension: "json"),
              let catalog = try? LessonCatalog.load(contentsOf: url) else {
            learningLogger.error("Could not load lessons.json")
            return LessonCatalog(lessons: [])
        }
        return catalog
    }
}

extension AppModel {
    // MARK: Lessons

    /// Every bundled lesson, in order. Empty when the file can't be read.
    var lessons: [Lesson] {
        lessonCatalog?.lessons ?? []
    }

    /// The lesson with this id, if it exists.
    func lesson(_ id: String) -> Lesson? {
        lessonCatalog?.lesson(id: id)
    }

    /// True once the user marked the lesson read.
    func isLessonRead(_ lessonID: String) -> Bool {
        learningProgress.isRead(lessonID)
    }

    /// True when the user has ever answered this check right.
    func passedCheck(_ check: SkillCheck, in lesson: Lesson) -> Bool {
        learningProgress.hasPassed(lessonID: lesson.id, checkID: check.id)
    }

    /// Lessons marked read.
    var readLessonCount: Int {
        learningProgress.readCount
    }

    /// Marks a lesson read. Safe to call again: the first date is kept.
    func markLessonRead(_ lessonID: String, now: Date = .now) throws {
        guard lesson(lessonID) != nil, !isLessonRead(lessonID) else { return }
        var updated = learningProgress
        updated.markRead(lessonID: lessonID, on: now)
        try saveLearning(updated)
    }

    /// Records a skill-check answer and returns whether it was right. The reason is shown either way.
    @discardableResult
    func answer(_ check: SkillCheck, in lesson: Lesson, optionIndex: Int, now: Date = .now) throws -> Bool {
        let isCorrect = check.isCorrect(optionIndex)
        var updated = learningProgress
        updated.recordAnswer(
            lessonID: lesson.id, checkID: check.id, optionIndex: optionIndex,
            isCorrect: isCorrect, on: now
        )
        try saveLearning(updated)
        return isCorrect
    }

    // MARK: Weekly lesson card

    /// The lesson Today may show this week, at most once a week and only when unread lessons remain.
    func weeklyLesson(on today: Date = .now) -> Lesson? {
        guard let catalog = lessonCatalog else { return nil }
        return learningProgress.weeklyLesson(from: catalog, today: today, calendar: calendar)
    }

    /// Records that Today showed the weekly card, so it stays away for the rest of the week.
    func markWeeklyLessonShown(_ lessonID: String, now: Date = .now) throws {
        var updated = learningProgress
        updated.markWeeklyCardShown(lessonID: lessonID, on: now, calendar: calendar)
        try saveLearning(updated)
    }

    // MARK: Coach mode

    /// The next level the advisor suggests, or nil. Never moves on its own.
    var coachModeSuggestion: CoachMode? {
        CoachModeAdvisor.suggestion(progress: learningProgress, current: coachMode)
    }

    /// Saves the chosen coach mode in `UserDefaults` under `coachMode`.
    func setCoachMode(_ mode: CoachMode) {
        coachMode = mode
    }

    /// Accepts the advisor's suggestion. Does nothing when there is none.
    func acceptCoachModeSuggestion() {
        guard let next = coachModeSuggestion else { return }
        coachMode = next
    }

    /// Clears progress and coach mode. Only needed after deleting everything.
    func forgetLearning() {
        learningProgress = LearningProgress()
        coachMode = .guided
        defaults.removeObject(forKey: Key.coachMode)
    }

    // MARK: Storage

    /// Reads saved learning progress. Called at launch and after deleting everything.
    func reloadLearning() throws {
        learningProgress = try context.fetch(FetchDescriptor<LearningRecord>()).first.map { try $0.progress }
            ?? LearningProgress()
    }

    private func saveLearning(_ updated: LearningProgress) throws {
        let existing = try context.fetch(FetchDescriptor<LearningRecord>()).first
        try commit({
            if let existing {
                try existing.update(updated)
            } else {
                context.insert(try LearningRecord(updated))
            }
        }, reload: .learning)
    }
}
