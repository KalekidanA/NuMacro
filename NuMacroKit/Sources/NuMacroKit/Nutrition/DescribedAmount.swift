// NuMacroKit/Sources/NuMacroKit/Nutrition/DescribedAmount.swift — reads amounts as people say them, like "half a cup" or "200g".
import Foundation

/// The on-device model misreads numbers, so it only copies the words and this does the reading.
enum DescribedAmount {
    private static let numbers: [String: Double] = [
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
        "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "fifteen": 15, "twenty": 20, "fifty": 50, "hundred": 100,
        "couple": 2, "dozen": 12, "half": 0.5, "quarter": 0.25,
        "½": 0.5, "¼": 0.25, "¾": 0.75, "⅓": 1.0 / 3, "⅔": 2.0 / 3
    ]
    /// Every spelling, and the name `DescribedMeal` uses for it.
    private static let units: [String: String] = {
        var units: [String: String] = [
            "gr": "g", "gram": "g", "kilo": "kg", "kilogram": "kg", "lbs": "lb", "pound": "lb", "ounce": "oz",
            "milliliter": "ml", "millilitre": "ml", "liter": "l", "litre": "l", "tablespoon": "tbsp", "teaspoon": "tsp",
            "big": "large"
        ]
        for unit in [
            "g", "kg", "lb", "oz", "ml", "l", "tbsp", "tsp", "cup", "slice", "piece", "strip", "scoop", "can", "bottle",
            "glass", "bowl", "packet", "package", "bar", "stick", "patty", "fillet", "link", "serving", "handful",
            "small", "medium", "large"
        ] {
            units[unit] = unit
        }
        return units
    }()

    /// 1 and no unit when the text has neither.
    static func read(_ text: String) -> (quantity: Double, unit: String?) {
        var sum = 0.0
        var product: Double?
        var unit: String?
        var lastWasWhole = false
        let words = tokens(in: text)
        for (index, word) in words.enumerated() {
            if word == "and" {
                // "two and a half"
                sum += product ?? 0
                product = nil
                lastWasWhole = false
            } else if let value = number(word) {
                if lastWasWhole, value < 1 {
                    // "1 1/2"
                    sum += product ?? 0
                    product = value
                } else {
                    product = (product ?? 1) * value
                }
                lastWasWhole = word.first?.isNumber == true && value >= 1
            } else {
                lastWasWhole = false
                guard unit == nil, let found = self.unit(word) else { continue }
                unit = found == "oz" && index > 0 && ["fl", "fluid"].contains(words[index - 1]) ? "fl oz" : found
            }
        }
        let quantity = sum + (product ?? 0)
        return (quantity > 0 && quantity.isFinite ? quantity : 1, unit)
    }

    static func unit(_ word: String) -> String? {
        if let unit = units[word] { return unit }
        for ending in ["es", "s"] where word.hasSuffix(ending) {
            if let unit = units[String(word.dropLast(ending.count))] { return unit }
        }
        return nil
    }

    /// Words, numbers and fractions. "150g" is two tokens.
    static func tokens(in text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        func isNumeric(_ character: Character) -> Bool { character.isNumber || "./,".contains(character) }
        // "1½" is two numbers.
        func isFraction(_ character: Character) -> Bool { character.isNumber && numbers[String(character)] != nil }
        for character in text.lowercased() {
            let belongs = character.isLetter || isNumeric(character)
            let continues = current.last.map {
                isNumeric($0) == isNumeric(character) && !isFraction($0) && !isFraction(character)
            } ?? true
            if !belongs || !continues {
                if !current.isEmpty { tokens.append(current) }
                current = ""
            }
            if belongs { current.append(character) }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".,/")) }.filter { !$0.isEmpty }
    }

    private static func number(_ word: String) -> Double? {
        if let value = numbers[word] { return value }
        let parts = word.split(separator: "/")
        if parts.count == 2, let top = Double(parts[0]), let bottom = Double(parts[1]), bottom > 0 { return top / bottom }
        // "1,000" is a thousand, "1,5" is one and a half.
        if let comma = word.lastIndex(of: ","), word.distance(from: comma, to: word.endIndex) != 4 {
            return Double(word.replacingOccurrences(of: ",", with: "."))
        }
        return Double(word.replacingOccurrences(of: ",", with: ""))
    }
}

extension DescribedItem {
    /// From copied words, like "half a cup" and "oats". A unit may also sit in front of the food: "slices of toast".
    public init(amountText: String, food: String) {
        let amount = DescribedAmount.read(amountText)
        var name = food.trimmingCharacters(in: .whitespacesAndNewlines)
        var unit = amount.unit
        let words = name.split(separator: " ").map(String.init)
        if words.count > 2, words[1].lowercased() == "of", let found = DescribedAmount.unit(words[0].lowercased()) {
            unit = unit ?? found
            name = words.dropFirst(2).joined(separator: " ")
        }
        self.init(food: name, quantity: amount.quantity, unit: unit)
    }
}
