// Sources/Store/LearningRecord.swift — learning progress (lessons read and skill-check answers) kept on this phone.
import Foundation
import NuMacroKit
import SwiftData

@Model
final class LearningRecord {
    @Attribute(.unique) private var key: String
    /// `LearningProgress`, encoded.
    private(set) var payload: Data

    init(_ progress: LearningProgress) throws {
        self.key = "progress"
        self.payload = try JSONEncoder().encode(progress)
    }

    var progress: LearningProgress {
        get throws { try JSONDecoder().decode(LearningProgress.self, from: payload) }
    }

    func update(_ progress: LearningProgress) throws {
        payload = try JSONEncoder().encode(progress)
    }
}
