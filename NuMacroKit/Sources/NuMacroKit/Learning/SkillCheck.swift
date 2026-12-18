// NuMacroKit/Sources/NuMacroKit/Learning/SkillCheck.swift — one multiple-choice skill question inside a lesson.
import Foundation

/// A short question that checks one idea from a lesson. Always 3 options, one right answer,
/// and a one-line reason shown after any answer. Reasons explain; they never score or scold.
public struct SkillCheck: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var question: String
    public var options: [String]
    /// Index into `options` of the right answer.
    public var answerIndex: Int
    /// Shown after any answer, right or not.
    public var reason: String

    public init(id: String, question: String, options: [String], answerIndex: Int, reason: String) {
        self.id = id
        self.question = question
        self.options = options
        self.answerIndex = answerIndex
        self.reason = reason
    }

    /// True when the chosen option index is the right answer.
    public func isCorrect(_ optionIndex: Int) -> Bool {
        optionIndex == answerIndex
    }
}
