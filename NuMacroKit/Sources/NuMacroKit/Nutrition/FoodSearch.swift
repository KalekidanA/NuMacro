// NuMacroKit/Sources/NuMacroKit/Nutrition/FoodSearch.swift — finds foods by name, everyday foods first.
import Foundation

/// Builds its index once, so keep it and search it on every keystroke. Rules are in plan 2.9 "Search".
public struct FoodSearch: Sendable {
    /// Also used by `DescribedMeal`.
    struct Word: Sendable {
        let text: String
        /// Without a simple plural ending, so "eggs" finds "egg".
        let stem: String
    }

    private struct Item: Sendable {
        let food: Food
        let firstNameWord: Word?
        /// Words before the first comma: 1 for "Egg, boiled", 2 for "Egg Benedict".
        let mainNameWordCount: Int
        let nameWordCount: Int
        /// For common foods this includes the search words.
        let nameWords: [Word]
        let searchWords: [Word]
    }

    private struct Match {
        let item: Item
        let looseWords: Int
        let startsWithQuery: Bool
    }

    private let items: [Item]

    public init(foods: [Food]) {
        items = foods.map { food in
            let name = Self.words(in: food.name)
            let brandAndOther = Self.words(in: ([food.brand ?? ""] + food.searchWords).joined(separator: " "))
            return Item(
                food: food,
                firstNameWord: name.first,
                mainNameWordCount: Self.words(in: String(food.name.prefix { $0 != "," })).count,
                nameWordCount: name.count,
                nameWords: food.isCommon ? name + brandAndOther : name,
                searchWords: food.isCommon ? [] : brandAndOther
            )
        }
    }

    /// Everything it searches, in the order it was given.
    public var foods: [Food] { items.map(\.food) }

    public func results(for query: String, limit: Int = 50) -> [Food] {
        let queryWords = Self.words(in: query)
        guard !queryWords.isEmpty, limit > 0 else { return [] }
        return items
            .compactMap { Self.match($0, queryWords) }
            .sorted(by: Self.isBetter)
            .prefix(limit)
            .map(\.item.food)
    }

    /// Nil when a query word isn't found. A word is loose when only a search word or the start of a name word fits it.
    private static func match(_ item: Item, _ queryWords: [Word]) -> Match? {
        var looseWords = 0
        for word in queryWords {
            if item.nameWords.contains(where: { $0.stem == word.stem }) { continue }
            guard item.searchWords.contains(where: { $0.stem == word.stem })
                || item.nameWords.contains(where: { $0.text.hasPrefix(word.text) })
            else { return nil }
            looseWords += 1
        }
        let startsWithQuery = item.firstNameWord.map { first in
            queryWords.contains { first.stem == $0.stem || first.text.hasPrefix($0.text) }
        } ?? false
        return Match(item: item, looseWords: looseWords, startsWithQuery: startsWithQuery)
    }

    private static func isBetter(_ left: Match, _ right: Match) -> Bool {
        if left.looseWords != right.looseWords { return left.looseWords < right.looseWords }
        if left.item.food.isCommon != right.item.food.isCommon { return left.item.food.isCommon }
        if left.startsWithQuery != right.startsWithQuery { return left.startsWithQuery }
        if left.item.mainNameWordCount != right.item.mainNameWordCount {
            return left.item.mainNameWordCount < right.item.mainNameWordCount
        }
        if left.item.nameWordCount != right.item.nameWordCount {
            return left.item.nameWordCount < right.item.nameWordCount
        }
        if left.item.food.name != right.item.food.name { return left.item.food.name < right.item.food.name }
        return left.item.food.id < right.item.food.id
    }

    private static let ignoredWords: Set<String> = ["with", "and", "or", "of", "in", "a", "the"]

    static func words(in text: String) -> [Word] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .filter { $0 != "'" && $0 != "\u{2019}" }
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { !ignoredWords.contains($0) }
            .map { Word(text: $0, stem: stem(of: $0)) }
    }

    private static func stem(of word: String) -> String {
        let count = word.count
        if count > 4, word.hasSuffix("ies") { return word.dropLast(3) + "y" }
        // "cookies" becomes "cooky", so "cookie" has to as well.
        if count > 4, word.hasSuffix("ie") { return word.dropLast(2) + "y" }
        if count > 4, word.hasSuffix("oes") { return String(word.dropLast(2)) }
        if count > 3, word.hasSuffix("s"), !word.hasSuffix("ss"), !word.hasSuffix("us") { return String(word.dropLast()) }
        return word
    }
}
