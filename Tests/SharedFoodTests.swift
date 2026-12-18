// Tests/SharedFoodTests.swift — shared foods through AppModel: opt-in, lookup order, sharing and votes.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

actor FakeSharedFoodStore: SharedFoodStore {
    enum Failure: Error, Equatable {
        case offline
        case timeout
    }

    struct Vote: Sendable, Equatable {
        let recordName: String
        let kind: SharedFoodVoteKind
    }

    private var versionsByBarcode: [String: [SharedFoodVersion]] = [:]
    private var failure: Failure?
    private(set) var lookupCalls = 0
    private(set) var shareCalls = 0
    private(set) var voteCalls = 0
    private(set) var lookupBarcodes: [String] = []
    private(set) var sharedFoods: [SharedFood] = []
    private(set) var votes: [Vote] = []

    func setVersions(_ versions: [SharedFoodVersion], for barcode: String) {
        versionsByBarcode[barcode] = versions
    }

    func setFailure(_ failure: Failure?) {
        self.failure = failure
    }

    func lookup(barcode: String) async throws -> [SharedFoodVersion] {
        lookupCalls += 1
        lookupBarcodes.append(barcode)
        if let failure { throw failure }
        return versionsByBarcode[barcode] ?? []
    }

    func share(_ food: SharedFood) async throws {
        shareCalls += 1
        if let failure { throw failure }
        sharedFoods.append(food)
    }

    func vote(_ recordName: String, kind: SharedFoodVoteKind) async throws {
        voteCalls += 1
        if let failure { throw failure }
        votes.append(Vote(recordName: recordName, kind: kind))
    }
}

@MainActor
struct SharedFoodTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC
    private let code = "0012000161155"
    private let foodID = "barcode:0012000161155"

    private let notFoundJSON = Data(#"{"status": 0, "code": "0012000161155"}"#.utf8)
    private let completeJSON = Data("""
    {"status": 1, "product": {
      "product_name": "Whole milk",
      "brands": "Dairy Co",
      "serving_quantity": 250,
      "nutriments": {
        "energy-kcal_100g": 64, "proteins_100g": 3.3, "carbohydrates_100g": 4.8, "fat_100g": 3.6
      }
    }}
    """.utf8)

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        calendar = utc
    }

    private func profile() -> UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, startDate: start
        )
    }

    private func makeModel(
        store: FakeSharedFoodStore = FakeSharedFoodStore(),
        lookup: FakeBarcodeLookup = FakeBarcodeLookup()
    ) throws -> AppModel {
        let model = try AppModel(
            container: container, health: FakeHealth(), lookup: lookup, sharedStore: store,
            defaults: defaults, calendar: calendar, now: start
        )
        model.bundledSearch = FoodSearch(foods: [])
        model.brandedSearch = BrandedSearch(rows: [])
        try model.completeOnboarding(profile(), termsVersion: "1.0", now: start)
        return model
    }

    private func relaunch(store: FakeSharedFoodStore) throws -> AppModel {
        try AppModel(
            container: container, health: FakeHealth(), sharedStore: store,
            defaults: defaults, calendar: calendar, now: start
        )
    }

    private func nutrients(kcal: Double = 250) -> Nutrients {
        Nutrients(
            kcal: kcal, protein: 10, carbs: 30, fat: 12, fiber: 2.5, sugar: 8,
            saturatedFat: 1.5, sodiumMg: 300
        )
    }

    private func scannedFood(name: String = "Oat bar", kcal: Double = 250) -> Food {
        Food(
            id: foodID, name: name, brand: "Oats Co", per100g: nutrients(kcal: kcal),
            portions: [FoodPortion(label: "1 bar", grams: 40)]
        )
    }

    private func sharedVersion(
        name: String = "Oat bar", kcal: Double = 250, confirmVotes: Int = 0, reportVotes: Int = 0,
        createdAt: Date? = nil
    ) -> SharedFoodVersion {
        let stored = SharedFood(
            barcode: code, name: name, brand: "Oats Co", kcal: kcal, protein: 10, carbs: 30, fat: 12,
            fiber: 2.5, sugar: 8, saturatedFat: 1.5, sodiumMg: 300,
            servingGrams: 40, servingLabel: "1 bar"
        )
        let recordName = stored.recordName
        let confirms = (0..<confirmVotes).map { _ in
            SharedFoodVote(foodRecordName: recordName, kind: .confirm, deviceDay: 1)
        }
        let reports = (0..<reportVotes).map { _ in
            SharedFoodVote(foodRecordName: recordName, kind: .report, deviceDay: 1)
        }
        return SharedFoodVersion(food: stored, createdAt: createdAt, votes: confirms + reports)
    }

    // MARK: Opt-in

    @Test func optInIsOffByDefaultSendsNothingAndClearsOnDelete() async throws {
        let store = FakeSharedFoodStore()
        await store.setVersions([sharedVersion(confirmVotes: 2)], for: code)
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.data(notFoundJSON))
        let model = try makeModel(store: store, lookup: lookup)
        let food = scannedFood()

        #expect(model.sharedFoodsOptIn == false)
        #expect(defaults.bool(forKey: "sharedFoodsOptIn") == false)
        let community = await model.communityFood(barcode: code)
        #expect(community == nil)
        let shared = await model.shareFood(food)
        #expect(shared == false)
        let confirmed = await model.confirmSharedFood(food)
        #expect(confirmed == false)
        let reported = await model.reportSharedFood(food)
        #expect(reported == false)
        #expect(try await model.food(barcode: code) == .notFound)

        let lookupsOff = await store.lookupCalls
        let sharesOff = await store.shareCalls
        let votesOff = await store.voteCalls
        #expect(lookupsOff == 0)
        #expect(sharesOff == 0)
        #expect(votesOff == 0)

        // Turning it on is saved on the phone and kept after a relaunch.
        model.sharedFoodsOptIn = true
        #expect(defaults.bool(forKey: "sharedFoodsOptIn") == true)
        let reopened = try relaunch(store: store)
        #expect(reopened.sharedFoodsOptIn == true)

        // Delete all data clears the opt-in and the vote history.
        _ = await model.confirmSharedFood(food)
        let votesBeforeDelete = await store.voteCalls
        #expect(votesBeforeDelete == 1)
        try await model.deleteAllData()
        #expect(model.sharedFoodsOptIn == false)
        #expect(defaults.object(forKey: "sharedFoodsOptIn") == nil)
        #expect(defaults.object(forKey: "sharedFoodVotes") == nil)
        #expect(model.hasVotedSharedFood(food, kind: .confirm) == false)
    }

    // MARK: Sharing

    @Test func foodWithoutBarcodeIsNeverShared() async throws {
        let store = FakeSharedFoodStore()
        let model = try makeModel(store: store)
        model.sharedFoodsOptIn = true
        let custom = Food(
            id: "custom:my-bar", name: "My bar", per100g: nutrients(),
            portions: [FoodPortion(label: "serving", grams: 50)]
        )
        let bundled = Food(
            id: "usda:123", name: "Oat bar", per100g: nutrients(),
            portions: [FoodPortion(label: "serving", grams: 40)]
        )

        #expect(SharedFood(food: custom) == nil)
        #expect(SharedFood(food: bundled) == nil)
        let sharedCustom = await model.shareFood(custom)
        let sharedBundled = await model.shareFood(bundled)
        let confirmed = await model.confirmSharedFood(custom)
        let reported = await model.reportSharedFood(custom)
        #expect(sharedCustom == false)
        #expect(sharedBundled == false)
        #expect(confirmed == false)
        #expect(reported == false)
        let shares = await store.shareCalls
        let votes = await store.voteCalls
        #expect(shares == 0)
        #expect(votes == 0)
    }

    @Test func sharingSendsExactlyTheListedFields() async throws {
        let store = FakeSharedFoodStore()
        let model = try makeModel(store: store)
        model.sharedFoodsOptIn = true
        let food = scannedFood()

        let shared = await model.shareFood(food)
        #expect(shared == true)
        let sent = try #require(await store.sharedFoods.first)
        let expectedHash = SharedFood.contentHash(barcode: code, nutrients: nutrients())
        #expect(sent.barcode == code)
        #expect(sent.name == "Oat bar")
        #expect(sent.brand == "Oats Co")
        #expect(sent.kcal == 250)
        #expect(sent.protein == 10)
        #expect(sent.carbs == 30)
        #expect(sent.fat == 12)
        #expect(sent.fiber == 2.5)
        #expect(sent.sugar == 8)
        #expect(sent.saturatedFat == 1.5)
        #expect(sent.sodiumMg == 300)
        #expect(sent.servingGrams == 40)
        #expect(sent.servingLabel == "1 bar")
        #expect(sent.isLiquid == false)
        #expect(sent.confirmations == 0)
        #expect(sent.reports == 0)
        #expect(sent.hidden == false)
        #expect(sent.contentHash == expectedHash)
        #expect(sent.recordName == "barcode-0012000161155-\(expectedHash)")

        let encoded = try JSONEncoder().encode(sent)
        let keys = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        #expect(Set(keys.keys) == [
            "barcode", "name", "brand", "kcal", "protein", "carbs", "fat", "fiber", "sugar",
            "saturatedFat", "sodiumMg", "servingGrams", "servingLabel", "isLiquid",
            "confirmations", "reports", "hidden", "contentHash"
        ])
        // Nothing personal or extra rides along.
        #expect(keys["userID"] == nil)
        #expect(keys["loggedAt"] == nil)
        #expect(keys["allergens"] == nil)
        #expect(keys["deviceDay"] == nil)
    }

    // MARK: Barcode lookup order

    @Test func openFoodFactsNotFoundFallsThroughToCommunity() async throws {
        let store = FakeSharedFoodStore()
        await store.setVersions([sharedVersion(confirmVotes: 1)], for: code)
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.data(notFoundJSON))
        let model = try makeModel(store: store, lookup: lookup)
        model.sharedFoodsOptIn = true

        // Scanned as a 12-digit UPC-A, saved and queried as 13 digits with the leading zero.
        let result = try await model.food(barcode: "012000161155")
        guard case .found(let food) = result else {
            Issue.record("Expected a shared food")
            return
        }
        #expect(food.id == foodID)
        #expect(food.name == "Oat bar")
        #expect(food.source == .community(confirmations: 1))
        #expect(food.portions == [FoodPortion(label: "1 bar", grams: 40)])
        #expect(model.savedFoods.isEmpty)
        let barcodes = await store.lookupBarcodes
        #expect(barcodes == [code])

        // Logging it saves it, so a later scan answers from the phone with no lookups.
        try model.logFood(food, amount: food.defaultAmount, meal: .breakfast, on: start, now: start)
        #expect(model.savedFoods.map(\.food) == [food])
        #expect(model.foodEntries(on: start).map(\.food) == [food])
        let lookupsBefore = await store.lookupCalls
        let again = try await model.food(barcode: code)
        #expect(again == .found(food))
        let lookupsAfter = await store.lookupCalls
        #expect(lookupsAfter == lookupsBefore)
    }

    @Test func openFoodFactsFoundNeverCallsCommunity() async throws {
        let store = FakeSharedFoodStore()
        await store.setVersions([sharedVersion(confirmVotes: 4)], for: code)
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.data(completeJSON))
        let model = try makeModel(store: store, lookup: lookup)
        model.sharedFoodsOptIn = true

        let result = try await model.food(barcode: code)
        guard case .found(let food) = result else {
            Issue.record("Expected the Open Food Facts food")
            return
        }
        #expect(food.name == "Whole milk")
        let lookups = await store.lookupCalls
        #expect(lookups == 0)
    }

    @Test func twoVersionsPickTheMostConfirmed() async throws {
        let store = FakeSharedFoodStore()
        let lessConfirmed = sharedVersion(name: "Older bar", kcal: 250, confirmVotes: 1, createdAt: start)
        let moreConfirmed = sharedVersion(name: "Newer bar", kcal: 300, confirmVotes: 2, createdAt: start)
        await store.setVersions([lessConfirmed, moreConfirmed], for: code)
        let model = try makeModel(store: store)
        model.sharedFoodsOptIn = true

        let food = try #require(await model.communityFood(barcode: code))
        #expect(food.name == "Newer bar")
        #expect(food.source == .community(confirmations: 2))
    }

    @Test func threeReportVotesHideAFood() async throws {
        let store = FakeSharedFoodStore()
        await store.setVersions([sharedVersion(name: "Hidden bar", confirmVotes: 3, reportVotes: 3)], for: code)
        let model = try makeModel(store: store)
        model.sharedFoodsOptIn = true

        let hidden = await model.communityFood(barcode: code)
        #expect(hidden == nil)
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.data(notFoundJSON))
        let scannedModel = try makeModel(store: store, lookup: lookup)
        scannedModel.sharedFoodsOptIn = true
        #expect(try await scannedModel.food(barcode: code) == .notFound)

        // A visible version is still shown next to a reported one.
        let reported = sharedVersion(name: "Reported bar", kcal: 300, confirmVotes: 2, reportVotes: 3)
        let visible = sharedVersion(name: "Visible bar", kcal: 350, confirmVotes: 1)
        await store.setVersions([reported, visible], for: code)
        let food = try #require(await model.communityFood(barcode: code))
        #expect(food.name == "Visible bar")
        #expect(food.source == .community(confirmations: 1))
    }

    // MARK: Votes

    @Test func confirmAndReportCountOncePerPhone() async throws {
        let store = FakeSharedFoodStore()
        let model = try makeModel(store: store)
        model.sharedFoodsOptIn = true
        let food = scannedFood()
        let recordName = try #require(SharedFood(food: food)).recordName

        #expect(model.hasVotedSharedFood(food, kind: .confirm) == false)
        let firstConfirm = await model.confirmSharedFood(food)
        let secondConfirm = await model.confirmSharedFood(food)
        #expect(firstConfirm == true)
        #expect(secondConfirm == true)
        #expect(model.hasVotedSharedFood(food, kind: .confirm) == true)

        let firstReport = await model.reportSharedFood(food)
        let secondReport = await model.reportSharedFood(food)
        #expect(firstReport == true)
        #expect(secondReport == true)
        #expect(model.hasVotedSharedFood(food, kind: .report) == true)

        let votes = await store.votes
        #expect(votes == [
            FakeSharedFoodStore.Vote(recordName: recordName, kind: .confirm),
            FakeSharedFoodStore.Vote(recordName: recordName, kind: .report)
        ])

        // The phone remembers the votes after a relaunch, so it never sends them twice.
        let reopened = try relaunch(store: store)
        #expect(reopened.sharedFoodsOptIn == true)
        #expect(reopened.hasVotedSharedFood(food, kind: .confirm) == true)
        let reopenedConfirm = await reopened.confirmSharedFood(food)
        #expect(reopenedConfirm == true)
        let votesAfterRelaunch = await store.votes
        #expect(votesAfterRelaunch.count == 2)

        // A different nutrition version of the same barcode is a different food record and can be voted on.
        let corrected = scannedFood(kcal: 300)
        #expect(model.hasVotedSharedFood(corrected, kind: .confirm) == false)
        let correctedConfirm = await model.confirmSharedFood(corrected)
        #expect(correctedConfirm == true)
        let votesAfterCorrected = await store.votes
        #expect(votesAfterCorrected.count == 3)
        #expect(votesAfterCorrected.last?.recordName != recordName)
    }

    // MARK: Offline and timeouts

    @Test func offlineAndTimeoutLeaveLoggingWorking() async throws {
        let store = FakeSharedFoodStore()
        await store.setFailure(.timeout)
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.data(notFoundJSON))
        let model = try makeModel(store: store, lookup: lookup)
        model.sharedFoodsOptIn = true
        let food = scannedFood()

        let community = await model.communityFood(barcode: code)
        let shared = await model.shareFood(food)
        let confirmed = await model.confirmSharedFood(food)
        let reported = await model.reportSharedFood(food)
        #expect(community == nil)
        #expect(shared == false)
        #expect(confirmed == false)
        #expect(reported == false)
        #expect(model.hasVotedSharedFood(food, kind: .confirm) == false)
        #expect(try await model.food(barcode: code) == .notFound)

        // Logging works with the community store down.
        try model.logFood(food, amount: food.defaultAmount, meal: .breakfast, on: start, now: start)
        #expect(model.foodEntries(on: start).count == 1)
        #expect(model.savedFoods.map(\.food) == [food])

        // The offline case is just as quiet.
        await store.setFailure(.offline)
        let offlineShare = await model.shareFood(scannedFood(kcal: 300))
        let offlineLookup = await model.communityFood(barcode: code)
        #expect(offlineShare == false)
        #expect(offlineLookup == nil)
    }
}
