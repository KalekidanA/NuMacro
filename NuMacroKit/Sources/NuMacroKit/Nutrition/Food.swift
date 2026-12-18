// NuMacroKit/Sources/NuMacroKit/Nutrition/Food.swift — a food, its household portions and an amount of it.
import Foundation

/// One household measure, like "cup" at 158 g.
public struct FoodPortion: Codable, Sendable, Equatable {
    public var label: String
    public var grams: Double

    public init(label: String, grams: Double) {
        self.label = label
        self.grams = grams
    }
}

public struct FoodAmount: Codable, Sendable, Equatable {
    public var quantity: Double
    public var portion: FoodPortion

    public init(quantity: Double, portion: FoodPortion) {
        self.quantity = quantity
        self.portion = portion
    }

    public var grams: Double { quantity * portion.grams }
}

public struct Food: Codable, Sendable, Equatable, Identifiable {
    /// `usda:<fdcId>`, `barcode:<8 or 13 digits>` or `custom:<uuid>`.
    public var id: String
    public var name: String
    public var brand: String?
    public var per100g: Nutrients
    /// The usual serving comes first.
    public var portions: [FoodPortion]
    /// Other words people use for it, like "coke" for cola.
    public var searchWords: [String]
    /// Everyday foods, shown first in search.
    public var isCommon: Bool
    /// Measured in ml. 1 ml counts as 1 g.
    public var isLiquid: Bool
    /// Nil means not known. Never treat that as free from anything.
    public var allergens: [Allergen]?
    /// Where the numbers came from. Nil in old saved foods; read through `displaySource`.
    public var source: FoodSource?

    public init(
        id: String, name: String, brand: String? = nil, per100g: Nutrients, portions: [FoodPortion],
        searchWords: [String] = [], isCommon: Bool = false, isLiquid: Bool = false, allergens: [Allergen]? = nil,
        source: FoodSource? = nil
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.per100g = per100g
        self.portions = portions
        self.searchWords = searchWords
        self.isCommon = isCommon
        self.isLiquid = isLiquid
        self.allergens = allergens
        self.source = source
    }

    /// The bundled file leaves out empty and false values to stay small.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        brand = try values.decodeIfPresent(String.self, forKey: .brand)
        per100g = try values.decode(Nutrients.self, forKey: .per100g)
        portions = try values.decode([FoodPortion].self, forKey: .portions)
        searchWords = try values.decodeIfPresent([String].self, forKey: .searchWords) ?? []
        isCommon = try values.decodeIfPresent(Bool.self, forKey: .isCommon) ?? false
        isLiquid = try values.decodeIfPresent(Bool.self, forKey: .isLiquid) ?? false
        allergens = try values.decodeIfPresent([Allergen].self, forKey: .allergens)
        source = try values.decodeIfPresent(FoodSource.self, forKey: .source)
    }

    /// The source to show. Old saved foods have none: bundled USDA foods are verified,
    /// old barcode foods came from Open Food Facts, and anything else is the user's own.
    public var displaySource: FoodSource {
        if let source { return source }
        if id.hasPrefix("usda:") { return .verified }
        if id.hasPrefix("barcode:") { return .community(confirmations: 1) }
        return .yours
    }

    /// One of the usual serving.
    public var defaultAmount: FoodAmount {
        FoodAmount(quantity: 1, portion: portions.first ?? FoodPortion(label: isLiquid ? "100 ml" : "100 g", grams: 100))
    }

    /// Every way to measure this food: its own portions, then plain weight or volume units.
    public var amountChoices: [FoodPortion] {
        let units = isLiquid
            ? [FoodPortion(label: "ml", grams: 1), FoodPortion(label: "fl oz", grams: 29.57)]
            : [FoodPortion(label: "g", grams: 1), FoodPortion(label: "oz", grams: 28.35)]
        return portions + units.filter { unit in !portions.contains { $0.label == unit.label } }
    }

    public func nutrients(for amount: FoodAmount) -> Nutrients {
        per100g.scaled(by: amount.grams / 100)
    }
}
