// Sources/FoodLookup/OpenFoodFactsClient.swift — the one network call in the app: Open Food Facts by barcode.
import Foundation

/// Sends only the barcode number, the app name and its version. No personal details.
struct OpenFoodFactsClient: BarcodeLookup {
    static let fields = [
        "code", "product_name", "brands", "quantity", "product_quantity_unit",
        "serving_size", "serving_quantity", "serving_quantity_unit", "nutriments", "allergens_tags"
    ].joined(separator: ",")

    let appVersion: String

    init(appVersion: String? = nil) {
        if let appVersion {
            self.appVersion = appVersion
        } else {
            self.appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        }
    }

    func product(code: String) async throws -> Data {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "world.openfoodfacts.org"
        components.path = "/api/v2/product/\(code)"
        components.queryItems = [URLQueryItem(name: "fields", value: Self.fields)]
        guard let url = components.url else { throw BarcodeLookupError.badURL }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.setValue("NuMacro/\(appVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse,
           !(200...299).contains(http.statusCode), http.statusCode != 404 {
            throw BarcodeLookupError.server(status: http.statusCode)
        }
        return data
    }
}
