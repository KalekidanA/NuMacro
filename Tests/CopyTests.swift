// Tests/CopyTests.swift — every user-facing text file stays in the coaching voice: no em-dash, no scary words.
import Foundation
import Testing
@testable import NuMacro

struct CopyTests {
    private static let bannedWords = ["error", "invalid", "failed", "unsafe", "warning", "hurry"]
    private static let dashes = ["\u{2014}", "\u{2013}"]
    /// A lone em-dash is the placeholder shown where a number is not known yet, not prose.
    private static let placeholder = "\u{2014}"

    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    @Test func textFilesFollowTheVoiceRules() throws {
        let files = try textFileURLs()
        #expect(files.count >= 10, "Expected every *Text.swift file and ReminderText.swift")
        for url in files {
            let literals = try stringLiterals(in: url)
            #expect(!literals.isEmpty, "\(url.lastPathComponent) has no string literals")
            for literal in literals {
                try assertCalm(literal, in: url.lastPathComponent)
            }
        }
    }

    @Test func lessonsFollowTheVoiceRules() throws {
        let url = Self.repoRoot.appendingPathComponent("Sources/Resources/lessons.json")
        let data = try Data(contentsOf: url)
        let root = try JSONSerialization.jsonObject(with: data)
        let strings = collectStrings(root)
        #expect(strings.count > 20, "Expected the lesson text in lessons.json")
        for text in strings {
            try assertCalm(text, in: "lessons.json")
        }
    }

    @Test func reminderTextIsCovered() throws {
        let url = Self.repoRoot.appendingPathComponent("Sources/Notifications/ReminderText.swift")
        let literals = try stringLiterals(in: url)
        #expect(!literals.isEmpty)
        for literal in literals {
            try assertCalm(literal, in: "ReminderText.swift")
        }
    }

    // MARK: Helpers

    private func assertCalm(_ text: String, in source: String) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != Self.placeholder else { return }
        for dash in Self.dashes {
            #expect(!text.contains(dash), "Dash in \(source): \(text)")
        }
        let lower = text.lowercased()
        for word in Self.bannedWords {
            #expect(!lower.contains(word), "\(word) in \(source): \(text)")
        }
    }

    /// Every *Text.swift under Sources/Features and ReminderText.swift.
    private func textFileURLs() throws -> [URL] {
        let features = Self.repoRoot.appendingPathComponent("Sources/Features")
        var files: [URL] = []
        let folders = try FileManager.default.contentsOfDirectory(
            at: features, includingPropertiesForKeys: nil
        )
        for folder in folders.sorted(by: { $0.path < $1.path }) {
            let contents = try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil
            )
            files += contents.filter { $0.lastPathComponent.hasSuffix("Text.swift") }
        }
        let reminder = Self.repoRoot.appendingPathComponent("Sources/Notifications/ReminderText.swift")
        files.append(reminder)
        return files.sorted { $0.path < $1.path }
    }

    /// String literals in the Swift source, skipping comment lines.
    private func stringLiterals(in url: URL) throws -> [String] {
        let source = try String(contentsOf: url, encoding: .utf8)
        let pattern = "\"((?:[^\"\\\\]|\\\\.)*)\""
        let regex = try NSRegularExpression(pattern: pattern)
        var results: [String] = []
        for line in source.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("//") { continue }
            let range = NSRange(line.startIndex..<line.endIndex, in: line)
            for match in regex.matches(in: line, range: range) {
                guard let captured = Range(match.range(at: 1), in: line) else { continue }
                results.append(String(line[captured]))
            }
        }
        return results
    }

    private func collectStrings(_ value: Any) -> [String] {
        if let text = value as? String { return [text] }
        if let list = value as? [Any] { return list.flatMap { collectStrings($0) } }
        if let dict = value as? [String: Any] {
            return dict.keys.sorted().flatMap { collectStrings(dict[$0] as Any) }
        }
        return []
    }
}
