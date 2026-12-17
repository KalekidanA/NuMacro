// Sources/Store/GroceryCheckRecord.swift — an ingredient ticked off the grocery list of one week.
import SwiftData

@Model
final class GroceryCheckRecord {
    /// `<weekKey>:<ingredient id>`
    @Attribute(.unique) private(set) var key: String

    init(weekKey: Int, ingredientID: String) {
        self.key = "\(weekKey):\(ingredientID)"
    }

    var weekKey: Int? { Int(key.prefix { $0 != ":" }) }
}
