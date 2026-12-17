// Sources/FoodLookup/BarcodeLookup.swift — the network boundary for barcode lookups.
import Foundation

/// Fetches the raw Open Food Facts product response for a normalised barcode.
protocol BarcodeLookup: Sendable {
    func product(code: String) async throws -> Data
}

enum BarcodeLookupError: Error, Equatable {
    case badURL
    case server(status: Int)
}
