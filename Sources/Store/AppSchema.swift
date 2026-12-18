// Sources/Store/AppSchema.swift — every SwiftData model, and how the database is opened.
import SwiftData

enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        ProfileRecord.self,
        WeightRecord.self,
        AdjustmentRecord.self,
        WorkoutRecord.self,
        SwapRecord.self,
        FoodEntryRecord.self,
        SavedFoodRecord.self,
        MealPlanRecord.self,
        GroceryCheckRecord.self,
        ScanRecord.self,
        LearningRecord.self
    ]

    /// `inMemory` is for tests and previews.
    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: configuration)
    }
}
