// Sources/App/PreviewData.swift — an in-memory app model with no Apple Health access, for previews.
import Foundation
import NuMacroKit

@MainActor
enum PreviewData {
    static func model() -> AppModel? {
        guard let container = try? AppSchema.makeContainer(inMemory: true) else { return nil }
        return try? AppModel(
            container: container,
            health: PreviewHealth(),
            defaults: UserDefaults(suiteName: "preview") ?? .standard
        )
    }

    /// A finished onboarding and a sample day of food.
    static func modelWithFood(now: Date = .now) -> AppModel? {
        guard let model = model() else { return nil }
        let calendar = Calendar.current
        let profile = UserProfile(
            name: "Alex",
            sex: .male,
            birthDate: calendar.date(byAdding: .year, value: -30, to: now) ?? now,
            heightCm: 180,
            startWeightKg: 80,
            startDate: now
        )
        let morning = calendar.startOfDay(for: now)
        do {
            try model.completeOnboarding(profile, termsVersion: "1.0", now: now)
            try model.logFood(
                oatmeal, amount: oatmeal.defaultAmount, meal: .breakfast, on: morning.addingTimeInterval(8 * 3_600)
            )
            try model.logFood(
                egg, amount: FoodAmount(quantity: 2, portion: egg.defaultAmount.portion), meal: .breakfast,
                on: morning.addingTimeInterval(8 * 3_600 + 60)
            )
            try model.quickAdd(
                name: "Chicken wrap", nutrients: Nutrients(kcal: 520, protein: 38, carbs: 48, fat: 19), meal: .lunch,
                on: morning.addingTimeInterval(12.5 * 3_600)
            )
            try model.setFavorite(egg, true)
            return model
        } catch {
            return nil
        }
    }

    private static let egg = Food(
        id: "custom:preview-egg", name: "Egg, boiled",
        per100g: Nutrients(kcal: 155, protein: 12.6, carbs: 1.1, fat: 10.6),
        portions: [FoodPortion(label: "large", grams: 50)]
    )
    private static let oatmeal = Food(
        id: "custom:preview-oatmeal", name: "Oatmeal",
        per100g: Nutrients(kcal: 71, protein: 2.5, carbs: 12, fat: 1.5, fiber: 1.7),
        portions: [FoodPortion(label: "cup, cooked", grams: 240)]
    )
}

struct PreviewHealth: HealthProviding {
    var isAvailable: Bool { true }
    func requestAuthorization() async throws {}
    func weightWriteAuthorized() async -> Bool { true }
    func snapshot() async -> HealthSnapshot { HealthSnapshot() }
    func dailyActivity(days: Int, today: Date, calendar: Calendar) async throws -> [DailyActivity] { [] }
    func weightChanges(since anchor: Data?) async throws -> HealthWeightChanges {
        let sample = HealthWeight(uuid: "preview", date: .now, kg: 80, isFromThisApp: false)
        return HealthWeightChanges(added: [sample], deletedUUIDs: [])
    }
    func saveWeight(kg: Double, date: Date) async throws -> HealthWeight {
        HealthWeight(uuid: UUID().uuidString, date: date, kg: kg, isFromThisApp: true)
    }
    func canSaveWorkouts() async throws -> Bool { true }
    func saveWorkout(_ workout: HealthWorkout) async throws -> String { workout.id.uuidString }
    func startObservingWeight(onChange: @escaping @Sendable () async -> Void) async {}
    func stopObservingWeight() async {}
}
