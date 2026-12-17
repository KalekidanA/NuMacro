// NuMacroKit/Sources/NuMacroKit/Nutrition/Ingredient.swift — something you buy and cook with, and who can eat it.
import Foundation

/// Where it is in the store. The grocery list follows this order.
public enum Aisle: String, Codable, Sendable, CaseIterable {
    case produce, meatAndFish, dairyAndEggs, bakery, grainsAndPasta, cans, frozen, nutsAndSpreads, saucesAndOils, supplements
}

/// What it comes from, for diets.
public enum IngredientKind: String, Codable, Sendable, CaseIterable {
    case plant, dairy, egg, honey, fish, shellfish, poultry, redMeat, pork
}

/// Diets and allergies are decided here only, so a recipe can't get them wrong.
public struct Ingredient: Codable, Sendable, Equatable, Identifiable {
    /// Kebab-case.
    public var id: String
    /// As it's bought: "Chicken breast", "Canned kidney beans".
    public var name: String
    /// The bundled food with its nutrition, weighed as bought: raw meat, dry rice.
    public var foodID: String
    public var aisle: Aisle
    public var kind: IngredientKind
    /// Everything a normal supermarket version often contains.
    public var allergens: [Allergen]
    /// Portions change by this much: 50 for an egg, 10 for rice.
    public var stepGrams: Double
    /// How people count it, like "egg" at 50 g. Nil for things people weigh.
    public var unit: FoodPortion?
    /// How it's sold, when that isn't by weight: "can" at 250 g. Nil means buy by weight or by `unit`.
    public var pack: FoodPortion?
    /// Lasts for weeks at home, like oil. The grocery list only asks to check it.
    public var isStaple: Bool

    public init(
        id: String, name: String, foodID: String, aisle: Aisle, kind: IngredientKind, allergens: [Allergen] = [],
        stepGrams: Double, unit: FoodPortion? = nil, pack: FoodPortion? = nil, isStaple: Bool = false
    ) {
        self.id = id
        self.name = name
        self.foodID = foodID
        self.aisle = aisle
        self.kind = kind
        self.allergens = allergens
        self.stepGrams = stepGrams
        self.unit = unit
        self.pack = pack
        self.isStaple = isStaple
    }

    /// The file leaves out empty and false values.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        foodID = try values.decode(String.self, forKey: .foodID)
        aisle = try values.decode(Aisle.self, forKey: .aisle)
        kind = try values.decode(IngredientKind.self, forKey: .kind)
        allergens = try values.decodeIfPresent([Allergen].self, forKey: .allergens) ?? []
        stepGrams = try values.decode(Double.self, forKey: .stepGrams)
        unit = try values.decodeIfPresent(FoodPortion.self, forKey: .unit)
        pack = try values.decodeIfPresent(FoodPortion.self, forKey: .pack)
        isStaple = try values.decodeIfPresent(Bool.self, forKey: .isStaple) ?? false
    }
}

extension DietTag {
    /// Whether a meal made of these ingredients fits the diet.
    /// Halal and kosher meat also has to be certified, which only the shopper can check.
    public func allows(_ ingredients: [Ingredient]) -> Bool {
        let kinds = Set(ingredients.map(\.kind))
        let meat: Set<IngredientKind> = [.poultry, .redMeat, .pork]
        let seafood: Set<IngredientKind> = [.fish, .shellfish]
        switch self {
        case .vegetarian: return kinds.isDisjoint(with: meat.union(seafood))
        case .vegan: return kinds.isSubset(of: [.plant])
        case .pescatarian: return kinds.isDisjoint(with: meat)
        case .halal: return !kinds.contains(.pork)
        case .kosher:
            let mixesMeatAndDairy = !kinds.isDisjoint(with: meat) && kinds.contains(.dairy)
            return !kinds.contains(.pork) && !kinds.contains(.shellfish) && !mixesMeatAndDairy
        case .dairyFree: return !ingredients.contains { $0.allergens.contains(.dairy) }
        case .glutenFree: return !ingredients.contains { $0.allergens.contains(.gluten) }
        }
    }
}
