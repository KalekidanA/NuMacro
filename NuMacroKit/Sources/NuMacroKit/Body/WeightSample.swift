// NuMacroKit/Sources/NuMacroKit/Body/WeightSample.swift — one weigh-in, as a plain value.
import Foundation

public struct WeightSample: Codable, Sendable, Equatable {
    public var date: Date
    public var kg: Double
    public var source: WeightSource

    public init(date: Date, kg: Double, source: WeightSource = .manual) {
        self.date = date
        self.kg = kg
        self.source = source
    }
}
