// Sources/Scanning/CloudKitFoodStore.swift — the public CloudKit database for shared foods.
import CloudKit
import Foundation
import NuMacroKit

enum CloudKitFoodStoreError: Error, Equatable {
    case timeout
}

/// Public database store. This is the only file that imports CloudKit.
/// Every call times out after 10 seconds and never blocks logging.
actor CloudKitFoodStore: SharedFoodStore {
    static let containerIdentifier = "iCloud.com.upbeamtech.numacro"
    static let foodRecordType = "SharedFood"
    static let voteRecordType = "SharedFoodVote"
    static let defaultTimeout: Duration = .seconds(10)

    private let containerIdentifier: String
    private let timeout: Duration

    init(containerIdentifier: String = CloudKitFoodStore.containerIdentifier, timeout: Duration = CloudKitFoodStore.defaultTimeout) {
        self.containerIdentifier = containerIdentifier
        self.timeout = timeout
    }

    // MARK: SharedFoodStore

    func lookup(barcode: String) async throws -> [SharedFoodVersion] {
        try await withTimeout { [self] in
            try await fetchVersions(barcode: barcode)
        }
    }

    func share(_ food: SharedFood) async throws {
        try await withTimeout { [self] in
            _ = try await saveFood(food)
        }
    }

    func vote(_ recordName: String, kind: SharedFoodVoteKind) async throws {
        try await withTimeout { [self] in
            try await saveVote(recordName: recordName, kind: kind)
        }
    }

    // MARK: Reads

    /// Made when a call needs it, never at launch, so the app works with no iCloud entitlement or account.
    private func database() -> CKDatabase {
        CKContainer(identifier: containerIdentifier).publicCloudDatabase
    }

    private func fetchVersions(barcode: String) async throws -> [SharedFoodVersion] {
        let database = database()
        let query = CKQuery(
            recordType: Self.foodRecordType,
            predicate: NSPredicate(format: "barcode == %@", barcode)
        )
        let foods = try await database.records(matching: query, resultsLimit: 50)
        var found: [(name: String, food: SharedFood, createdAt: Date?)] = []
        for (id, result) in foods.matchResults {
            guard let record = try? result.get(), let food = Self.decodeFood(record) else { continue }
            found.append((name: id.recordName, food: food, createdAt: record.creationDate))
        }
        guard !found.isEmpty else { return [] }

        let names = found.map(\.name)
        let voteQuery = CKQuery(
            recordType: Self.voteRecordType,
            predicate: NSPredicate(format: "foodRecordName IN %@", names)
        )
        let voteRecords = try await database.records(matching: voteQuery, resultsLimit: 500)
        var votes: [SharedFoodVote] = []
        for (_, result) in voteRecords.matchResults {
            guard let record = try? result.get(), let vote = Self.decodeVote(record) else { continue }
            votes.append(vote)
        }

        return found.map { item in
            SharedFoodVersion(
                recordName: item.name,
                food: item.food,
                createdAt: item.createdAt,
                votes: votes.filter { $0.foodRecordName == item.name }
            )
        }
    }

    private static func decodeFood(_ record: CKRecord) -> SharedFood? {
        guard let barcode = record["barcode"] as? String,
              let name = record["name"] as? String,
              let kcal = number(record["kcal"]),
              let protein = number(record["protein"]),
              let carbs = number(record["carbs"]),
              let fat = number(record["fat"]),
              let servingGrams = number(record["servingGrams"]),
              let servingLabel = record["servingLabel"] as? String else { return nil }
        let hash = record["contentHash"] as? String
            ?? SharedFood.contentHash(
                barcode: barcode,
                nutrients: Nutrients(
                    kcal: kcal, protein: protein, carbs: carbs, fat: fat,
                    fiber: number(record["fiber"]), sugar: number(record["sugar"]),
                    saturatedFat: number(record["saturatedFat"]), sodiumMg: number(record["sodiumMg"])
                )
            )
        return SharedFood(
            barcode: barcode,
            name: name,
            brand: record["brand"] as? String,
            kcal: kcal,
            protein: protein,
            carbs: carbs,
            fat: fat,
            fiber: number(record["fiber"]),
            sugar: number(record["sugar"]),
            saturatedFat: number(record["saturatedFat"]),
            sodiumMg: number(record["sodiumMg"]),
            servingGrams: servingGrams,
            servingLabel: servingLabel,
            isLiquid: flag(record["isLiquid"]),
            confirmations: integer(record["confirmations"]) ?? 0,
            reports: integer(record["reports"]) ?? 0,
            hidden: flag(record["hidden"]),
            contentHash: hash
        )
    }

    private static func decodeVote(_ record: CKRecord) -> SharedFoodVote? {
        guard let foodRecordName = record["foodRecordName"] as? String,
              let rawKind = record["kind"] as? String,
              let kind = SharedFoodVoteKind(rawValue: rawKind) else { return nil }
        return SharedFoodVote(
            foodRecordName: foodRecordName,
            kind: kind,
            deviceDay: integer(record["deviceDay"]) ?? 0
        )
    }

    private static func number(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        return value as? Double
    }

    private static func integer(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        return value as? Int
    }

    private static func flag(_ value: Any?) -> Bool {
        (integer(value) ?? 0) != 0
    }

    // MARK: Writes

    private func saveFood(_ food: SharedFood) async throws -> CKRecord {
        let record = CKRecord(
            recordType: Self.foodRecordType,
            recordID: CKRecord.ID(recordName: food.recordName)
        )
        record["barcode"] = food.barcode as CKRecordValue
        record["name"] = food.name as CKRecordValue
        if let brand = food.brand { record["brand"] = brand as CKRecordValue }
        record["kcal"] = food.kcal as CKRecordValue
        record["protein"] = food.protein as CKRecordValue
        record["carbs"] = food.carbs as CKRecordValue
        record["fat"] = food.fat as CKRecordValue
        if let fiber = food.fiber { record["fiber"] = fiber as CKRecordValue }
        if let sugar = food.sugar { record["sugar"] = sugar as CKRecordValue }
        if let saturatedFat = food.saturatedFat { record["saturatedFat"] = saturatedFat as CKRecordValue }
        if let sodiumMg = food.sodiumMg { record["sodiumMg"] = sodiumMg as CKRecordValue }
        record["servingGrams"] = food.servingGrams as CKRecordValue
        record["servingLabel"] = food.servingLabel as CKRecordValue
        record["isLiquid"] = (food.isLiquid ? 1 : 0) as CKRecordValue
        record["confirmations"] = food.confirmations as CKRecordValue
        record["reports"] = food.reports as CKRecordValue
        record["hidden"] = (food.hidden ? 1 : 0) as CKRecordValue
        record["contentHash"] = food.contentHash as CKRecordValue
        return try await database().save(record)
    }

    private func saveVote(recordName: String, kind: SharedFoodVoteKind) async throws {
        let record = CKRecord(
            recordType: Self.voteRecordType,
            recordID: CKRecord.ID(recordName: UUID().uuidString)
        )
        let day = Int(floor(Date().timeIntervalSince1970 / 86_400))
        record["foodRecordName"] = recordName as CKRecordValue
        record["kind"] = kind.rawValue as CKRecordValue
        record["deviceDay"] = day as CKRecordValue
        _ = try await database().save(record)
    }

    // MARK: Timeout

    private func withTimeout<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) async throws -> T {
        let limit = timeout
        return try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await work() }
            group.addTask {
                try await Task.sleep(for: limit)
                throw CloudKitFoodStoreError.timeout
            }
            defer { group.cancelAll() }
            guard let result = try await group.next() else { throw CloudKitFoodStoreError.timeout }
            return result
        }
    }
}
