// NuMacroKit/Sources/NuMacroKit/Nutrition/BrandedCatalog.swift — reads the bundled branded foods file into rows.
import Foundation

/// One row of `branded.json`: `[gtin13, name, brand, kcal, protein, carbs, fat, fiber, sugar, satFat, sodiumMg,
/// servingGrams, servingLabel, liquid]`. Rules are in plan 2.11 "Branded file rules".
public struct BrandedRow: Sendable, Equatable {
    /// 13 digits, including leading zeros.
    public var barcode: String
    public var name: String
    public var brand: String
    public var per100g: Nutrients
    public var servingGrams: Double
    public var servingLabel: String
    public var isLiquid: Bool

    public init(
        barcode: String, name: String, brand: String = "", per100g: Nutrients,
        servingGrams: Double, servingLabel: String = "serving", isLiquid: Bool = false
    ) {
        self.barcode = barcode
        self.name = name
        self.brand = brand
        self.per100g = per100g
        self.servingGrams = servingGrams
        self.servingLabel = servingLabel
        self.isLiquid = isLiquid
    }

    /// The food value for search results and logging. Made only for rows that are shown.
    public var food: Food {
        Food(
            id: "barcode:\(barcode)", name: name,
            brand: brand.isEmpty ? nil : brand,
            per100g: per100g,
            portions: [FoodPortion(label: servingLabel, grams: servingGrams)],
            isLiquid: isLiquid,
            allergens: nil,
            source: .verified
        )
    }
}

public enum BrandedCatalog {
    public enum LoadError: Error, Equatable {
        case missingFile
        case unreadable
    }

    /// Every usable row in `branded.json`, in file order (sorted by barcode). Takes a moment, so call it off the main thread.
    public static func load() throws -> [BrandedRow] {
        guard let url = Bundle.module.url(forResource: "branded", withExtension: "json") else {
            throw LoadError.missingFile
        }
        let data: Data
        do {
            data = try Data(contentsOf: url, options: .mappedIfSafe)
        } catch {
            throw LoadError.unreadable
        }
        do {
            return try rows(from: data)
        } catch {
            throw LoadError.unreadable
        }
    }

    /// Reads the file format `{"v":1,"rows":[[...]]}`. A row that fails the rule 3 checks is skipped, never a crash.
    static func rows(from data: Data) throws -> [BrandedRow] {
        try data.withUnsafeBytes { raw in
            var parser = Parser(bytes: raw.bindMemory(to: UInt8.self))
            return try parser.parseFile()
        }
    }
}

// MARK: - Reading the file

private struct ParseFailure: Error {}

extension BrandedRow {
    /// Rule 3: the main values are in range and the macros roughly add up to the calories.
    var passesRuleThree: Bool {
        let n = per100g
        guard n.kcal.isFinite, n.kcal >= 0, n.kcal <= 900 else { return false }
        let mains = [n.protein, n.carbs, n.fat]
        guard mains.allSatisfy({ $0.isFinite && $0 >= 0 && $0 <= 100 }) else { return false }
        guard mains.reduce(0, +) <= 105 else { return false }
        let calculated = 4 * n.protein + 4 * n.carbs + 9 * n.fat
        let difference = abs(calculated - n.kcal)
        if difference > 0.35 * n.kcal && difference > 40 { return false }
        return true
    }
}

private struct Parser {
    let bytes: UnsafeBufferPointer<UInt8>
    var position = 0

    private enum Scalar {
        case string(String)
        case number(Double)
        case null
        case bool(Bool)

        var numberValue: Double? {
            if case .number(let value) = self { return value }
            return nil
        }

        /// `.some(nil)` for null, `.some(value)` for a number, nil for anything else.
        var optionalNumber: Double?? {
            switch self {
            case .null: return .some(nil)
            case .number(let value): return .some(value)
            default: return nil
            }
        }
    }

    private func peek() -> UInt8? {
        position < bytes.count ? bytes[position] : nil
    }

    private mutating func skipWhitespace() {
        while let byte = peek(), byte == 0x20 || byte == 0x0A || byte == 0x0D || byte == 0x09 {
            position += 1
        }
    }

    private mutating func expect(_ byte: UInt8) throws {
        guard peek() == byte else { throw ParseFailure() }
        position += 1
    }

    mutating func parseFile() throws -> [BrandedRow] {
        skipWhitespace()
        try expect(0x7B)
        var rows: [BrandedRow] = []
        skipWhitespace()
        if peek() == 0x7D {
            position += 1
            return rows
        }
        while true {
            skipWhitespace()
            let key = try parseString()
            skipWhitespace()
            try expect(0x3A)
            skipWhitespace()
            if key == "rows" {
                rows = try parseRows()
            } else {
                try skipValue()
            }
            skipWhitespace()
            guard let byte = peek() else { throw ParseFailure() }
            if byte == 0x2C {
                position += 1
                continue
            }
            if byte == 0x7D {
                position += 1
                break
            }
            throw ParseFailure()
        }
        skipWhitespace()
        guard position == bytes.count else { throw ParseFailure() }
        return rows
    }

    private mutating func parseRows() throws -> [BrandedRow] {
        try expect(0x5B)
        var rows: [BrandedRow] = []
        rows.reserveCapacity(92_000)
        skipWhitespace()
        if peek() == 0x5D {
            position += 1
            return rows
        }
        while true {
            skipWhitespace()
            if peek() == 0x5B {
                let start = position
                do {
                    if let row = try parseRow(), row.passesRuleThree {
                        rows.append(row)
                    }
                } catch {
                    position = start
                    try skipValue()
                }
            } else {
                try skipValue()
            }
            skipWhitespace()
            guard let byte = peek() else { throw ParseFailure() }
            if byte == 0x2C {
                position += 1
                continue
            }
            if byte == 0x5D {
                position += 1
                break
            }
            throw ParseFailure()
        }
        return rows
    }

    private mutating func parseRow() throws -> BrandedRow? {
        try expect(0x5B)
        skipWhitespace()
        var values: [Scalar] = []
        values.reserveCapacity(14)
        if peek() != 0x5D {
            while true {
                values.append(try parseScalar())
                skipWhitespace()
                guard let byte = peek() else { throw ParseFailure() }
                if byte == 0x2C {
                    position += 1
                    skipWhitespace()
                    continue
                }
                if byte == 0x5D { break }
                throw ParseFailure()
            }
        }
        try expect(0x5D)
        guard values.count == 14 else { return nil }
        guard case .string(let barcode) = values[0],
              barcode.count == 13, barcode.unicodeScalars.allSatisfy({ $0.value >= 48 && $0.value <= 57 }),
              case .string(let name) = values[1], !name.isEmpty,
              case .string(let brand) = values[2],
              let kcal = values[3].numberValue, kcal.isFinite,
              let protein = values[4].numberValue, protein.isFinite,
              let carbs = values[5].numberValue, carbs.isFinite,
              let fat = values[6].numberValue, fat.isFinite,
              let fiber = values[7].optionalNumber,
              let sugar = values[8].optionalNumber,
              let saturatedFat = values[9].optionalNumber,
              let sodiumMg = values[10].optionalNumber,
              let servingGrams = values[11].numberValue, servingGrams.isFinite, servingGrams > 0,
              case .string(let label) = values[12], !label.isEmpty,
              let liquid = values[13].numberValue, liquid == 0 || liquid == 1
        else { return nil }

        func clean(_ value: Double?) -> Double? {
            guard let value, value.isFinite, value >= 0 else { return nil }
            return value
        }
        let nutrients = Nutrients(
            kcal: kcal, protein: protein, carbs: carbs, fat: fat,
            fiber: clean(fiber), sugar: clean(sugar),
            saturatedFat: clean(saturatedFat), sodiumMg: clean(sodiumMg)
        )
        return BrandedRow(
            barcode: barcode, name: name, brand: brand, per100g: nutrients,
            servingGrams: servingGrams, servingLabel: label, isLiquid: liquid == 1
        )
    }

    private mutating func parseScalar() throws -> Scalar {
        skipWhitespace()
        guard let byte = peek() else { throw ParseFailure() }
        switch byte {
        case 0x22:
            return .string(try parseString())
        case 0x6E:
            try skipLiteral("null")
            return .null
        case 0x74:
            try skipLiteral("true")
            return .bool(true)
        case 0x66:
            try skipLiteral("false")
            return .bool(false)
        default:
            return .number(try parseNumber())
        }
    }

    private mutating func skipLiteral(_ text: String) throws {
        for byte in text.utf8 {
            try expect(byte)
        }
    }

    private mutating func parseString() throws -> String {
        try expect(0x22)
        let start = position
        while let byte = peek(), byte != 0x22, byte != 0x5C {
            position += 1
        }
        guard let byte = peek() else { throw ParseFailure() }
        if byte == 0x22 {
            let end = position
            position += 1
            return String(decoding: UnsafeBufferPointer(rebasing: bytes[start..<end]), as: UTF8.self)
        }
        var out = Array(bytes[start..<position])
        while true {
            guard let current = peek() else { throw ParseFailure() }
            if current == 0x22 {
                position += 1
                break
            }
            if current == 0x5C {
                position += 1
                guard let escape = peek() else { throw ParseFailure() }
                position += 1
                switch escape {
                case 0x22: out.append(0x22)
                case 0x5C: out.append(0x5C)
                case 0x2F: out.append(0x2F)
                case 0x62: out.append(0x08)
                case 0x66: out.append(0x0C)
                case 0x6E: out.append(0x0A)
                case 0x72: out.append(0x0D)
                case 0x74: out.append(0x09)
                case 0x75:
                    var value = try parseHex4()
                    if value >= 0xD800 && value <= 0xDBFF {
                        guard peek() == 0x5C else { throw ParseFailure() }
                        position += 1
                        guard peek() == 0x75 else { throw ParseFailure() }
                        position += 1
                        let low = try parseHex4()
                        guard low >= 0xDC00 && low <= 0xDFFF else { throw ParseFailure() }
                        value = 0x10000 + ((value - 0xD800) << 10) + (low - 0xDC00)
                    }
                    guard let scalar = Unicode.Scalar(value) else { throw ParseFailure() }
                    out.append(contentsOf: String(scalar).utf8)
                default:
                    throw ParseFailure()
                }
            } else {
                out.append(current)
                position += 1
            }
        }
        return String(decoding: out, as: UTF8.self)
    }

    private mutating func parseHex4() throws -> UInt32 {
        var value: UInt32 = 0
        for _ in 0..<4 {
            guard let byte = peek() else { throw ParseFailure() }
            let digit: UInt32
            switch byte {
            case 0x30...0x39: digit = UInt32(byte - 0x30)
            case 0x41...0x46: digit = UInt32(byte - 0x41 + 10)
            case 0x61...0x66: digit = UInt32(byte - 0x61 + 10)
            default: throw ParseFailure()
            }
            value = value * 16 + digit
            position += 1
        }
        return value
    }

    private mutating func parseNumber() throws -> Double {
        var negative = false
        if peek() == 0x2D {
            negative = true
            position += 1
        } else if peek() == 0x2B {
            position += 1
        }
        var value = 0.0
        var digits = 0
        while let byte = peek(), byte >= 0x30, byte <= 0x39 {
            value = value * 10 + Double(byte - 0x30)
            position += 1
            digits += 1
        }
        if peek() == 0x2E {
            position += 1
            var scale = 0.1
            while let byte = peek(), byte >= 0x30, byte <= 0x39 {
                value += Double(byte - 0x30) * scale
                scale *= 0.1
                position += 1
                digits += 1
            }
        }
        guard digits > 0 else { throw ParseFailure() }
        if let byte = peek(), byte == 0x65 || byte == 0x45 {
            position += 1
            var exponentNegative = false
            if peek() == 0x2B {
                position += 1
            } else if peek() == 0x2D {
                exponentNegative = true
                position += 1
            }
            var exponent = 0
            var exponentDigits = 0
            while let digit = peek(), digit >= 0x30, digit <= 0x39 {
                exponent = exponent * 10 + Int(digit - 0x30)
                position += 1
                exponentDigits += 1
            }
            guard exponentDigits > 0 else { throw ParseFailure() }
            var factor = 1.0
            for _ in 0..<min(exponent, 400) { factor *= 10 }
            value = exponentNegative ? value / factor : value * factor
        }
        return negative ? -value : value
    }

    private mutating func skipValue() throws {
        skipWhitespace()
        guard let byte = peek() else { throw ParseFailure() }
        switch byte {
        case 0x22:
            _ = try parseString()
        case 0x7B:
            position += 1
            skipWhitespace()
            if peek() == 0x7D {
                position += 1
                return
            }
            while true {
                skipWhitespace()
                _ = try parseString()
                skipWhitespace()
                try expect(0x3A)
                try skipValue()
                skipWhitespace()
                guard let next = peek() else { throw ParseFailure() }
                if next == 0x2C {
                    position += 1
                    continue
                }
                if next == 0x7D {
                    position += 1
                    return
                }
                throw ParseFailure()
            }
        case 0x5B:
            position += 1
            skipWhitespace()
            if peek() == 0x5D {
                position += 1
                return
            }
            while true {
                try skipValue()
                skipWhitespace()
                guard let next = peek() else { throw ParseFailure() }
                if next == 0x2C {
                    position += 1
                    continue
                }
                if next == 0x5D {
                    position += 1
                    return
                }
                throw ParseFailure()
            }
        case 0x6E:
            try skipLiteral("null")
        case 0x74:
            try skipLiteral("true")
        case 0x66:
            try skipLiteral("false")
        default:
            _ = try parseNumber()
        }
    }
}
