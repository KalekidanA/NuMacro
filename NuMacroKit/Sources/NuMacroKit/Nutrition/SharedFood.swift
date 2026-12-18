// NuMacroKit/Sources/NuMacroKit/Nutrition/SharedFood.swift — shared foods: record fields, content hash and vote rules.
import Foundation

/// The fields sent for one shared food. Keys match the `SharedFood` record type in plan 2.11 exactly.
/// Optional values are left out when nil so nothing extra is sent.
public struct SharedFood: Codable, Sendable, Equatable {
    public var barcode: String
    public var name: String
    public var brand: String?
    public var kcal: Double
    public var protein: Double
    public var carbs: Double
    public var fat: Double
    public var fiber: Double?
    public var sugar: Double?
    public var saturatedFat: Double?
    public var sodiumMg: Double?
    public var servingGrams: Double
    public var servingLabel: String
    public var isLiquid: Bool
    public var confirmations: Int
    public var reports: Int
    /// Stored as Int 0 or 1 in CloudKit.
    public var hidden: Bool
    public var contentHash: String

    public init(
        barcode: String, name: String, brand: String? = nil,
        kcal: Double, protein: Double, carbs: Double, fat: Double,
        fiber: Double? = nil, sugar: Double? = nil, saturatedFat: Double? = nil, sodiumMg: Double? = nil,
        servingGrams: Double, servingLabel: String, isLiquid: Bool = false,
        confirmations: Int = 0, reports: Int = 0, hidden: Bool = false, contentHash: String? = nil
    ) {
        self.barcode = barcode
        self.name = name
        self.brand = brand
        self.kcal = kcal
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.fiber = fiber
        self.sugar = sugar
        self.saturatedFat = saturatedFat
        self.sodiumMg = sodiumMg
        self.servingGrams = servingGrams
        self.servingLabel = servingLabel
        self.isLiquid = isLiquid
        self.confirmations = confirmations
        self.reports = reports
        self.hidden = hidden
        self.contentHash = contentHash ?? Self.contentHash(
            barcode: barcode,
            nutrients: Nutrients(
                kcal: kcal, protein: protein, carbs: carbs, fat: fat,
                fiber: fiber, sugar: sugar, saturatedFat: saturatedFat, sodiumMg: sodiumMg
            )
        )
    }

    /// A custom or scanned food with a valid barcode. Custom foods without one are never shared.
    public init?(food: Food) {
        guard food.id.hasPrefix("barcode:") else { return nil }
        let raw = String(food.id.dropFirst("barcode:".count))
        guard let code = Barcode.normalized(raw), code == raw else { return nil }
        let portion = food.portions.first ?? FoodPortion(label: food.isLiquid ? "100 ml" : "100 g", grams: 100)
        let nutrients = food.per100g
        self.init(
            barcode: code, name: food.name, brand: food.brand,
            kcal: nutrients.kcal, protein: nutrients.protein, carbs: nutrients.carbs, fat: nutrients.fat,
            fiber: nutrients.fiber, sugar: nutrients.sugar, saturatedFat: nutrients.saturatedFat,
            sodiumMg: nutrients.sodiumMg, servingGrams: portion.grams, servingLabel: portion.label,
            isLiquid: food.isLiquid
        )
    }

    /// `barcode-<13 digits>-<contentHash>`, the CloudKit record name for this food.
    public var recordName: String {
        let digits = barcode.count < 13
            ? String(repeating: "0", count: 13 - barcode.count) + barcode
            : barcode
        return "barcode-\(digits)-\(contentHash)"
    }

    /// First 16 hex characters of SHA-256 over the barcode and the nutrients rounded to 1 decimal.
    public static func contentHash(barcode: String, nutrients: Nutrients) -> String {
        let input = hashInput(barcode: barcode, nutrients: nutrients)
        return String(SHA256.hex(Array(input.utf8)).prefix(16))
    }

    private static func hashInput(barcode: String, nutrients: Nutrients) -> String {
        [
            barcode,
            one(nutrients.kcal), one(nutrients.protein), one(nutrients.carbs), one(nutrients.fat),
            optionalOne(nutrients.fiber), optionalOne(nutrients.sugar), optionalOne(nutrients.saturatedFat),
            optionalOne(nutrients.sodiumMg)
        ].joined(separator: "|")
    }

    /// One decimal place, independent of locale, with no negative zero.
    private static func one(_ value: Double) -> String {
        let tenths = Int((value * 10).rounded())
        let sign = tenths < 0 ? "-" : ""
        let absolute = abs(tenths)
        return "\(sign)\(absolute / 10).\(absolute % 10)"
    }

    private static func optionalOne(_ value: Double?) -> String {
        value.map(one) ?? "-"
    }
}

/// A vote on a shared food. Public databases can't edit other people's records, so votes are new records.
public enum SharedFoodVoteKind: String, Codable, Sendable, Equatable {
    case confirm
    case report
}

/// The fields sent for one vote: the food record name, the kind and the day number. Nothing else.
public struct SharedFoodVote: Codable, Sendable, Equatable {
    public var foodRecordName: String
    public var kind: SharedFoodVoteKind
    public var deviceDay: Int

    public init(foodRecordName: String, kind: SharedFoodVoteKind, deviceDay: Int) {
        self.foodRecordName = foodRecordName
        self.kind = kind
        self.deviceDay = deviceDay
    }
}

/// One version of a barcode as the public database holds it, with the votes found for it.
public struct SharedFoodVersion: Sendable, Equatable {
    public var recordName: String
    public var food: SharedFood
    /// CloudKit's record creation date, used to pick the newest when counts tie.
    public var createdAt: Date?
    public var votes: [SharedFoodVote]

    public init(recordName: String? = nil, food: SharedFood, createdAt: Date? = nil, votes: [SharedFoodVote] = []) {
        self.recordName = recordName ?? food.recordName
        self.food = food
        self.createdAt = createdAt
        self.votes = votes
    }
}

/// A shared food with its counted votes, ready to show.
public struct SharedFoodResolution: Sendable, Equatable {
    public let recordName: String
    public let shared: SharedFood
    public let confirmations: Int
    public let reports: Int
    public let isHidden: Bool

    /// The shared food as the rest of the app uses it.
    public var food: Food {
        Food(
            id: "barcode:\(shared.barcode)",
            name: shared.name,
            brand: shared.brand,
            per100g: Nutrients(
                kcal: shared.kcal, protein: shared.protein, carbs: shared.carbs, fat: shared.fat,
                fiber: shared.fiber, sugar: shared.sugar, saturatedFat: shared.saturatedFat,
                sodiumMg: shared.sodiumMg
            ),
            portions: [FoodPortion(label: shared.servingLabel, grams: shared.servingGrams)],
            isLiquid: shared.isLiquid,
            source: .community(confirmations: confirmations)
        )
    }
}

/// Counting rules for shared foods: confirmations from confirm votes, hidden at 3 report votes,
/// and picking the best of several versions.
public enum SharedFoodVotes {
    public static let reportLimit = 3

    public static func confirmations(stored: Int = 0, votes: [SharedFoodVote]) -> Int {
        stored + votes.filter { $0.kind == .confirm }.count
    }

    public static func reports(stored: Int = 0, votes: [SharedFoodVote]) -> Int {
        stored + votes.filter { $0.kind == .report }.count
    }

    public static func resolve(_ version: SharedFoodVersion) -> SharedFoodResolution {
        let confirmationCount = confirmations(stored: version.food.confirmations, votes: version.votes)
        let reportCount = reports(stored: version.food.reports, votes: version.votes)
        return SharedFoodResolution(
            recordName: version.recordName,
            shared: version.food,
            confirmations: confirmationCount,
            reports: reportCount,
            isHidden: version.food.hidden || reportCount >= reportLimit
        )
    }

    /// The visible version with the most confirmations, then the newest, then the smallest record name.
    public static func best(of versions: [SharedFoodVersion]) -> SharedFoodResolution? {
        let ranked = versions
            .map { (resolution: resolve($0), createdAt: $0.createdAt, recordName: $0.recordName) }
            .filter { !$0.resolution.isHidden }
        let best = ranked.max { lhs, rhs in
            if lhs.resolution.confirmations != rhs.resolution.confirmations {
                return lhs.resolution.confirmations < rhs.resolution.confirmations
            }
            let leftDate = lhs.createdAt ?? .distantPast
            let rightDate = rhs.createdAt ?? .distantPast
            if leftDate != rightDate { return leftDate < rightDate }
            return lhs.recordName > rhs.recordName
        }
        return best?.resolution
    }
}

/// The public database boundary for shared foods. The only implementation is `CloudKitFoodStore` in the app.
public protocol SharedFoodStore: Sendable {
    /// Every version of a barcode in the public database, with its votes.
    func lookup(barcode: String) async throws -> [SharedFoodVersion]
    /// Creates the `SharedFood` record named `food.recordName`.
    func share(_ food: SharedFood) async throws
    /// Creates a `SharedFoodVote` record for a food record.
    func vote(_ recordName: String, kind: SharedFoodVoteKind) async throws
}

/// SHA-256 (FIPS 180-4) in plain Swift, so the Kit stays Foundation only on every platform.
private enum SHA256 {
    private static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ]

    static func hex(_ message: [UInt8]) -> String {
        var data = message
        let bitLength = UInt64(message.count) * 8
        data.append(0x80)
        while data.count % 64 != 56 { data.append(0) }
        for shift in stride(from: 56, through: 0, by: -8) {
            data.append(UInt8((bitLength >> UInt64(shift)) & 0xff))
        }

        var state: [UInt32] = [
            0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
        ]
        var schedule = [UInt32](repeating: 0, count: 64)

        for chunk in stride(from: 0, to: data.count, by: 64) {
            for index in 0..<16 {
                let offset = chunk + index * 4
                schedule[index] = UInt32(data[offset]) << 24 | UInt32(data[offset + 1]) << 16
                    | UInt32(data[offset + 2]) << 8 | UInt32(data[offset + 3])
            }
            for index in 16..<64 {
                let s0 = rotateRight(schedule[index - 15], 7) ^ rotateRight(schedule[index - 15], 18)
                    ^ (schedule[index - 15] >> 3)
                let s1 = rotateRight(schedule[index - 2], 17) ^ rotateRight(schedule[index - 2], 19)
                    ^ (schedule[index - 2] >> 10)
                schedule[index] = schedule[index - 16] &+ s0 &+ schedule[index - 7] &+ s1
            }

            var a = state[0], b = state[1], c = state[2], d = state[3]
            var e = state[4], f = state[5], g = state[6], h = state[7]
            for index in 0..<64 {
                let s1 = rotateRight(e, 6) ^ rotateRight(e, 11) ^ rotateRight(e, 25)
                let choice = (e & f) ^ (~e & g)
                let temp1 = h &+ s1 &+ choice &+ k[index] &+ schedule[index]
                let s0 = rotateRight(a, 2) ^ rotateRight(a, 13) ^ rotateRight(a, 22)
                let majority = (a & b) ^ (a & c) ^ (b & c)
                let temp2 = s0 &+ majority
                h = g
                g = f
                f = e
                e = d &+ temp1
                d = c
                c = b
                b = a
                a = temp1 &+ temp2
            }
            state[0] = state[0] &+ a
            state[1] = state[1] &+ b
            state[2] = state[2] &+ c
            state[3] = state[3] &+ d
            state[4] = state[4] &+ e
            state[5] = state[5] &+ f
            state[6] = state[6] &+ g
            state[7] = state[7] &+ h
        }

        return state.map { word in
            let bytes = [
                UInt8((word >> 24) & 0xff), UInt8((word >> 16) & 0xff),
                UInt8((word >> 8) & 0xff), UInt8(word & 0xff)
            ]
            return bytes.map { String(format: "%02x", $0) }.joined()
        }.joined()
    }

    private static func rotateRight(_ value: UInt32, _ count: UInt32) -> UInt32 {
        (value >> count) | (value << (32 - count))
    }
}
