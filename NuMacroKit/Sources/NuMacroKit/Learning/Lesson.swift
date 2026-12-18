// NuMacroKit/Sources/NuMacroKit/Learning/Lesson.swift — a 2-minute lesson, the bundled catalog and its rules.
import Foundation

/// One short lesson: a title, plain words read in about 2 minutes, and 1 to 3 skill checks.
/// Words in braces like `{protein}` are filled by the app with the user's own numbers.
public struct Lesson: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var body: String
    public var checks: [SkillCheck]

    public init(id: String, title: String, body: String, checks: [SkillCheck]) {
        self.id = id
        self.title = title
        self.body = body
        self.checks = checks
    }

    /// Words in the lesson body, counted on whitespace. Each lesson is 150 words or fewer.
    public var wordCount: Int {
        body.split { $0.isWhitespace }.count
    }
}

/// The bundled lessons, in their fixed order. Rules are in plan 2.14.
public struct LessonCatalog: Codable, Sendable, Equatable {
    public enum LoadError: Error, Equatable {
        case missingData
    }

    public var lessons: [Lesson]

    public init(lessons: [Lesson]) {
        self.lessons = lessons
    }

    /// The 12 lessons, in the order Today and Learn show them.
    public static let expectedIDs: [String] = [
        "read-a-food-label",
        "estimate-a-portion",
        "protein-targets",
        "why-weight-moves",
        "calories-vs-trend",
        "choose-a-starting-weight",
        "progressive-overload",
        "reps-in-reserve",
        "rest-and-sleep",
        "eating-out",
        "a-plateau",
        "a-bad-week"
    ]

    /// Tokens lessons may use for the user's own numbers. The app fills them.
    public static let allowedTokens: Set<String> = ["protein", "calories", "weightUnit"]

    /// Words that never belong in a lesson or a reason.
    public static let bannedWords: [String] = ["error", "invalid", "failed", "unsafe", "warning", "hurry", "wrong"]

    /// A lesson body is at most this many words.
    public static let maximumWords = 150

    /// Decodes and checks a lesson file from data.
    public static func load(data: Data) throws -> LessonCatalog {
        try JSONDecoder().decode(LessonCatalog.self, from: data)
    }

    /// Decodes and checks a lesson file on disk.
    public static func load(contentsOf url: URL) throws -> LessonCatalog {
        let data = try Data(contentsOf: url)
        return try load(data: data)
    }

    /// The lesson with this id, if it exists.
    public func lesson(id: String) -> Lesson? {
        lessons.first { $0.id == id }
    }

    /// One line per broken rule. Empty means the catalog is valid.
    public func problems() -> [String] {
        var lines: [String] = []
        let ids = lessons.map(\.id)
        if ids != Self.expectedIDs {
            if ids.count != Self.expectedIDs.count {
                lines.append("expected \(Self.expectedIDs.count) lessons, found \(ids.count)")
            } else {
                lines.append("lessons are not in the expected order")
            }
            let expectedSet = Set(Self.expectedIDs)
            for id in ids where !expectedSet.contains(id) { lines.append("\(id): unexpected lesson") }
            for id in Self.expectedIDs where !ids.contains(id) { lines.append("\(id): missing lesson") }
        }
        var seenLessons: Set<String> = []
        for (index, lesson) in lessons.enumerated() {
            let label = lesson.id.isEmpty ? "lesson \(index + 1)" : lesson.id
            if !seenLessons.insert(lesson.id).inserted { lines.append("\(label): used more than once") }
            if !Self.isKebab(lesson.id) { lines.append("\(label): id is not kebab-case") }
            if lesson.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                lines.append("\(label): title is empty")
            }
            if lesson.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                lines.append("\(label): body is empty")
            }
            if lesson.wordCount > Self.maximumWords {
                lines.append("\(label): \(lesson.wordCount) words, over \(Self.maximumWords)")
            }
            if !(1...3).contains(lesson.checks.count) {
                lines.append("\(label): needs 1 to 3 checks, found \(lesson.checks.count)")
            }
            for text in [lesson.title, lesson.body] {
                lines += Self.textProblems(in: text, label: label)
            }
            var seenChecks: Set<String> = []
            for check in lesson.checks {
                let checkLabel = "\(label)/\(check.id)"
                if !seenChecks.insert(check.id).inserted { lines.append("\(checkLabel): used more than once") }
                if !Self.isKebab(check.id) { lines.append("\(checkLabel): id is not kebab-case") }
                if check.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    lines.append("\(checkLabel): question is empty")
                }
                if check.options.count != 3 {
                    lines.append("\(checkLabel): needs 3 options, found \(check.options.count)")
                }
                if check.options.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                    lines.append("\(checkLabel): an option is empty")
                }
                if Set(check.options).count != check.options.count {
                    lines.append("\(checkLabel): options repeat")
                }
                if !check.options.indices.contains(check.answerIndex) {
                    lines.append("\(checkLabel): answer index out of range")
                }
                if check.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    lines.append("\(checkLabel): reason is empty")
                }
                for text in [check.question, check.reason] + check.options {
                    lines += Self.textProblems(in: text, label: checkLabel)
                }
            }
        }
        return lines
    }

    // MARK: Rules

    private static func textProblems(in text: String, label: String) -> [String] {
        var lines: [String] = []
        if text.contains("—") || text.contains("–") { lines.append("\(label): em-dash or en-dash in text") }
        let lower = text.lowercased()
        for word in bannedWords where lower.contains(word) {
            lines.append("\(label): '\(word)' in text")
        }
        lines += tokenProblems(in: text, label: label)
        return lines
    }

    private static func tokenProblems(in text: String, label: String) -> [String] {
        var lines: [String] = []
        let characters = Array(text)
        var index = 0
        while index < characters.count {
            if characters[index] == "{" {
                var end = index + 1
                while end < characters.count && characters[end] != "}" { end += 1 }
                guard end < characters.count else {
                    lines.append("\(label): unclosed token")
                    break
                }
                let token = String(characters[(index + 1)..<end])
                if !allowedTokens.contains(token) {
                    lines.append("\(label): unknown token {\(token)}")
                }
                index = end + 1
            } else if characters[index] == "}" {
                lines.append("\(label): stray closing brace")
                index += 1
            } else {
                index += 1
            }
        }
        return lines
    }

    private static func isKebab(_ text: String) -> Bool {
        guard !text.isEmpty, text.first != "-", text.last != "-" else { return false }
        return text.allSatisfy { $0.isLowercase && $0.isASCII || $0.isNumber || $0 == "-" }
    }
}
