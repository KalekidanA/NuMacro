// NuMacroKit/Tests/NuMacroKitTests/OpenFoodFactsParserTests.swift — reading Open Food Facts product responses.
import Foundation
import Testing
@testable import NuMacroKit

struct OpenFoodFactsParserTests {
    private let code = "0012000161155"

    private func parse(_ json: String, code: String? = nil) throws -> BarcodeResult {
        try OpenFoodFactsParser.parse(Data(json.utf8), code: code ?? self.code)
    }

    @Test func completeProductBecomesAFood() throws {
        let json = """
        {
          "status": 1,
          "product": {
            "product_name": "Whole milk",
            "brands": "Dairy Co",
            "product_quantity_unit": "ml",
            "serving_quantity": 250,
            "serving_quantity_unit": "ml",
            "nutriments": {
              "energy-kcal_100g": "64",
              "proteins_100g": 3.3,
              "carbohydrates_100g": "4.8",
              "fat_100g": 3.6,
              "fiber_100g": 0,
              "sugars_100g": "4.8",
              "saturated-fat_100g": 2.3,
              "sodium_100g": 0.0428
            },
            "allergens_tags": ["en:milk"]
          }
        }
        """
        guard case .found(let food) = try parse(json) else {
            Issue.record("Expected a found food")
            return
        }
        #expect(food.id == "barcode:0012000161155")
        #expect(food.name == "Whole milk")
        #expect(food.brand == "Dairy Co")
        #expect(food.isLiquid)
        #expect(food.portions == [
            FoodPortion(label: "serving", grams: 250),
            FoodPortion(label: "100 ml", grams: 100)
        ])
        #expect(food.per100g.kcal == 64)
        #expect(food.per100g.protein == 3.3)
        #expect(food.per100g.carbs == 4.8)
        #expect(food.per100g.fat == 3.6)
        #expect(food.per100g.fiber == 0)
        #expect(food.per100g.sugar == 4.8)
        #expect(food.per100g.saturatedFat == 2.3)
        #expect(abs((food.per100g.sodiumMg ?? 0) - 42.8) < 0.001)
        #expect(food.allergens == [.dairy])
    }

    @Test func kilojoulesAreConvertedWhenCaloriesAreMissing() throws {
        let json = """
        {"status": 1, "product": {
          "product_name": "Cracker",
          "nutriments": {
            "energy-kj_100g": 418.4, "proteins_100g": 8, "carbohydrates_100g": 70, "fat_100g": 10
          }
        }}
        """
        guard case .found(let food) = try parse(json) else {
            Issue.record("Expected a found food")
            return
        }
        #expect(abs(food.per100g.kcal - 100) < 0.001)
        #expect(food.portions == [FoodPortion(label: "100 g", grams: 100)])
        #expect(!food.isLiquid)
    }

    @Test func allZerosIsARealFood() throws {
        let json = """
        {"status": 1, "product": {
          "product_name": "Diet cola",
          "product_quantity_unit": "ml",
          "nutriments": {
            "energy-kcal_100g": 0, "proteins_100g": 0, "carbohydrates_100g": 0, "fat_100g": 0
          }
        }}
        """
        guard case .found(let food) = try parse(json) else {
            Issue.record("Expected a found food")
            return
        }
        #expect(food.per100g.kcal == 0)
        #expect(food.per100g.protein == 0)
        #expect(food.per100g.fiber == nil)
        #expect(food.per100g.sodiumMg == nil)
        #expect(food.allergens == nil)
        #expect(food.isLiquid)
    }

    @Test func missingMainValueIsIncomplete() throws {
        let json = """
        {"status": 1, "product": {
          "product_name": "Cereal bar",
          "brands": "Snack Co",
          "serving_quantity": 40,
          "nutriments": {"energy-kcal_100g": 420, "carbohydrates_100g": 60, "fat_100g": 12}
        }}
        """
        guard case .incomplete(let draft) = try parse(json) else {
            Issue.record("Expected an incomplete draft")
            return
        }
        #expect(draft.id == "barcode:0012000161155")
        #expect(draft.name == "Cereal bar")
        #expect(draft.brand == "Snack Co")
        #expect(draft.caloriesPer100g == 420)
        #expect(draft.proteinPer100g == nil)
        #expect(draft.carbsPer100g == 60)
        #expect(draft.fatPer100g == 12)
        #expect(draft.servingGrams == 40)
    }

    @Test func outOfRangeValuesAreIncomplete() throws {
        let tooManyCalories = """
        {"status": 1, "product": {
          "product_name": "Bad data",
          "nutriments": {
            "energy-kcal_100g": 1200, "proteins_100g": 5, "carbohydrates_100g": 5, "fat_100g": 5
          }
        }}
        """
        guard case .incomplete(let first) = try parse(tooManyCalories) else {
            Issue.record("Expected an incomplete draft")
            return
        }
        #expect(first.caloriesPer100g == nil)
        #expect(first.proteinPer100g == 5)

        let tooMuchProtein = """
        {"status": 1, "product": {
          "product_name": "Bad data",
          "nutriments": {
            "energy-kcal_100g": 100, "proteins_100g": 120, "carbohydrates_100g": 5, "fat_100g": 5
          }
        }}
        """
        guard case .incomplete(let second) = try parse(tooMuchProtein) else {
            Issue.record("Expected an incomplete draft")
            return
        }
        #expect(second.proteinPer100g == nil)
        #expect(second.caloriesPer100g == 100)
    }

    @Test func servingQuantityZeroLeavesOnlyTheHundredGramPortion() throws {
        let json = """
        {"status": 1, "product": {
          "product_name": "Rice",
          "serving_quantity": 0,
          "nutriments": {
            "energy-kcal_100g": 130, "proteins_100g": 2.7, "carbohydrates_100g": 28, "fat_100g": 0.3
          }
        }}
        """
        guard case .found(let food) = try parse(json) else {
            Issue.record("Expected a found food")
            return
        }
        #expect(food.portions == [FoodPortion(label: "100 g", grams: 100)])
    }

    @Test func allergensAreMappedAndUnknownOnesIgnored() throws {
        let json = """
        {"status": 1, "product": {
          "product_name": "Trail mix",
          "nutriments": {
            "energy-kcal_100g": 450, "proteins_100g": 12, "carbohydrates_100g": 40, "fat_100g": 25
          },
          "allergens_tags": [
            "en:milk", "en:nuts", "en:peanuts", "en:eggs", "en:soybeans", "en:gluten",
            "en:fish", "en:crustaceans", "en:molluscs", "en:sesame-seeds", "en:celery"
          ]
        }}
        """
        guard case .found(let food) = try parse(json) else {
            Issue.record("Expected a found food")
            return
        }
        #expect(food.allergens == [.peanut, .treeNut, .dairy, .egg, .soy, .gluten, .fish, .shellfish, .sesame])
    }

    @Test func missingOrEmptyAllergensMeansUnknown() throws {
        let missing = """
        {"status": 1, "product": {
          "product_name": "Oats",
          "nutriments": {
            "energy-kcal_100g": 380, "proteins_100g": 13, "carbohydrates_100g": 66, "fat_100g": 7
          }
        }}
        """
        guard case .found(let first) = try parse(missing) else {
            Issue.record("Expected a found food")
            return
        }
        #expect(first.allergens == nil)

        let empty = """
        {"status": 1, "product": {
          "product_name": "Oats",
          "nutriments": {
            "energy-kcal_100g": 380, "proteins_100g": 13, "carbohydrates_100g": 66, "fat_100g": 7
          },
          "allergens_tags": []
        }}
        """
        guard case .found(let second) = try parse(empty) else {
            Issue.record("Expected a found food")
            return
        }
        #expect(second.allergens == nil)
    }

    @Test func statusZeroIsNotFound() throws {
        let result = try parse(#"{"status": 0, "status_verbose": "product not found", "code": "0012000161155"}"#)
        #expect(result == .notFound)
    }

    @Test func invalidDataThrows() {
        #expect(throws: OpenFoodFactsParser.ParseError.self) {
            try OpenFoodFactsParser.parse(Data("not json".utf8), code: code)
        }
        #expect(throws: OpenFoodFactsParser.ParseError.self) {
            try OpenFoodFactsParser.parse(Data("{}".utf8), code: code)
        }
    }
}
