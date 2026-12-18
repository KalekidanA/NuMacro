// Sources/Store/ScanRecord.swift — a confirmed body scan kept on this phone.
import Foundation
import NuMacroKit
import SwiftData

@Model
final class ScanRecord {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var date: Date
    /// `BodyScan`, encoded.
    private(set) var payload: Data

    init(_ kit: BodyScan) throws {
        self.id = kit.id
        self.date = kit.date
        self.payload = try JSONEncoder().encode(kit)
    }

    var kit: BodyScan {
        get throws { try JSONDecoder().decode(BodyScan.self, from: payload) }
    }
}
