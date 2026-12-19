// NuMacroKit/Tests/NuMacroKitTests/BrandedTests.swift — the branded foods file, its search and food sources.
import Darwin
import Foundation
import Testing
@testable import NuMacroKit

@Suite(.serialized)
struct BrandedTests {
    private static let loaded: (rows: [BrandedRow], search: BrandedSearch) = {
        let rows = (try? BrandedCatalog.load()) ?? []
        return (rows, BrandedSearch(rows: rows))
    }()

    private func residentBytes() -> UInt64 {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), rebound, &count)
            }
        }
        return status == KERN_SUCCESS ? UInt64(info.resident_size) : 0
    }

    private func fakeRow(
        _ barcode: String, _ name: String, brand: String = ""
    ) -> BrandedRow {
        BrandedRow(
            barcode: barcode, name: name, brand: brand,
            per100g: Nutrients(kcal: 100, protein: 5, carbs: 10, fat: 2),
            servingGrams: 30, servingLabel: "1 cup"
        )
    }

    @Test func fileIsAtMostTwelveMegabytes() throws {
        let testFile = URL(fileURLWithPath: #filePath)
        let resource = testFile
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/NuMacroKit/Resources/branded.json")
        let size = try FileManager.default.attributesOfItem(atPath: resource.path)[.size] as? Int ?? 0
        #expect(size > 0)
        #expect(size <= 12_000_000)
    }

    @Test func loadIndexSearchAndMemoryAreWithinTargets() throws {
        let before = residentBytes()
        let started = Date()
        let rows = try BrandedCatalog.load()
        let search = BrandedSearch(rows: rows)
        let loadSeconds = Date().timeIntervalSince(started)
        let after = residentBytes()

        #expect(rows.count > 50_000)
        #expect(loadSeconds < 1.5, "load and index took \(loadSeconds) s")
        #expect(after >= before)
        if before > 0 && after > 0 {
            let growth = after > before ? after - before : 0
            #expect(growth < 80 * 1024 * 1024, "memory grew by \(growth) bytes")
        }

        let queries = [
            "cheerios", "chobani", "greek yogurt", "chicken", "cereal", "milk", "protein bar", "oatmeal",
            "peanut butter", "orange juice", "coca cola", "granola", "trail mix", "ice cream",
            "mac and cheese", "pasta sauce", "olive oil", "coffee", "sparkling water", "dark chocolate"
        ]
        let searchStarted = Date()
        for query in queries {
            _ = search.results(for: query, limit: 15)
        }
        let average = Date().timeIntervalSince(searchStarted) / Double(queries.count)
        #expect(average < 0.025, "one search took \(average) s on average")
        withExtendedLifetime((rows, search)) {}
    }

    @Test func cheeriosFindsACheeriosProductFirst() {
        let results = Self.loaded.search.results(for: "cheerios", limit: 10)
        guard let first = results.first else {
            Issue.record("Expected Cheerios results")
            return
        }
        #expect(first.name.hasPrefix("Cheerios"))
        #expect(first.brand == "Cheerios")
        #expect(first.id.hasPrefix("barcode:"))
        #expect(first.displaySource == .verified)
        #expect(first.source == .verified)
    }

    @Test func chobaniFindsBrandedFoods() {
        let results = Self.loaded.search.results(for: "chobani", limit: 10)
        #expect(!results.isEmpty)
        #expect(results.allSatisfy { ($0.brand ?? "").lowercased().contains("chobani") || $0.name.lowercased().contains("chobani") })
    }

    @Test func shortQueryReturnsNothing() {
        #expect(Self.loaded.search.results(for: "ch").isEmpty)
        #expect(Self.loaded.search.results(for: "c").isEmpty)
        #expect(Self.loaded.search.results(for: "  ").isEmpty)
    }

    @Test func barcodeIsFoundWithAndWithoutLeadingZeros() throws {
        let row = try #require(Self.loaded.rows.first)
        let withoutZeros = String(row.barcode.drop { $0 == "0" })
        let padded = Self.loaded.search.food(barcode: row.barcode)
        let unpadded = Self.loaded.search.food(barcode: withoutZeros)
        #expect(padded?.id == "barcode:\(row.barcode)")
        #expect(unpadded?.id == "barcode:\(row.barcode)")
        #expect(unpadded?.name == row.name)
        #expect(unpadded?.brand == row.brand)
        #expect(unpadded?.source == .verified)
        #expect(padded?.portions == [FoodPortion(label: row.servingLabel, grams: row.servingGrams)])
        #expect(Self.loaded.search.food(barcode: "not a barcode") == nil)
        #expect(Self.loaded.search.food(barcode: "9999999999999") == nil)
    }

    @Test func badRowsAreSkippedNeverCrash() throws {
        let json = #"""
        {"v":1,"rows":[
        ["0000000000001","Café \"Good\" food","Brand",100,5,10,2,null,null,null,null,30,"1 cup",0],
        ["0000000000002","Too many calories","Brand",1200,5,10,2,null,null,null,null,30,"1 cup",0],
        ["0000000000003","Macros don't add up","Brand",100,0,0,50,null,null,null,null,30,"1 cup",0],
        ["0000000000004","Short"],
        ["0000000000005","Wrong type","Brand","100",5,10,2,null,null,null,null,30,"1 cup",0],
        ["0000000000006","A liquid","Brand",0,0,0,0,null,null,null,null,240,"1 bottle",1]
        ]}
        """#
        let rows = try BrandedCatalog.rows(from: Data(json.utf8))
        #expect(rows.map(\.barcode) == ["0000000000001", "0000000000006"])
        #expect(rows[0].name == "Café \"Good\" food")
        #expect(rows[0].per100g.fiber == nil)
        #expect(rows[1].isLiquid)
        #expect(rows[1].servingLabel == "1 bottle")
        #expect(rows[1].per100g.kcal == 0)
    }

    @Test func orderingRuleOnASmallList() {
        let search = BrandedSearch(rows: [
            fakeRow("003", "Oats", brand: "Cheerios"),
            fakeRow("002", "Honey Cheerios Cereal"),
            fakeRow("004", "Cheerios"),
            fakeRow("001", "Cheerios"),
            fakeRow("005", "Toast", brand: "Cheerios Cereal")
        ])
        #expect(search.results(for: "cheerios").map(\.id).map { $0.dropFirst("barcode:".count) } == ["001", "004", "002", "003", "005"])
        #expect(search.results(for: "cheerios cereal").map(\.id).map { $0.dropFirst("barcode:".count) } == ["002", "005"])
    }

    @Test func exactNameStartAndLoggedFoodsComeFirst() {
        let search = BrandedSearch(rows: [
            fakeRow("001", "Oat bar", brand: "Other"),
            fakeRow("002", "Barley oat bar"),
            fakeRow("003", "Oat bar"),
            fakeRow("004", "Oat cereal bar")
        ])
        // "Oat bar" starts with the query; then the longer name matches, then the brand-only match.
        #expect(search.results(for: "oat bar").map(\.id) == [
            "barcode:001", "barcode:003", "barcode:002", "barcode:004"
        ])
        // A food logged before comes next, after exact name starts.
        #expect(search.results(for: "oat bar", preferredIDs: ["barcode:002"]).map(\.id) == [
            "barcode:001", "barcode:003", "barcode:002", "barcode:004"
        ])
        #expect(search.results(for: "oat bar", preferredIDs: ["barcode:004"]).map(\.id) == [
            "barcode:001", "barcode:003", "barcode:004", "barcode:002"
        ])
    }

    @Test func prefixMatchIsOnlyOnTheLastWord() {
        let search = BrandedSearch(rows: [
            fakeRow("001", "Chocolate Bar"),
            fakeRow("002", "Choc Chip Cookie")
        ])
        #expect(search.results(for: "choc bar").isEmpty)
        #expect(search.results(for: "chocolate ba").map(\.id) == ["barcode:001"])
        #expect(search.results(for: "chocolate").map(\.id) == ["barcode:001"])
        #expect(search.results(for: "cheerio").isEmpty)
    }

    @Test func oldFoodJSONStillDecodesAndSourcesShow() throws {
        let old = """
        {"id":"usda:123","name":"Rice","per100g":{"kcal":130,"protein":2.7,"carbs":28,"fat":0.3},
         "portions":[{"label":"cup","grams":158}]}
        """
        let decoded = try JSONDecoder().decode(Food.self, from: Data(old.utf8))
        #expect(decoded.source == nil)
        #expect(decoded.displaySource == .verified)

        let bundled = Food(id: "usda:1", name: "Egg", per100g: .zero, portions: [])
        #expect(bundled.displaySource == .verified)
        let custom = Food(id: "custom:abc", name: "My mix", per100g: .zero, portions: [])
        #expect(custom.displaySource == .yours)
        let oldScan = Food(id: "barcode:0012000161155", name: "Milk", per100g: .zero, portions: [])
        #expect(oldScan.displaySource == .community(confirmations: 1))

        let community = Food(
            id: "barcode:0012000161155", name: "Milk", per100g: .zero, portions: [],
            source: .community(confirmations: 4)
        )
        let roundTrip = try JSONDecoder().decode(Food.self, from: JSONEncoder().encode(community))
        #expect(roundTrip.source == .community(confirmations: 4))
        #expect(roundTrip.displaySource == .community(confirmations: 4))

        let fixed = Food(id: "barcode:0012000161155", name: "Milk", per100g: .zero, portions: [], source: .yours)
        #expect(fixed.displaySource == .yours)
    }

    @Test func openFoodFactsFoodIsCommunityWithOneConfirmation() throws {
        let json = """
        {"status": 1, "product": {
          "product_name": "Oat milk",
          "nutriments": {
            "energy-kcal_100g": 45, "proteins_100g": 1, "carbohydrates_100g": 7, "fat_100g": 1.5
          }
        }}
        """
        let result = try OpenFoodFactsParser.parse(Data(json.utf8), code: "0012000161155")
        guard case .found(let food) = result else {
            Issue.record("Expected a found food")
            return
        }
        #expect(food.source == .community(confirmations: 1))
        #expect(food.displaySource == .community(confirmations: 1))
    }
}
