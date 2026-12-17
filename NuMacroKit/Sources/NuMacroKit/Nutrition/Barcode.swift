// NuMacroKit/Sources/NuMacroKit/Nutrition/Barcode.swift — barcode check digits, UPC-E expansion and food ids.
import Foundation

/// Normalises scanned barcode numbers into the 8 or 13 digit codes used in food ids.
public enum Barcode {
    /// Digits only, with a valid check digit. 12 digits get a leading 0. UPC-E expands to UPC-A
    /// first (then gets the leading 0); EAN-8 stays 8 digits. Anything else returns nil.
    public static func normalized(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.unicodeScalars.allSatisfy({ $0.value >= 48 && $0.value <= 57 }) else {
            return nil
        }
        switch trimmed.count {
        case 8:
            if let expanded = expandUPCE(trimmed) { return "0" + expanded }
            if isValidCheckDigit(trimmed) { return trimmed }
            return nil
        case 12:
            guard isValidCheckDigit(trimmed) else { return nil }
            return "0" + trimmed
        case 13:
            guard isValidCheckDigit(trimmed) else { return nil }
            return trimmed
        default:
            return nil
        }
    }

    /// The id a food scanned from this code is saved under.
    public static func foodID(for raw: String) -> String? {
        normalized(raw).map { "barcode:\($0)" }
    }

    private static func isValidCheckDigit(_ code: String) -> Bool {
        guard let last = code.last?.wholeNumberValue else { return false }
        return checkDigit(for: String(code.dropLast())) == last
    }

    /// Weights alternate 3 and 1 from the rightmost data digit.
    private static func checkDigit(for data: String) -> Int {
        var sum = 0
        for (index, character) in data.reversed().enumerated() {
            let digit = character.wholeNumberValue ?? 0
            sum += digit * (index.isMultiple(of: 2) ? 3 : 1)
        }
        return (10 - sum % 10) % 10
    }

    /// Expands an 8-digit UPC-E code to its 12-digit UPC-A form, or nil when it isn't one.
    private static func expandUPCE(_ code: String) -> String? {
        let digits = code.compactMap(\.wholeNumberValue)
        guard digits.count == 8, digits[0] == 0 || digits[0] == 1 else { return nil }
        let numberSystem = digits[0]
        let d1 = digits[1], d2 = digits[2], d3 = digits[3]
        let d4 = digits[4], d5 = digits[5], d6 = digits[6]
        let body: [Int]
        switch d6 {
        case 0...2:
            body = [numberSystem, d1, d2, d6, 0, 0, 0, 0, d3, d4, d5]
        case 3:
            body = [numberSystem, d1, d2, d3, 0, 0, 0, 0, 0, d4, d5]
        case 4:
            body = [numberSystem, d1, d2, d3, d4, 0, 0, 0, 0, 0, d5]
        default:
            body = [numberSystem, d1, d2, d3, d4, d5, 0, 0, 0, 0, d6]
        }
        let bodyText = body.map(String.init).joined()
        let check = checkDigit(for: bodyText)
        guard check == digits[7] else { return nil }
        return bodyText + String(check)
    }
}

/// What a barcode lookup found.
public enum BarcodeResult: Sendable, Equatable {
    case found(Food)
    case incomplete(FoodDraft)
    case notFound
}

/// What is known about a scanned food when its label values are incomplete.
public struct FoodDraft: Codable, Sendable, Equatable {
    /// The barcode food id, like `barcode:0012000161155`.
    public var id: String
    public var name: String
    public var brand: String?
    public var caloriesPer100g: Double?
    public var proteinPer100g: Double?
    public var carbsPer100g: Double?
    public var fatPer100g: Double?
    public var servingGrams: Double?
    public var isLiquid: Bool
    public var allergens: [Allergen]?

    public init(
        id: String, name: String, brand: String? = nil,
        caloriesPer100g: Double? = nil, proteinPer100g: Double? = nil,
        carbsPer100g: Double? = nil, fatPer100g: Double? = nil,
        servingGrams: Double? = nil, isLiquid: Bool = false, allergens: [Allergen]? = nil
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.caloriesPer100g = caloriesPer100g
        self.proteinPer100g = proteinPer100g
        self.carbsPer100g = carbsPer100g
        self.fatPer100g = fatPer100g
        self.servingGrams = servingGrams
        self.isLiquid = isLiquid
        self.allergens = allergens
    }
}
