// Sources/Intelligence/MealDescriber.swift — splits a described meal into foods with Apple's on-device model.
import FoundationModels
import NuMacroKit

/// Splits "two eggs and toast" into items. Never gives calories.
protocol MealDescribing: Sendable {
    var isAvailable: Bool { get }
    func items(in text: String) async throws -> [DescribedItem]
}

struct MealDescriber: MealDescribing {
    @Generable
    struct Meal {
        @Guide(description: "Every food and drink in the text, in the same order", .maximumCount(15))
        var items: [Item]
    }

    /// Copied words only. Asked for numbers, the model reads "200 g" as 2.
    @Generable
    struct Item {
        @Guide(description: "The amount copied exactly from the text, number and unit, like '200 g', 'two', 'half a cup' or 'a slice'. Empty when the text has none")
        var amount: String
        @Guide(description: "The food copied from the text, without the amount, like 'scrambled eggs'")
        var food: String
    }

    private static let instructions = """
        Split the user's description of a meal into separate foods and drinks.
        Only list what the text names. Never add foods, and never guess weights or calories.
        Keep a dish with a common name as one food, like "chicken salad" or "peanut butter sandwich".
        Keep words that say how a food was made, like "grilled" or "whole wheat".
        Example: "two eggs, a slice of rye toast with butter and 350 g grilled turkey" has four items:
        amount "two", food "eggs"; amount "a slice", food "rye toast"; amount "", food "butter"; \
        amount "350 g", food "grilled turkey".
        """

    var isAvailable: Bool {
        let model = SystemLanguageModel.default
        return model.availability == .available && model.supportsLocale()
    }

    func items(in text: String) async throws -> [DescribedItem] {
        // A new session each time, so one meal never changes the next.
        let session = LanguageModelSession(instructions: Self.instructions)
        let options = GenerationOptions(samplingMode: .greedy)
        let response = try await session.respond(to: text, generating: Meal.self, options: options)
        return response.content.items.map { DescribedItem(amountText: $0.amount, food: $0.food) }
    }
}
