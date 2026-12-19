// Sources/Features/Eat/DescribeMealViewModel.swift — the described text, the foods found for it, and logging them.
import Foundation
import NuMacroKit
import Observation

@MainActor
@Observable
final class DescribeMealViewModel {
    /// One food in the list. `draft` is nil until a food is found or picked.
    struct Row: Identifiable, Equatable {
        let id: Int
        let item: DescribedItem
        var draft: PortionDraft?
    }

    /// Longer texts don't fit the on-device model.
    static let maxCharacters = 500

    let model: AppModel
    let day: Date
    var meal: Meal
    var text = ""
    private(set) var rows: [Row] = []
    private(set) var isReading = false
    private(set) var errorMessage: String?
    /// The entries saved by the last successful log, so the screen can offer Undo.
    private(set) var lastLoggedEntries: [FoodEntry] = []
    /// The text the rows came from.
    private var readText = ""
    private var nextRowID = 0
    @ObservationIgnored private let now: () -> Date

    init(model: AppModel, day: Date, meal: Meal, now: @escaping () -> Date = { .now }) {
        self.model = model
        self.day = day
        self.meal = meal
        self.now = now
    }

    private var trimmedText: String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxCharacters))
    }

    var canRead: Bool { !trimmedText.isEmpty && !isReading }

    /// True when the text was read and there is something to log. Changing the text means reading it again.
    var isReadyToLog: Bool { !isReading && trimmedText == readText && foodCount > 0 }

    /// Foods that will be logged. Items without a food don't count.
    var foodCount: Int { rows.count { $0.draft != nil } }

    var totalCalories: Double {
        rows.reduce(0) { $0 + ($1.draft?.nutrients.kcal ?? 0) }
    }

    func read() async {
        guard canRead else { return }
        let asked = trimmedText
        isReading = true
        errorMessage = nil
        rows = []
        defer { isReading = false }
        do {
            let matches = try await model.describeMeal(asked)
            guard !Task.isCancelled else { return }
            rows = matches.map { match in
                nextRowID += 1
                let draft = match.food.map { PortionDraft(food: $0, amount: match.amount) }
                return Row(id: nextRowID, item: match.item, draft: draft)
            }
            readText = asked
            if rows.isEmpty { errorMessage = Self.unreadable }
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = Self.unreadable
        }
    }

    private static var unreadable: String { String(localized: "Couldn't read that. Try search instead.") }

    func setDraft(_ draft: PortionDraft, for id: Int) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        rows[index].draft = draft
        errorMessage = nil
    }

    /// Uses another food, keeping the described amount where it fits.
    func replace(_ id: Int, with food: Food) {
        guard let row = rows.first(where: { $0.id == id }) else { return }
        setDraft(PortionDraft(food: food, amount: DescribedMeal.amount(for: row.item, of: food)), for: id)
    }

    func remove(_ id: Int) {
        rows.removeAll { $0.id == id }
        errorMessage = nil
    }

    /// Logs every row with a food. Returns false, with a message, when an amount needs fixing or saving fails.
    func log() -> Bool {
        lastLoggedEntries = []
        guard isReadyToLog else { return false }
        errorMessage = nil
        if let row = rows.first(where: { $0.draft?.problem != nil }), let draft = row.draft, let problem = draft.problem {
            errorMessage = "\(draft.food.name): \(problem)"
            return false
        }
        let date = FoodLogTime.date(on: day, meal: meal, calendar: model.calendar, now: now())
        for row in rows {
            guard let draft = row.draft, let amount = draft.amount else { continue }
            do {
                let entry = try model.logFood(draft.food, amount: amount, meal: meal, on: date, now: now())
                if let entry { lastLoggedEntries.append(entry) }
                // Gone from the list, so trying again never logs it twice.
                rows.removeAll { $0.id == row.id }
            } catch {
                errorMessage = String(localized: "We couldn't save this food. Please try again.")
                return false
            }
        }
        return true
    }
}
