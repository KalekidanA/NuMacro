// Sources/Features/Eat/AddFoodViewModel.swift — search, one-tap logging and the portion and custom food drafts.
import Foundation
import NuMacroKit
import Observation

/// State for AddFoodView: the query, meal and one-tap logging.
@MainActor
@Observable
final class AddFoodViewModel {
    let model: AppModel
    let day: Date
    var meal: Meal
    /// Typing runs a debounced search off the main actor and publishes `results`.
    var query = "" {
        didSet {
            guard query != oldValue else { return }
            scheduleSearch()
        }
    }
    /// Bundled and own foods that match the typed text. Empty before typing.
    private(set) var results: [Food] = []
    private(set) var favorites: [Food] = []
    private(set) var recents: [RecentFood] = []
    /// The food just logged with one tap, for the short "Logged" feedback.
    var loggedFoodID: String?
    /// The entry just logged with one tap, so the logged line can offer Undo.
    private(set) var loggedEntry: FoodEntry?
    var errorMessage: String?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let searchDelay: Duration
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    @ObservationIgnored private var listsRevision = -1

    init(
        model: AppModel,
        day: Date,
        meal: Meal,
        now: @escaping () -> Date = { .now },
        searchDelay: Duration = .milliseconds(120)
    ) {
        self.model = model
        self.day = day
        self.meal = meal
        self.now = now
        self.searchDelay = searchDelay
        reloadListsIfNeeded()
    }

    /// The typed text without surrounding spaces.
    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Waits for the current search to finish. For tests.
    func awaitSearch() async {
        await searchTask?.value
    }

    /// Runs the current query again, for example after foods finish loading.
    func retrySearch() {
        scheduleSearch()
    }

    /// Clears the brief logged line after its Undo window ends.
    func clearLoggedUndo() {
        loggedEntry = nil
    }

    /// Re-reads favorites and recents once per food revision.
    func reloadListsIfNeeded() {
        let revision = model.foodCacheRevision
        guard listsRevision != revision else { return }
        listsRevision = revision
        favorites = model.favoriteFoods
        recents = model.recentFoods(on: now())
    }

    private func scheduleSearch() {
        searchTask?.cancel()
        let text = trimmedQuery
        guard !text.isEmpty else {
            results = []
            searchTask = nil
            return
        }
        let bundle = model.foodSearchBundle
        let delay = searchDelay
        searchTask = Task { [weak self] in
            if delay > .zero {
                try? await Task.sleep(for: delay)
            }
            guard !Task.isCancelled else { return }
            let found = await Task.detached(priority: .userInitiated) { bundle.search(text) }.value
            guard !Task.isCancelled else { return }
            self?.results = found
        }
    }

    /// Where a food logged now should be saved: right now on today, or a time that fits the meal on a past day.
    var logDate: Date {
        FoodLogTime.date(on: day, meal: meal, calendar: model.calendar, now: now())
    }

    /// Logs a known amount with one tap from a recent or favorite row. The same row logs once until it resets.
    @discardableResult
    func quickLog(_ food: Food, amount: FoodAmount) -> Bool {
        guard loggedFoodID != food.id else { return false }
        errorMessage = nil
        do {
            let entry = try model.logFood(food, amount: amount, meal: meal, on: logDate)
            loggedFoodID = food.id
            loggedEntry = entry
            reloadListsIfNeeded()
            return true
        } catch {
            errorMessage = String(localized: "We couldn't save this food. Please try again.")
            return false
        }
    }

    /// Removes the entry from the last one-tap log. Returns true when it was removed.
    @discardableResult
    func undoLastLog() -> Bool {
        guard let entry = loggedEntry else { return false }
        errorMessage = nil
        do {
            try model.deleteEntry(entry)
            loggedEntry = nil
            loggedFoodID = nil
            reloadListsIfNeeded()
            return true
        } catch {
            errorMessage = String(localized: "We couldn't undo that log. Please try again.")
            return false
        }
    }
}

/// When food was eaten: now on today, or a time that fits the meal on a past day.
enum FoodLogTime {
    static func date(on day: Date, meal: Meal, calendar: Calendar, now: Date) -> Date {
        if calendar.isDate(day, inSameDayAs: now) { return now }
        let hour: Int = switch meal {
        case .breakfast: 8
        case .lunch: 12
        case .dinner: 18
        case .snack: 15
        }
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
    }

    /// The day Eat shows when the app is opened again. Someone who was on today moves along to the new day;
    /// a past day they picked stays.
    static func dayToShow(selected: Date, lastToday: Date, today: Date) -> Date {
        selected == lastToday ? today : selected
    }

    /// The start of the next day after `date`, so Eat can move along when midnight passes.
    static func nextMidnight(after date: Date, calendar: Calendar) -> Date? {
        let start = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: start)
    }
}

/// The chosen portion and quantity for one food, with live calories and checks.
struct PortionDraft: Equatable {
    static let maxGrams: Double = 5_000

    let food: Food
    var portionIndex: Int
    var quantityText: String

    /// Plain weight or volume labels that come after a natural unit like "cup" or "egg".
    private static let weightLabels: Set<String> = ["g", "ml", "oz", "fl oz", "100 g", "100 ml"]

    /// A natural unit first (1 egg, 1 cup), falling back to the food's default portion when it only has grams.
    static func naturalAmount(for food: Food) -> FoodAmount {
        if let natural = food.portions.first(where: { !weightLabels.contains($0.label.lowercased()) }) {
            return FoodAmount(quantity: 1, portion: natural)
        }
        return food.defaultAmount
    }

    /// Uses the given amount, then the food's natural unit, before plain grams.
    init(food: Food, amount: FoodAmount? = nil) {
        self.food = food
        let choices = food.amountChoices
        let start = amount ?? Self.naturalAmount(for: food)
        if let index = choices.firstIndex(where: {
            $0.label == start.portion.label && abs($0.grams - start.portion.grams) < 0.001
        }) {
            portionIndex = index
        } else {
            portionIndex = 0
        }
        quantityText = Self.text(for: start.quantity)
    }

    var choices: [FoodPortion] {
        food.amountChoices
    }

    var portion: FoodPortion {
        let options = choices
        return options.indices.contains(portionIndex) ? options[portionIndex] : food.defaultAmount.portion
    }

    var quantity: Double? {
        guard let value = QuickAddDraft.number(from: quantityText), value.isFinite else { return nil }
        return value
    }

    /// The total weight of the chosen amount.
    var grams: Double {
        (quantity ?? 0) * portion.grams
    }

    /// The amount to save, or nil while the quantity has a problem.
    var amount: FoodAmount? {
        guard problem == nil, let quantity else { return nil }
        return FoodAmount(quantity: quantity, portion: portion)
    }

    /// Live calories and macros for the chosen amount. Zero while the quantity has a problem.
    var nutrients: Nutrients {
        guard let amount else { return .zero }
        return food.nutrients(for: amount)
    }

    /// A plain line when the quantity needs fixing, otherwise nil.
    var problem: String? {
        guard let quantity, quantity > 0 else {
            return String(localized: "Enter an amount over 0.")
        }
        guard quantity * portion.grams <= Self.maxGrams else {
            return String(localized: "Enter an amount up to 5,000 g.")
        }
        return nil
    }

    /// How much one step changes the quantity: 10 for g and ml, otherwise 0.5.
    var step: Double {
        let label = portion.label
        return label == "g" || label == "ml" ? 10 : 0.5
    }

    /// Steps the quantity up or down by one step, never below zero.
    mutating func adjust(by direction: Int) {
        let current = quantity ?? 0
        let next = max(0, current + Double(direction) * step)
        quantityText = Self.text(for: next)
    }

    /// No grouping: "1,000" would be read back as 1.
    static func text(for value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never))
    }
}

/// The typed fields for a custom food: per serving, saved per 100 g.
struct CustomFoodDraft: Equatable {
    static let maxServingGrams: Double = 5_000
    static let maxCalories: Double = 5_000
    static let maxMacroGrams: Double = 500

    var name = ""
    var servingGrams = ""
    var calories = ""
    var protein = ""
    var carbs = ""
    var fat = ""

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var serving: Double? {
        QuickAddDraft.number(from: servingGrams)
    }

    /// A plain line when a field needs fixing, otherwise nil.
    var problem: String? {
        if trimmedName.isEmpty {
            return String(localized: "Enter a name.")
        }
        guard let grams = serving, grams.isFinite, grams > 0 else {
            return String(localized: "Enter the serving size in grams, for example 30.")
        }
        guard grams <= Self.maxServingGrams else {
            return String(localized: "Enter a serving up to 5,000 g.")
        }
        guard let kcal = QuickAddDraft.number(from: calories), kcal.isFinite else {
            return String(localized: "Enter calories per serving, for example 120.")
        }
        guard (0...Self.maxCalories).contains(kcal) else {
            return String(localized: "Enter calories from 0 to 5,000.")
        }
        let fields = [
            (protein, String(localized: "protein")),
            (carbs, String(localized: "carbs")),
            (fat, String(localized: "fat"))
        ]
        for (text, field) in fields {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            guard let value = QuickAddDraft.number(from: trimmed), value.isFinite,
                  (0...Self.maxMacroGrams).contains(value) else {
                return String(localized: "Enter \(field) from 0 to 500 g.")
            }
        }
        // Labels round, so allow a little over. Pure fat is the most calories a gram can hold.
        let macroGrams = fields.reduce(0) { $0 + (QuickAddDraft.number(from: $1.0) ?? 0) }
        guard macroGrams <= grams * 1.05 + 1.5, kcal <= grams * 9.02 + 5 else {
            return String(localized: "That's more than fits in \(PortionDraft.text(for: grams)) g. Check the serving size.")
        }
        return nil
    }

    /// Calories and macros for 100 g, or nil while a field has a problem.
    var per100g: Nutrients? {
        guard problem == nil, let serving, let kcal = QuickAddDraft.number(from: calories) else { return nil }
        let factor = 100 / serving
        func grams(_ text: String) -> Double {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? 0 : (QuickAddDraft.number(from: trimmed) ?? 0)
        }
        return Nutrients(
            kcal: kcal * factor, protein: grams(protein) * factor,
            carbs: grams(carbs) * factor, fat: grams(fat) * factor
        )
    }

    /// The food to save, or nil while a field has a problem.
    func makeFood(id: String = "custom:\(UUID().uuidString)") -> Food? {
        guard let per100g, let serving else { return nil }
        return Food(
            id: id, name: trimmedName, per100g: per100g,
            portions: [FoodPortion(label: "serving", grams: serving)]
        )
    }
}
