// Sources/Store/SwapRecord.swift — an exercise the user replaced for good.
import Foundation
import SwiftData

@Model
final class SwapRecord {
    /// The exercise the program would pick by itself.
    @Attribute(.unique) private(set) var exerciseID: String
    var replacementID: String

    init(exerciseID: String, replacementID: String) {
        self.exerciseID = exerciseID
        self.replacementID = replacementID
    }
}
