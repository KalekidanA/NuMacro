// NuMacroKit/Sources/NuMacroKit/Nutrition/OpenFoodFactsParser.swift — turns an Open Food Facts product response into a food or a draft.
import Foundation

public enum OpenFoodFactsParser {
    public enum ParseError: Error, Equatable {
        case invalidData
    }

    public static func parse(_ data: Data, code: String) throws -> BarcodeResult {
        let response: Response
        do {
            response = try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw ParseError.invalidData
        }
        guard let rawStatus = response.status?.value else { throw ParseError.invalidData }
        guard Int(rawStatus) == 1 else { return .notFound }
        guard let product = response.product else { return .notFound }

        let normalizedCode = Barcode.normalized(code) ?? code
        let foodID = "barcode:\(normalizedCode)"
        let nutriments = product.nutriments ?? [:]

        func number(_ key: String) -> Double? {
            guard let value = nutriments[key]?.value, value.isFinite else { return nil }
            return value
        }

        let rawCalories: Double?
        if let kcal = number("energy-kcal_100g") {
            rawCalories = kcal
        } else if let kilojoules = number("energy-kj_100g") {
            rawCalories = kilojoules / 4.184
        } else {
            rawCalories = nil
        }

        let calories = valid(rawCalories, upTo: 900)
        let protein = valid(number("proteins_100g"), upTo: 100)
        let carbs = valid(number("carbohydrates_100g"), upTo: 100)
        let fat = valid(number("fat_100g"), upTo: 100)

        let isLiquid = isLiquid(product)
        let allergens = allergens(from: product.allergens_tags)
        let name = productName(product, code: normalizedCode)
        let brand = trimmed(product.brands).flatMap { $0.isEmpty ? nil : $0 }
        let servingQuantity = product.serving_quantity?.value
        let servingGrams = servingQuantity.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }

        var portions: [FoodPortion] = []
        if let servingGrams {
            portions.append(FoodPortion(label: "serving", grams: servingGrams))
        }
        portions.append(FoodPortion(label: isLiquid ? "100 ml" : "100 g", grams: 100))

        guard let calories, let protein, let carbs, let fat else {
            let draft = FoodDraft(
                id: foodID, name: name, brand: brand,
                caloriesPer100g: calories, proteinPer100g: protein,
                carbsPer100g: carbs, fatPer100g: fat,
                servingGrams: servingGrams, isLiquid: isLiquid, allergens: allergens
            )
            return .incomplete(draft)
        }

        func optional(_ key: String) -> Double? {
            guard let value = number(key), value >= 0, value.isFinite else { return nil }
            return value
        }
        let nutrients = Nutrients(
            kcal: calories, protein: protein, carbs: carbs, fat: fat,
            fiber: optional("fiber_100g"),
            sugar: optional("sugars_100g"),
            saturatedFat: optional("saturated-fat_100g"),
            sodiumMg: optional("sodium_100g").map { $0 * 1000 }
        )
        let food = Food(
            id: foodID, name: name, brand: brand, per100g: nutrients,
            portions: portions, isLiquid: isLiquid, allergens: allergens,
            source: .community(confirmations: 1)
        )
        return .found(food)
    }

    // MARK: Product fields

    private static func valid(_ value: Double?, upTo maximum: Double) -> Double? {
        guard let value, value.isFinite, value >= 0, value <= maximum else { return nil }
        return value
    }

    private static func trimmed(_ text: String?) -> String? {
        text?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func productName(_ product: Product, code: String) -> String {
        if let name = trimmed(product.product_name), !name.isEmpty { return name }
        if let brand = trimmed(product.brands), !brand.isEmpty { return brand }
        return code
    }

    private static func isLiquid(_ product: Product) -> Bool {
        func unit(_ text: String?) -> String {
            text?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        }
        return unit(product.serving_quantity_unit) == "ml" || unit(product.product_quantity_unit) == "ml"
    }

    private static func allergens(from tags: [String]?) -> [Allergen]? {
        guard let tags, !tags.isEmpty else { return nil }
        var found: Set<Allergen> = []
        for tag in tags {
            let key = tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let allergen = allergenTags[key] { found.insert(allergen) }
        }
        return Allergen.allCases.filter { found.contains($0) }
    }

    private static let allergenTags: [String: Allergen] = [
        "en:milk": .dairy,
        "en:nuts": .treeNut,
        "en:peanuts": .peanut,
        "en:eggs": .egg,
        "en:soybeans": .soy,
        "en:gluten": .gluten,
        "en:fish": .fish,
        "en:crustaceans": .shellfish,
        "en:molluscs": .shellfish,
        "en:sesame-seeds": .sesame
    ]
}

// MARK: Decoding

private struct FlexibleNumber: Decodable {
    let value: Double?

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Double.self) {
            value = number
        } else if let text = try? container.decode(String.self) {
            value = Double(text.trimmingCharacters(in: .whitespacesAndNewlines))
        } else {
            value = nil
        }
    }
}

private struct Response: Decodable {
    let status: FlexibleNumber?
    let product: Product?
}

private struct Product: Decodable {
    let product_name: String?
    let brands: String?
    let quantity: String?
    let product_quantity_unit: String?
    let serving_size: String?
    let serving_quantity: FlexibleNumber?
    let serving_quantity_unit: String?
    let nutriments: [String: FlexibleNumber]?
    let allergens_tags: [String]?
}
