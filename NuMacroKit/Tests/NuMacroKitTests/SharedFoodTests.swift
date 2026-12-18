// NuMacroKit/Tests/NuMacroKitTests/SharedFoodTests.swift — shared food content hash, record fields, votes and version choice.
import Foundation
import Testing
@testable import NuMacroKit

struct SharedFoodTests {
    private let barcode = "0012000161155"

    private func nutrients(
        kcal: Double = 250, protein: Double = 10, carbs: Double = 30, fat: Double = 12,
        fiber: Double? = 2.5, sugar: Double? = 8, saturatedFat: Double? = 1.5, sodiumMg: Double? = 300
    ) -> Nutrients {
        Nutrients(
            kcal: kcal, protein: protein, carbs: carbs, fat: fat,
            fiber: fiber, sugar: sugar, saturatedFat: saturatedFat, sodiumMg: sodiumMg
        )
    }

    private func shared(
        name: String = "Oat bar", kcal: Double = 250, confirmations: Int = 0, reports: Int = 0,
        hidden: Bool = false, hashOverride: String? = nil
    ) -> SharedFood {
        SharedFood(
            barcode: barcode, name: name, brand: "Oats Co",
            kcal: kcal, protein: 10, carbs: 30, fat: 12, fiber: 2.5, sugar: 8, saturatedFat: 1.5, sodiumMg: 300,
            servingGrams: 40, servingLabel: "1 bar", confirmations: confirmations, reports: reports,
            hidden: hidden, contentHash: hashOverride
        )
    }

    private func food(id: String = "barcode:0012000161155") -> Food {
        Food(
            id: id, name: "Oat bar", brand: "Oats Co",
            per100g: nutrients(),
            portions: [FoodPortion(label: "1 bar", grams: 40)],
            isLiquid: false
        )
    }

    // MARK: Content hash and record name

    @Test func contentHashMatchesKnownSHA256AndRoundsToOneDecimal() {
        // SHA-256 of "0012000161155|250.0|10.0|30.0|12.0|2.5|8.0|1.5|300.0".
        #expect(SharedFood.contentHash(barcode: barcode, nutrients: nutrients()) == "39370a6f3e9b24b7")
        // SHA-256 of "0012000161155|250.0|10.0|30.0|12.0|-|-|-|-".
        let bare = nutrients(fiber: nil, sugar: nil, saturatedFat: nil, sodiumMg: nil)
        #expect(SharedFood.contentHash(barcode: barcode, nutrients: bare) == "ba48772318ef54ee")

        // Same numbers give the same hash, different numbers give a different one.
        #expect(SharedFood.contentHash(barcode: barcode, nutrients: nutrients()) == SharedFood.contentHash(barcode: barcode, nutrients: nutrients()))
        #expect(SharedFood.contentHash(barcode: barcode, nutrients: nutrients()) != SharedFood.contentHash(barcode: barcode, nutrients: nutrients(kcal: 251)))
        #expect(SharedFood.contentHash(barcode: barcode, nutrients: nutrients()) != SharedFood.contentHash(barcode: "0012000161156", nutrients: nutrients()))
        // Rounded to one decimal: 10.04 and 10.0 are the same, 10.06 is not.
        #expect(SharedFood.contentHash(barcode: barcode, nutrients: nutrients(protein: 10.04)) == SharedFood.contentHash(barcode: barcode, nutrients: nutrients(protein: 10.0)))
        #expect(SharedFood.contentHash(barcode: barcode, nutrients: nutrients(protein: 10.06)) != SharedFood.contentHash(barcode: barcode, nutrients: nutrients(protein: 10.0)))
        // Unknown (nil) is not the same as zero.
        #expect(SharedFood.contentHash(barcode: barcode, nutrients: nutrients(fiber: nil)) != SharedFood.contentHash(barcode: barcode, nutrients: nutrients(fiber: 0)))
    }

    @Test func recordNameIsBarcodeDashThirteenDigitsDashHash() {
        let food = shared()
        #expect(food.contentHash == "39370a6f3e9b24b7")
        #expect(food.recordName == "barcode-0012000161155-39370a6f3e9b24b7")

        // An 8-digit EAN-8 code is padded to 13 digits in the record name.
        let small = SharedFood(
            barcode: "96385074", name: "Small", kcal: 100, protein: 1, carbs: 20, fat: 1,
            servingGrams: 10, servingLabel: "serving"
        )
        #expect(small.recordName.hasPrefix("barcode-0000096385074-"))
    }

    // MARK: Sharing rules

    @Test func foodWithoutBarcodeIsNeverShared() {
        #expect(SharedFood(food: food(id: "custom:preview-egg")) == nil)
        #expect(SharedFood(food: food(id: "usda:171077")) == nil)
        #expect(SharedFood(food: food(id: "barcode:012000161154")) == nil)
        #expect(SharedFood(food: food(id: "barcode:not-a-code")) == nil)
        #expect(SharedFood(food: food()) != nil)
    }

    @Test func foodWithBarcodeKeepsTheFieldsTheAppNeeds() throws {
        let shared = try #require(SharedFood(food: food()))
        #expect(shared.barcode == "0012000161155")
        #expect(shared.name == "Oat bar")
        #expect(shared.brand == "Oats Co")
        #expect(shared.kcal == 250)
        #expect(shared.protein == 10)
        #expect(shared.carbs == 30)
        #expect(shared.fat == 12)
        #expect(shared.fiber == 2.5)
        #expect(shared.sugar == 8)
        #expect(shared.saturatedFat == 1.5)
        #expect(shared.sodiumMg == 300)
        #expect(shared.servingGrams == 40)
        #expect(shared.servingLabel == "1 bar")
        #expect(shared.isLiquid == false)
        #expect(shared.confirmations == 0)
        #expect(shared.reports == 0)
        #expect(shared.hidden == false)
        #expect(shared.contentHash == SharedFood.contentHash(barcode: barcode, nutrients: nutrients()))
    }

    @Test func encodedKeysAreExactlyTheFieldList() throws {
        let allFields = shared()
        let allData = try JSONEncoder().encode(allFields)
        let allKeys = try #require(JSONSerialization.jsonObject(with: allData) as? [String: Any])
        #expect(Set(allKeys.keys) == [
            "barcode", "name", "brand", "kcal", "protein", "carbs", "fat", "fiber", "sugar",
            "saturatedFat", "sodiumMg", "servingGrams", "servingLabel", "isLiquid",
            "confirmations", "reports", "hidden", "contentHash"
        ])

        // Optional values that are unknown are left out, never sent as zero.
        let bare = SharedFood(
            barcode: barcode, name: "Oat bar", kcal: 250, protein: 10, carbs: 30, fat: 12,
            servingGrams: 40, servingLabel: "1 bar"
        )
        let bareData = try JSONEncoder().encode(bare)
        let bareKeys = try #require(JSONSerialization.jsonObject(with: bareData) as? [String: Any])
        #expect(Set(bareKeys.keys) == [
            "barcode", "name", "kcal", "protein", "carbs", "fat",
            "servingGrams", "servingLabel", "isLiquid", "confirmations", "reports", "hidden", "contentHash"
        ])

        let vote = SharedFoodVote(foodRecordName: allFields.recordName, kind: .confirm, deviceDay: 20_000)
        let voteData = try JSONEncoder().encode(vote)
        let voteKeys = try #require(JSONSerialization.jsonObject(with: voteData) as? [String: Any])
        #expect(Set(voteKeys.keys) == ["foodRecordName", "kind", "deviceDay"])
    }

    // MARK: Votes and versions

    @Test func votesCountConfirmationsAndHideAtThreeReports() {
        let food = shared()
        let name = food.recordName
        let confirms = (0..<2).map { _ in SharedFoodVote(foodRecordName: name, kind: .confirm, deviceDay: 1) }
        let reports = (0..<2).map { _ in SharedFoodVote(foodRecordName: name, kind: .report, deviceDay: 1) }
        let twoReports = SharedFoodVotes.resolve(SharedFoodVersion(recordName: name, food: food, votes: confirms + reports))
        #expect(twoReports.confirmations == 2)
        #expect(twoReports.reports == 2)
        #expect(twoReports.isHidden == false)

        let third = SharedFoodVote(foodRecordName: name, kind: .report, deviceDay: 2)
        let threeReports = SharedFoodVotes.resolve(SharedFoodVersion(recordName: name, food: food, votes: confirms + reports + [third]))
        #expect(threeReports.reports == 3)
        #expect(threeReports.isHidden == true)
        #expect(SharedFoodVotes.best(of: [SharedFoodVersion(recordName: name, food: food, votes: confirms + reports + [third])]) == nil)

        // A record already marked hidden stays hidden even with no report votes.
        let storedHidden = SharedFoodVotes.resolve(SharedFoodVersion(food: shared(hidden: true)))
        #expect(storedHidden.isHidden)
        #expect(SharedFoodVotes.best(of: [SharedFoodVersion(food: shared(hidden: true))]) == nil)
    }

    @Test func bestVersionHasTheMostConfirmationsThenTheNewest() {
        let first = shared(name: "Older", kcal: 200)
        let second = shared(name: "Newer", kcal: 300)
        #expect(first.recordName != second.recordName)
        let votes = { (food: SharedFood, count: Int) in
            (0..<count).map { _ in SharedFoodVote(foodRecordName: food.recordName, kind: .confirm, deviceDay: 1) }
        }
        let day1 = Date(timeIntervalSince1970: 1_767_268_800)
        let day2 = day1.addingTimeInterval(86_400)

        let olderMore = [
            SharedFoodVersion(food: first, createdAt: day1, votes: votes(first, 2)),
            SharedFoodVersion(food: second, createdAt: day2, votes: votes(second, 1))
        ]
        #expect(SharedFoodVotes.best(of: olderMore)?.shared.name == "Older")
        #expect(SharedFoodVotes.best(of: olderMore)?.confirmations == 2)

        let tied = [
            SharedFoodVersion(food: first, createdAt: day1, votes: votes(first, 1)),
            SharedFoodVersion(food: second, createdAt: day2, votes: votes(second, 1))
        ]
        #expect(SharedFoodVotes.best(of: tied)?.shared.name == "Newer")
        #expect(SharedFoodVotes.best(of: tied)?.recordName == second.recordName)

        // A hidden version with the most confirmations is never picked.
        let reportVotes = (0..<3).map { _ in SharedFoodVote(foodRecordName: first.recordName, kind: .report, deviceDay: 1) }
        let best = SharedFoodVotes.best(of: [
            SharedFoodVersion(food: first, createdAt: day1, votes: votes(first, 2) + reportVotes),
            SharedFoodVersion(food: second, createdAt: day2, votes: votes(second, 1))
        ])
        #expect(best?.shared.name == "Newer")
    }

    @Test func resolutionBecomesACommunityFood() {
        let food = shared()
        let votes = [
            SharedFoodVote(foodRecordName: food.recordName, kind: .confirm, deviceDay: 1),
            SharedFoodVote(foodRecordName: food.recordName, kind: .confirm, deviceDay: 2)
        ]
        let resolution = SharedFoodVotes.resolve(SharedFoodVersion(food: food, votes: votes))
        let appFood = resolution.food
        #expect(appFood.id == "barcode:0012000161155")
        #expect(appFood.name == "Oat bar")
        #expect(appFood.brand == "Oats Co")
        #expect(appFood.per100g == nutrients())
        #expect(appFood.portions == [FoodPortion(label: "1 bar", grams: 40)])
        #expect(appFood.isLiquid == false)
        #expect(appFood.allergens == nil)
        #expect(appFood.source == .community(confirmations: 2))
        #expect(resolution.confirmations == 2)
    }
}
