// Sources/Store/WeightRecord.swift — one saved weigh-in, logged here or imported from Apple Health.
import Foundation
import NuMacroKit
import SwiftData

@Model
final class WeightRecord {
    private(set) var date: Date
    private(set) var kg: Double
    /// `WeightSource` raw value.
    private(set) var source: String
    /// The matching Apple Health sample, when there is one. Stops the same weigh-in being saved twice.
    @Attribute(.unique) var healthKitUUID: String?

    init(_ kit: WeightSample, healthKitUUID: String? = nil) {
        self.date = kit.date
        self.kg = kit.kg
        self.source = kit.source.rawValue
        self.healthKitUUID = healthKitUUID
    }

    var kit: WeightSample {
        WeightSample(date: date, kg: kg, source: WeightSource(rawValue: source) ?? .manual)
    }
}
