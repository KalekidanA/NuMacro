// NuMacroKit/Tests/NuMacroKitTests/FoodSearchTests.swift — everyday words find everyday foods first, the same way every time.
import Foundation
import Testing
@testable import NuMacroKit

struct FoodSearchTests {
    private static let bundled = Result { FoodSearch(foods: try FoodCatalog.load()) }

    private func search(_ query: String, limit: Int = 50) throws -> [Food] {
        try Self.bundled.get().results(for: query, limit: limit)
    }

    private func food(
        _ id: String, _ name: String, brand: String? = nil, words: [String] = [], isCommon: Bool = false
    ) -> Food {
        Food(
            id: id, name: name, brand: brand, per100g: .zero, portions: [FoodPortion(label: "cup", grams: 100)],
            searchWords: words, isCommon: isCommon
        )
    }

    @Test(arguments: [
        ("egg", "Egg"), ("eggs", "Egg"), ("chicken breast", "Chicken breast"), ("rice", "Rice"), ("oats", "Oat"),
        ("salmon", "Salmon"), ("tofu", "Tofu"), ("milk", "Milk"), ("banana", "Banana"), ("coke", "Cola"),
        ("broc", "Broccoli"), ("strawberry", "Strawberries"), ("potatoes", "Potato"), ("pb&j", "Peanut butter and jelly"),
        ("big mac", "Big Mac"), ("McDonald's cheeseburger", "Cheeseburger"), ("red bull", "Red Bull"),
        ("greek yogurt", "Greek yogurt"), ("raw egg", "Egg, raw")
    ])
    func everydayWordsFindEverydayFoods(query: String, start: String) throws {
        let first = try #require(try search(query).first)
        #expect(first.name.hasPrefix(start), "\(query) found \(first.name)")
        #expect(first.isCommon)
    }

    /// The plain food comes before dishes made with it.
    @Test(arguments: [
        ("egg", "Egg,"), ("bread", "Bread,"), ("rice", "Rice,"), ("milk", "Milk,"), ("potato", "Potato,"),
        ("chicken breast", "Chicken breast,"), ("yogurt", "Yogurt,"), ("apple", "Apple")
    ])
    func plainFoodComesFirst(query: String, start: String) throws {
        let names = try search(query, limit: 6).map(\.name)
        #expect(try #require(names.first).hasPrefix(start))
    }

    @Test func wordOrderAndFillerDontMatter() throws {
        let names = try search("white rice").map(\.name)
        #expect(names.first == "Rice, white, cooked")
        #expect(try search("rice white").map(\.name) == names)
        #expect(try search("the Rice, with WHITE").map(\.name) == names)
    }

    @Test func sameQueryGivesTheSameList() throws {
        #expect(try search("chicken") == search("chicken"))
        #expect(try search("chicken").count == 50)
        #expect(try search("chicken", limit: 5).count == 5)
    }

    @Test func nothingToFind() throws {
        #expect(try search("") == [])
        #expect(try search("with the") == [])
        #expect(try search("zzzz") == [])
        #expect(try search("banana zzzz") == [])
    }

    @Test func rankingRules() {
        let search = FoodSearch(foods: [
            food("6", "Eggplant"),
            food("5", "Pasta", words: ["egg"]),
            food("4", "Salad, egg"),
            food("3", "Egg, fried, hard"),
            food("2", "Egg, fried"),
            food("1", "Breakfast", words: ["egg"], isCommon: true)
        ])
        // Exact name starts first (2, 3), then the common food, then plain matches, then loose ones.
        #expect(search.results(for: "egg").map(\.id) == ["2", "3", "1", "4", "6", "5"])
        // A food logged before moves above other common foods, but after exact name starts.
        #expect(search.results(for: "egg", preferredIDs: ["1"]).map(\.id) == ["2", "3", "1", "4", "6", "5"])
        #expect(search.results(for: "egg", preferredIDs: ["4"]).map(\.id) == ["2", "3", "4", "1", "6", "5"])
        // Exact start beats even a preferred food.
        #expect(search.results(for: "egg", preferredIDs: ["6"]).map(\.id) == ["2", "3", "6", "1", "4", "5"])
        #expect(!FoodSearch.nameStartsWithQuery(name: "Eggplant", query: "egg"))
        #expect(FoodSearch.nameStartsWithQuery(name: "Chicken breast, roasted", query: "chicken breast"))
        #expect(!FoodSearch.nameStartsWithQuery(name: "Chicken, grilled", query: "chicken breast"))
        // Word order still doesn't matter for the exact start.
        #expect(FoodSearch.nameStartsWithQuery(name: "Rice, white, cooked", query: "white rice"))
    }

    @Test func exactNameStartComesBeforeEverydayFoods() throws {
        // "Cookie" starts with the word; the everyday "Oatmeal cookie" comes after it.
        let first = try #require(try search("cookies").first)
        #expect(first.name == "Cookie")
        #expect(try search("oatmeal cookie").contains { $0.name == "Oatmeal cookie" && $0.isCommon })
    }

    @Test func accentsAndBrandsAreFound() {
        let search = FoodSearch(foods: [food("1", "Crème brûlée"), food("2", "Oat bar", brand: "Corner Shop")])
        #expect(search.results(for: "creme brulee").map(\.id) == ["1"])
        #expect(search.results(for: "corner bar").map(\.id) == ["2"])
    }
}
