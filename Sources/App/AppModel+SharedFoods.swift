// Sources/App/AppModel+SharedFoods.swift — shared foods: community lookup, sharing, votes and the opt-in.
import Foundation
import NuMacroKit
import OSLog

private let sharedFoodsLogger = Logger(subsystem: "com.upbeamtech.numacro", category: "shared-foods")
private let sharedFoodVotesKey = "sharedFoodVotes"

extension AppModel {
    // MARK: Community lookup

    /// The best visible community food for a barcode, when shared foods are on.
    /// Never throws: offline, no iCloud account or a timeout returns nil.
    func communityFood(barcode: String) async -> Food? {
        guard sharedFoodsOptIn, let code = Barcode.normalized(barcode) else { return nil }
        do {
            let versions = try await sharedStore.lookup(barcode: code)
            return SharedFoodVotes.best(of: versions)?.food
        } catch {
            sharedFoodsLogger.info("Shared food lookup skipped: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: Sharing

    /// Shares a custom or incomplete scanned food that has a valid barcode. Only with the opt-in on.
    /// Never throws: failures and timeouts return false and nothing blocks logging.
    @discardableResult
    func shareFood(_ food: Food) async -> Bool {
        guard sharedFoodsOptIn, let shared = SharedFood(food: food) else { return false }
        do {
            try await sharedStore.share(shared)
            return true
        } catch {
            sharedFoodsLogger.info("Shared food not sent: \(error.localizedDescription)")
            return false
        }
    }

    // MARK: Votes

    /// True when this phone already sent this vote for this version of the food.
    func hasVotedSharedFood(_ food: Food, kind: SharedFoodVoteKind) -> Bool {
        guard let shared = SharedFood(food: food) else { return false }
        return givenSharedVotes().contains(Self.sharedVoteKey(shared.recordName, kind))
    }

    /// "This matches the label": adds one confirm vote once per food version on this phone.
    /// Returns true when the confirm is recorded (now or earlier). Never throws.
    @discardableResult
    func confirmSharedFood(_ food: Food) async -> Bool {
        await sendSharedVote(food, kind: .confirm)
    }

    /// "Report these numbers": adds one report vote once per food version on this phone.
    /// No text from the user is sent. Returns true when the report is recorded. Never throws.
    @discardableResult
    func reportSharedFood(_ food: Food) async -> Bool {
        await sendSharedVote(food, kind: .report)
    }

    private func sendSharedVote(_ food: Food, kind: SharedFoodVoteKind) async -> Bool {
        guard sharedFoodsOptIn, let shared = SharedFood(food: food) else { return false }
        let key = Self.sharedVoteKey(shared.recordName, kind)
        if givenSharedVotes().contains(key) { return true }
        do {
            try await sharedStore.vote(shared.recordName, kind: kind)
            rememberSharedVote(key)
            return true
        } catch {
            sharedFoodsLogger.info("Shared food vote not sent: \(error.localizedDescription)")
            return false
        }
    }

    // MARK: Storage

    /// Clears the opt-in, the asked flag and this phone's vote history. Only needed after deleting everything.
    func forgetSharedFoods() {
        sharedFoodsOptIn = false
        defaults.removeObject(forKey: Key.sharedFoodsOptIn)
        defaults.removeObject(forKey: SharedFoodPrompt.askedKey)
        defaults.removeObject(forKey: sharedFoodVotesKey)
    }

    private func givenSharedVotes() -> Set<String> {
        Set(defaults.stringArray(forKey: sharedFoodVotesKey) ?? [])
    }

    private func rememberSharedVote(_ key: String) {
        var votes = givenSharedVotes()
        votes.insert(key)
        defaults.set(votes.sorted(), forKey: sharedFoodVotesKey)
    }

    private static func sharedVoteKey(_ recordName: String, _ kind: SharedFoodVoteKind) -> String {
        "\(recordName):\(kind.rawValue)"
    }
}
