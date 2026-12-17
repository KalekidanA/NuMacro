// Sources/Features/Train/TrainingText.swift — user-facing titles for splits, days, muscles and workout prescriptions.
import Foundation
import NuMacroKit

extension Split {
    var title: String {
        switch self {
        case .fullBody: String(localized: "Full Body")
        case .upperLower: String(localized: "Upper / Lower")
        case .pushPullLegs: String(localized: "Push / Pull / Legs")
        case .pushPullLegsUpperLower: String(localized: "Push / Pull / Legs + Upper / Lower")
        case .fullBodyUpperLower: String(localized: "Full Body + Upper / Lower")
        }
    }
}

extension DayKind {
    var title: String {
        switch self {
        case .fullBodyA: String(localized: "Full Body A")
        case .fullBodyB: String(localized: "Full Body B")
        case .fullBodyC: String(localized: "Full Body C")
        case .upperA: String(localized: "Upper A")
        case .upperB: String(localized: "Upper B")
        case .lowerA: String(localized: "Lower A")
        case .lowerB: String(localized: "Lower B")
        case .push: String(localized: "Push")
        case .pull: String(localized: "Pull")
        case .legs: String(localized: "Legs")
        }
    }
}

extension MuscleGroup {
    var title: String {
        switch self {
        case .chest: String(localized: "Chest")
        case .back: String(localized: "Back")
        case .shoulders: String(localized: "Shoulders")
        case .biceps: String(localized: "Biceps")
        case .triceps: String(localized: "Triceps")
        case .quads: String(localized: "Quads")
        case .hamstrings: String(localized: "Hamstrings")
        case .glutes: String(localized: "Glutes")
        case .calves: String(localized: "Calves")
        case .core: String(localized: "Core")
        }
    }
}

extension LoadType {
    var title: String {
        switch self {
        case .barbell: String(localized: "Barbell")
        case .dumbbell: String(localized: "Dumbbell")
        case .machine: String(localized: "Machine")
        case .cable: String(localized: "Cable")
        case .band: String(localized: "Band")
        case .bodyweight: String(localized: "Bodyweight")
        }
    }
}

enum TrainingText {
    /// Position of a planned day in the week, for example "Workout 2 of 4".
    static func workoutPosition(index: Int, count: Int) -> String {
        guard count > 0 else { return "" }
        let position = min(max(index + 1, 1), count)
        return String(localized: "Workout \(position) of \(count)")
    }

    /// Sets, reps (or seconds when timed) and the target load in the user's units.
    /// Falls back to the planned rep range when there is no target yet.
    static func targetLine(
        target: SetTarget?,
        prescription: Prescription,
        exercise: Exercise,
        units: UnitSystem
    ) -> String {
        guard let target else {
            return prescriptionText(prescription, exercise: exercise)
        }
        let amount = exercise.isTimed
            ? String(localized: "\(target.sets) × \(target.reps) s")
            : String(localized: "\(target.sets) × \(target.reps) reps")
        return "\(amount) · \(loadText(kg: target.loadKg, exercise: exercise, units: units))"
    }

    /// The planned rep range, for example "3 × 6-10 reps" or "3 × 20-60 s".
    static func prescriptionText(_ prescription: Prescription, exercise: Exercise) -> String {
        let reps = prescription.minReps == prescription.maxReps
            ? "\(prescription.minReps)"
            : "\(prescription.minReps)-\(prescription.maxReps)"
        if exercise.isTimed {
            return String(localized: "\(prescription.sets) × \(reps) s")
        }
        return String(localized: "\(prescription.sets) × \(reps) reps")
    }

    /// A target load in the user's units. Barbell and dumbbell loads in lb snap to the nearest 5 lb.
    static func loadText(kg: Double?, exercise: Exercise, units: UnitSystem) -> String {
        guard let kg else {
            return loadLabel(for: exercise.loadType)
        }
        switch units {
        case .metric:
            let value = UnitConverter.displayWeight(kg: kg, in: .metric)
            return "\(numberText(value)) kg"
        case .imperial:
            let pounds = UnitConverter.weight(kg: kg, in: .imperial)
            let shown: Double
            if exercise.loadType == .barbell || exercise.loadType == .dumbbell {
                shown = max(5, UnitConverter.roundToStep(pounds, step: 5))
            } else {
                shown = UnitConverter.roundHalfUp(pounds, decimals: 1)
            }
            return "\(numberText(shown)) lb"
        }
    }

    /// True when the last finished workout was 7 or more calendar days ago.
    /// A brand new user has nothing to pick up yet, so no previous workout means false.
    static func isReturningAfterGap(lastFinished: Date?, today: Date, calendar: Calendar = .current) -> Bool {
        guard let lastFinished else { return false }
        let from = calendar.startOfDay(for: lastFinished)
        let to = calendar.startOfDay(for: today)
        let days = calendar.dateComponents([.day], from: from, to: to).day ?? 0
        return days >= 7
    }

    private static func loadLabel(for loadType: LoadType) -> String {
        switch loadType {
        case .bodyweight: String(localized: "Bodyweight")
        case .band: String(localized: "Band")
        default: String(localized: "No load")
        }
    }

    private static func numberText(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }
}
