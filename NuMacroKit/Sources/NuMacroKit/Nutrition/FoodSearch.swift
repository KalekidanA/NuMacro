// NuMacroKit/Sources/NuMacroKit/Nutrition/FoodSearch.swift — finds foods by name, everyday foods first.
import Foundation

/// Builds its index once, so keep it and search it on every keystroke. Rules are in plan 2.9 "Search" and P68:
/// an exact name start comes first, then foods the user logged before, then common whole foods, then the rest.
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
        /// The name's own words, without brands or search words.
        let nameOnlyWords: [Word]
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
        let exactNameStart: Bool
        let isPreferred: Bool
    }

    private let items: [Item]

    public init(foods: [Food]) {
        items = foods.map { food in
            let name = Self.words(in: food.name)
            let brandAndOther = Self.words(in: ([food.brand ?? ""] + food.searchWords).joined(separator: " "))
            return Item(
                food: food,
                firstNameWord: name.first,
                nameOnlyWords: name,
                mainNameWordCount: Self.words(in: String(food.name.prefix { $0 != "," })).count,
                nameWordCount: name.count,
                nameWords: food.isCommon ? name + brandAndOther : name,
                searchWords: food.isCommon ? [] : brandAndOther
            )
        }
    }

    /// Everything it searches, in the order it was given.
    public var foods: [Food] { items.map(\.food) }

    /// `preferredIDs` are foods the user logged before, so they come right after exact name starts.
    public func results(for query: String, limit: Int = 50, preferredIDs: Set<String> = []) -> [Food] {
        let queryWords = Self.words(in: query)
        guard !queryWords.isEmpty, limit > 0 else { return [] }
        return items
            .compactMap { Self.match($0, queryWords, isPreferred: preferredIDs.contains($0.food.id)) }
            .sorted(by: Self.isBetter)
            .prefix(limit)
            .map(\.item.food)
    }

    /// True when a food's name starts with the query's words, in order (for example "Egg, boiled" for "egg").
    /// Used to rank exact name starts first across own, bundled and branded foods.
    public static func nameStartsWithQuery(name: String, query: String) -> Bool {
        nameStartsWith(words(in: name), words(in: query))
    }

    /// Every query word appears in the first words of the name, in any order, so word order still doesn't matter.
    static func nameStartsWith(_ nameWords: [Word], _ queryWords: [Word]) -> Bool {
        guard !queryWords.isEmpty, nameWords.count >= queryWords.count else { return false }
        return nameWords.prefix(queryWords.count).map(\.stem).sorted()
            == queryWords.map(\.stem).sorted()
    }

    /// Nil when a query word isn't found. A word is loose when only a search word or the start of a name word fits it.
    private static func match(_ item: Item, _ queryWords: [Word], isPreferred: Bool) -> Match? {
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
        return Match(
            item: item,
            looseWords: looseWords,
            startsWithQuery: startsWithQuery,
            exactNameStart: nameStartsWith(item.nameOnlyWords, queryWords),
            isPreferred: isPreferred
        )
    }

    private static func tier(_ match: Match) -> Int {
        if match.exactNameStart { return 0 }
        if match.isPreferred { return 1 }
        if match.item.food.isCommon { return 2 }
        return 3
    }

    private static func isBetter(_ left: Match, _ right: Match) -> Bool {
        let leftTier = tier(left), rightTier = tier(right)
        if leftTier != rightTier { return leftTier < rightTier }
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
