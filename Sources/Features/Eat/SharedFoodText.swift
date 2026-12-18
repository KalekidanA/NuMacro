// Sources/Features/Eat/SharedFoodText.swift — words and rules for shared foods: community foods and the opt-in.
import Foundation
import NuMacroKit

enum SharedFoodText {
    // MARK: Community food confirm screen

    static let communityEyebrow = String(localized: "Community food")
    static let communityTitle = String(localized: "Check the label")
    static let confirmSentence = String(localized: "These numbers were added by NuMacro users. Check the label before you log.")
    static let logAction = String(localized: "Log")
    static let matchesLabel = String(localized: "This matches the label")
    static let fixNumbers = String(localized: "Fix numbers")
    static let fixNumbersNotice = String(localized: "Check the label and fix any numbers that don't match.")
    static let report = String(localized: "Report these numbers")
    static let reportReasonsTitle = String(localized: "What is wrong?")
    static let reportWrongNumbers = String(localized: "Wrong numbers")
    static let reportWrongFood = String(localized: "Wrong food")
    static let reportOther = String(localized: "Other")
    static let reportThanks = String(localized: "Thanks. Reported foods are reviewed.")
    static let confirmThanks = String(localized: "Thanks. You confirmed this food.")
    static let voteNotSent = String(localized: "Couldn't send that just now. You can try again later.")
    static let cancel = String(localized: "Cancel")

    // MARK: Custom food form

    static let shareSection = String(localized: "Shared foods")
    static let shareSwitch = String(localized: "Share this food")
    static let shareSwitchDetail = String(localized: "The barcode, name, brand, serving size and nutrition numbers per 100 g go to the public shared foods list. Nothing about you or your food log is sent.")
    static let shareOffDetail = String(localized: "Shared foods are off. Turn them on in Settings > Privacy to share this food.")
    static let optInTitle = String(localized: "Share foods with other NuMacro users?")
    static let optInMessage = String(localized: "Shared foods are public: the barcode, name, brand, serving size and nutrition numbers. Nothing about you, your food log or your phone is sent. You can change this any time in Settings > Privacy.")
    static let optInTurnOn = String(localized: "Share foods")
    static let optInNotNow = String(localized: "Not now")

    // MARK: Privacy screen

    static let privacyTitle = String(localized: "Shared foods")
    static let privacySwitch = String(localized: "Use shared foods")
    static let privacyOnNote = String(localized: "Community foods from other NuMacro users show up when a barcode isn't in the other food lists. Foods you save with a barcode can be shared.")
    static let privacyOffNote = String(localized: "Turning this off stops sharing and community lookups on this phone. Foods you shared before stay in the public database.")
    static let privacyWhatSentTitle = String(localized: "What is sent")
    static let privacyWhatSent = String(localized: "A shared food has its barcode, name, brand, serving size and nutrition numbers per 100 g. Nothing about you, your food log or your phone is sent.")
    static let privacyPublicTitle = String(localized: "Public")
    static let privacyPublic = String(localized: "Shared foods are saved in a public database. Anyone using NuMacro can find them by barcode, and no one account owns them. NuMacro can remove entries that are reported.")

    // MARK: Source words

    /// "1 person confirmed" or "4 people confirmed".
    static func confirmationsText(_ count: Int) -> String {
        if count == 1 { return String(localized: "1 person confirmed") }
        return String(localized: "\(count) people confirmed")
    }

    /// The plain source line for a food added by other NuMacro users.
    static func communityDetail(confirmations: Int) -> String {
        if confirmations > 0 {
            return String(localized: "Added by NuMacro users, \(confirmationsText(confirmations)). Check the label")
        }
        return String(localized: "Added by NuMacro users. Not confirmed yet. Check the label")
    }

    /// The source line on the portion sheet. A single confirmation is Open Food Facts, as before;
    /// shared foods with any other count get the community wording.
    static func portionSourceDetail(for food: Food) -> String {
        switch food.displaySource {
        case .community(let confirmations):
            if confirmations == 1 { return FoodText.sourceDetail(.community(confirmations: 1)) }
            return communityDetail(confirmations: confirmations)
        case .verified, .yours:
            return FoodText.sourceDetail(food.displaySource)
        }
    }
}

/// When the shared foods opt-in question is asked and whether the share switch shows. Rules are in plan 2.11.
struct SharedFoodPrompt {
    static let askedKey = "sharedFoodsOptInAsked"

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// True after the question was answered once on this phone.
    var hasAsked: Bool {
        defaults.bool(forKey: Self.askedKey)
    }

    /// Remembers that the one-time question was answered.
    func markAsked() {
        defaults.set(true, forKey: Self.askedKey)
    }

    /// Asked once, the first time a food with a valid barcode is saved while shared foods are off.
    func needsQuestion(for food: Food, optIn: Bool) -> Bool {
        !optIn && !hasAsked && Self.hasValidBarcode(food)
    }

    /// The share switch shows only for a food with a valid barcode. It starts on only when shared foods are on.
    static func shareSwitchDefault(optIn: Bool) -> Bool {
        optIn
    }

    static func hasValidBarcode(_ food: Food) -> Bool {
        SharedFood(food: food) != nil
    }

    /// Checks a food id before a food is built, so the custom food form can show the share switch.
    static func hasValidBarcode(id: String?) -> Bool {
        guard let id, id.hasPrefix("barcode:") else { return false }
        let raw = String(id.dropFirst("barcode:".count))
        return Barcode.normalized(raw) == raw
    }
}
