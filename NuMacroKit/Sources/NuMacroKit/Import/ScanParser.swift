// NuMacroKit/Sources/NuMacroKit/Import/ScanParser.swift — turns report lines and optional model strings into a scan draft.
import Foundation

/// Strings the on-device model copied from a report. Nil or empty when the model found nothing.
/// Kept as strings so the model never converts units or invents numbers.
public struct ScanModelFields: Codable, Sendable, Equatable {
    public var reportDate: String?
    public var weight: String?
    public var bodyFatPercent: String?
    public var leanMass: String?
    public var fatMass: String?
    public var boneMass: String?
    public var visceralFat: String?
    public var skeletalMuscleMass: String?
    public var restingEnergy: String?
    public var kind: String?

    public init(
        reportDate: String? = nil,
        weight: String? = nil,
        bodyFatPercent: String? = nil,
        leanMass: String? = nil,
        fatMass: String? = nil,
        boneMass: String? = nil,
        visceralFat: String? = nil,
        skeletalMuscleMass: String? = nil,
        restingEnergy: String? = nil,
        kind: String? = nil
    ) {
        self.reportDate = reportDate
        self.weight = weight
        self.bodyFatPercent = bodyFatPercent
        self.leanMass = leanMass
        self.fatMass = fatMass
        self.boneMass = boneMass
        self.visceralFat = visceralFat
        self.skeletalMuscleMass = skeletalMuscleMass
        self.restingEnergy = restingEnergy
        self.kind = kind
    }
}

/// Reads body-scan values from recognized text. Rules are in plan 2.12 step 3.
public enum ScanParser {
    public static func parse(lines: [String], modelFields: ScanModelFields? = nil) -> ScanDraft {
        var draft = ScanDraft()
        let joined = lines.joined(separator: "\n")
        draft.kind = kind(in: joined)
        draft.date = scanDate(in: lines)

        for line in lines {
            guard let (field, remainder) = match(line) else { continue }
            guard draft.value(for: field) == nil else { continue }
            if let value = parseValue(field, in: remainder) {
                draft.setValue(value, for: field)
            }
        }

        if let model = modelFields {
            let text = compact(joined)
            if draft.kind == .other, let kindText = model.kind, appears(kindText, in: text) {
                draft.kind = kind(in: kindText)
            }
            if draft.date == nil, let dateText = model.reportDate, appears(dateText, in: text) {
                draft.date = parseDate(dateText)
            }
            fill(&draft, field: .weight, from: model.weight, in: text)
            fill(&draft, field: .bodyFatPercent, from: model.bodyFatPercent, in: text)
            fill(&draft, field: .leanMass, from: model.leanMass, in: text)
            fill(&draft, field: .fatMass, from: model.fatMass, in: text)
            fill(&draft, field: .skeletalMuscle, from: model.skeletalMuscleMass, in: text)
            fill(&draft, field: .visceralFat, from: model.visceralFat, in: text)
            fill(&draft, field: .restingEnergy, from: model.restingEnergy, in: text)
        }
        return draft
    }

    // MARK: Model fields

    private static func fill(_ draft: inout ScanDraft, field: ScanField, from string: String?, in text: String) {
        guard draft.value(for: field) == nil, let string else { return }
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard appears(trimmed, in: text) else { return }
        guard let value = parseValue(field, in: trimmed) else { return }
        draft.setValue(value, for: field)
    }

    /// Whether a string the model returned really appears in the recognized text.
    private static func appears(_ string: String, in compactText: String) -> Bool {
        let needle = compact(string)
        return !needle.isEmpty && compactText.contains(needle)
    }

    private static func compact(_ text: String) -> String {
        text.lowercased().components(separatedBy: .whitespacesAndNewlines).joined()
    }

    // MARK: Labels

    private static func match(_ line: String) -> (ScanField, String)? {
        let lower = line.lowercased()

        if lower.contains("visceral"),
           let rest = remainder(in: line, labels: ["visceral fat level", "visceral fat", "visceral"]) {
            return (.visceralFat, rest)
        }
        if lower.contains("skeletal muscle") || hasWord(lower, "smm"),
           let rest = remainder(in: line, labels: ["skeletal muscle mass", "skeletal muscle", "smm"]) {
            return (.skeletalMuscle, rest)
        }
        if (lower.contains("fat mass") || lower.contains("fat weight")),
           let rest = remainder(in: line, labels: ["body fat mass", "fat mass", "fat weight"]) {
            return (.fatMass, rest)
        }
        // InBody reports list "Soft Lean Mass" next to "Lean Body Mass"; it is not lean mass.
        if !lower.contains("soft lean"), !hasWord(lower, "slm"),
           lower.contains("lean body mass") || lower.contains("lean mass") || hasWord(lower, "lbm")
            || hasWord(lower, "ffm") || lower.contains("fat free mass") || lower.contains("fat-free mass"),
           let rest = remainder(in: line, labels: ["lean body mass", "lean mass", "lbm", "ffm", "fat free mass", "fat-free mass"]) {
            return (.leanMass, rest)
        }
        if let rest = remainder(in: line, labels: [
            "percent body fat", "body fat percentage", "body fat percent", "body fat %",
            "body fat", "pbf", "% fat", "fat %", "fat percent", "percent fat"
        ]) {
            return (.bodyFatPercent, rest)
        }
        if lower.contains("weight"),
           !["ideal", "target", "desired", "height", "lean", "fat", "visceral", "muscle"].contains(where: lower.contains),
           let rest = remainder(in: line, labels: ["total body weight", "body weight", "weight"]) {
            return (.weight, rest)
        }
        if lower.contains("basal metabolic rate") || lower.contains("resting metabolic rate")
            || lower.contains("resting energy") || hasWord(lower, "bmr") || hasWord(lower, "rmr"),
           let rest = remainder(in: line, labels: [
               "basal metabolic rate", "resting metabolic rate", "resting energy expenditure", "resting energy", "bmr", "rmr"
           ]) {
            return (.restingEnergy, rest)
        }
        return nil
    }

    private static func remainder(in line: String, labels: [String]) -> String? {
        for label in labels {
            if let range = line.range(of: label, options: [.caseInsensitive]) {
                return String(line[range.upperBound...])
            }
        }
        return nil
    }

    private static func kind(in text: String) -> ScanKind {
        let lower = text.lowercased()
        if lower.contains("dexa") || hasWord(lower, "dxa") { return .dexa }
        if lower.contains("inbody") || lower.contains("in body") { return .inBody }
        return .other
    }

    // MARK: Values

    private static func parseValue(_ field: ScanField, in text: String) -> Double? {
        guard let number = firstNumber(in: text) else { return nil }
        let lower = text.lowercased()
        switch field {
        case .bodyFatPercent, .visceralFat, .restingEnergy:
            return UnitConverter.roundHalfUp(number, decimals: 1)
        case .weight, .leanMass, .fatMass, .skeletalMuscle:
            let kg: Double
            if matches(lower, pattern: "\\b(kgs?|kilograms?)\\b") {
                kg = number
            } else if matches(lower, pattern: "\\b(lbs?|pounds?)\\b") {
                kg = UnitConverter.lbToKg(number)
            } else if matches(lower, pattern: "\\b(grams?|g)\\b") {
                kg = number / 1_000
            } else {
                kg = number
            }
            return UnitConverter.roundHalfUp(kg, decimals: 1)
        }
    }

    private static func firstNumber(in text: String) -> Double? {
        guard let token = firstMatch("-?\\d+(?:[.,]\\d+)*", in: text)?.first else { return nil }
        return parseDoubleToken(token)
    }

    /// Decimal commas work ("18,4"); three-digit comma groups are thousands ("1,850").
    private static func parseDoubleToken(_ token: String) -> Double? {
        var plain = token
        if plain.contains(",") && plain.contains(".") {
            plain = plain.replacingOccurrences(of: ",", with: "")
        } else if plain.contains(",") {
            let parts = plain.split(separator: ",", omittingEmptySubsequences: false)
            if parts.count > 1, let first = parts.first, first.count <= 3,
               parts.dropFirst().allSatisfy({ $0.count == 3 }) {
                plain = parts.joined()
            } else {
                plain = plain.replacingOccurrences(of: ",", with: ".")
            }
        }
        return Double(plain)
    }

    // MARK: Dates

    private static func scanDate(in lines: [String]) -> Date? {
        let keywords = ["date", "scan", "test", "exam", "measured", "performed", "report"]
        var fallback: Date?
        for line in lines {
            guard let date = parseDate(line) else { continue }
            let lower = line.lowercased()
            if keywords.contains(where: lower.contains) { return date }
            if fallback == nil { fallback = date }
        }
        return fallback
    }

    private static func parseDate(_ text: String) -> Date? {
        if let parts = firstMatch("(\\d{4})[-/.](\\d{1,2})[-/.](\\d{1,2})", in: text),
           parts.count == 4, let year = Int(parts[1]), let month = Int(parts[2]), let day = Int(parts[3]) {
            return makeDate(year: year, month: month, day: day)
        }
        if let parts = firstMatch("(\\d{1,2})[/.\\-](\\d{1,2})[/.\\-](\\d{4})", in: text),
           parts.count == 4, let first = Int(parts[1]), let second = Int(parts[2]), let year = Int(parts[3]) {
            // A day over 12 first means day first; otherwise month first.
            if first > 12 {
                return makeDate(year: year, month: second, day: first)
            }
            return makeDate(year: year, month: first, day: second)
        }
        if let parts = firstMatch("(\\d{1,2})\\s+([A-Za-z]{3,9})\\.?,?\\s+(\\d{4})", in: text),
           parts.count == 4, let day = Int(parts[1]), let month = monthNumber(parts[2]), let year = Int(parts[3]) {
            return makeDate(year: year, month: month, day: day)
        }
        if let parts = firstMatch("([A-Za-z]{3,9})\\.?\\s+(\\d{1,2}),?\\s+(\\d{4})", in: text),
           parts.count == 4, let month = monthNumber(parts[1]), let day = Int(parts[2]), let year = Int(parts[3]) {
            return makeDate(year: year, month: month, day: day)
        }
        return nil
    }

    private static func monthNumber(_ name: String) -> Int? {
        let key = String(name.lowercased().prefix(3))
        let months = [
            "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
            "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12
        ]
        return months[key]
    }

    /// Noon local time, so the report's day shows as the same day in most time zones.
    private static func makeDate(year: Int, month: Int, day: Int) -> Date? {
        guard (1...12).contains(month), (1...31).contains(day) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 12
        guard let date = calendar.date(from: components) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year, check.month == month, check.day == day else { return nil }
        return date
    }

    // MARK: Regex helpers

    private static func firstMatch(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let result = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) else {
            return nil
        }
        return (0..<result.numberOfRanges).map { index in
            let range = result.range(at: index)
            return range.location == NSNotFound ? "" : ns.substring(with: range)
        }
    }

    private static func matches(_ text: String, pattern: String) -> Bool {
        firstMatch(pattern, in: text) != nil
    }

    private static func hasWord(_ lower: String, _ word: String) -> Bool {
        matches(lower, pattern: "\\b\(word)\\b")
    }
}
