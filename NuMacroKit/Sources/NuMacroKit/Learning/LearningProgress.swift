// NuMacroKit/Sources/NuMacroKit/Learning/LearningProgress.swift — lessons read, skill-check answers and the weekly lesson card.
import Foundation

/// What the user has learned so far. Saved on the phone and cleared by delete all data.
public struct LearningProgress: Codable, Sendable, Equatable {
    /// One skill-check answer. Answers are kept oldest first so the last 10 can be checked.
    public struct Answer: Codable, Sendable, Equatable {
        public let lessonID: String
        public let checkID: String
        public let optionIndex: Int
        public let isCorrect: Bool
        public let date: Date

        public init(
            lessonID: String, checkID: String, optionIndex: Int, isCorrect: Bool, date: Date
        ) {
            self.lessonID = lessonID
            self.checkID = checkID
            self.optionIndex = optionIndex
            self.isCorrect = isCorrect
            self.date = date
        }
    }

    /// First time each lesson was marked read, by lesson id.
    public var readLessons: [String: Date]
    /// Every check answer, oldest first.
    public var answers: [Answer]
    /// Start of the calendar week the Today lesson card was last shown.
    public var lastWeeklyCardWeekStart: Date?
    /// The lesson that card showed.
    public var lastWeeklyCardLessonID: String?

    public init(
        readLessons: [String: Date] = [:],
        answers: [Answer] = [],
        lastWeeklyCardWeekStart: Date? = nil,
        lastWeeklyCardLessonID: String? = nil
    ) {
        self.readLessons = readLessons
        self.answers = answers
        self.lastWeeklyCardWeekStart = lastWeeklyCardWeekStart
        self.lastWeeklyCardLessonID = lastWeeklyCardLessonID
    }

    // MARK: Reading and answers

    public var readLessonIDs: Set<String> {
        Set(readLessons.keys)
    }

    /// How many different lessons were read.
    public var readCount: Int {
        readLessons.count
    }

    public func isRead(_ lessonID: String) -> Bool {
        readLessons[lessonID] != nil
    }

    /// First time the lesson was read is kept; later calls don't move the date.
    public mutating func markRead(lessonID: String, on date: Date) {
        if readLessons[lessonID] == nil { readLessons[lessonID] = date }
    }

    /// Checks the user has ever answered right, keyed by lesson and check id.
    public var passedCheckIDs: Set<String> {
        Set(answers.filter(\.isCorrect).map(\.checkKey))
    }

    public func hasPassed(lessonID: String, checkID: String) -> Bool {
        answers.contains { $0.lessonID == lessonID && $0.checkID == checkID && $0.isCorrect }
    }

    public mutating func recordAnswer(
        lessonID: String, checkID: String, optionIndex: Int, isCorrect: Bool, on date: Date
    ) {
        answers.append(
            Answer(
                lessonID: lessonID, checkID: checkID, optionIndex: optionIndex,
                isCorrect: isCorrect, date: date
            )
        )
    }

    /// The last 10 answers, or all of them when there are fewer.
    public var recentAnswers: [Answer] {
        Array(answers.suffix(10))
    }

    /// Share of right answers in the last 10 (or all so far). Nil before any answer.
    public var recentAccuracy: Double? {
        let recent = recentAnswers
        guard !recent.isEmpty else { return nil }
        return Double(recent.filter(\.isCorrect).count) / Double(recent.count)
    }

    // MARK: Weekly lesson card

    /// Start of the calendar week that contains `date`.
    public static func weekStart(for date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// The lesson Today may show this week: the first unread lesson, at most one card a week,
    /// and none when a lesson was already read this week.
    public func weeklyLesson(
        from catalog: LessonCatalog, today: Date, calendar: Calendar = .current
    ) -> Lesson? {
        let week = Self.weekStart(for: today, calendar: calendar)
        if let shown = lastWeeklyCardWeekStart,
           calendar.isDate(Self.weekStart(for: shown, calendar: calendar), inSameDayAs: week) {
            return nil
        }
        let readThisWeek = readLessons.values.contains {
            calendar.isDate(Self.weekStart(for: $0, calendar: calendar), inSameDayAs: week)
        }
        if readThisWeek { return nil }
        return catalog.lessons.first { readLessons[$0.id] == nil }
    }

    /// Records that Today showed the weekly card, so it stays away for the rest of the week.
    public mutating func markWeeklyCardShown(
        lessonID: String, on date: Date, calendar: Calendar = .current
    ) {
        lastWeeklyCardWeekStart = Self.weekStart(for: date, calendar: calendar)
        lastWeeklyCardLessonID = lessonID
    }
}

private extension LearningProgress.Answer {
    var checkKey: String { "\(lessonID)/\(checkID)" }
}
