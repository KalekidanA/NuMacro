// Sources/Features/Onboarding/OnboardingDraft.swift — answers collected during onboarding, kept as plain values.
import Foundation
import NuMacroKit

/// Everything the onboarding steps edit. Values stay in metric; views convert only for display.
struct OnboardingDraft: Equatable {
    var name = ""
    var goal: Goal?
    var pace: Pace = .standard
    var targetWeightText = ""

    var sex: Sex?
    var birthDate: Date?
    var heightText = ""
    var weightText = ""
    var bodyFatText = ""
    /// Set to `.smartScale` when a value comes from Apple Health; typing a value makes it `.selfEstimate`.
    var bodyFatSource: BodyFatSource?

    var lifestyle: Lifestyle = .light
    var experience: Experience = .beginner
    var trainingDaysPerWeek = 4
    var sessionMinutes = 60
    var equipment: Equipment = .fullGym

    var injuries: Set<Injury> = []
    var doctorLimits: DoctorLimits = .none
    var doctorMaxCaloriesText = ""
    var doctorMinCaloriesText = ""
    var doctorSodiumText = ""
    var doctorMaxSessionText = ""
    var dietTags: Set<DietTag> = []
    var allergens: Set<Allergen> = []
    var likedFoods: [String] = []
    var isAdult = false
    var unitSystem: UnitSystem = .imperial

    /// About 30 years ago, used when the user starts entering a birth date by hand.
    var defaultBirthDate: Date {
        Calendar.current.date(byAdding: .year, value: -30, to: .now) ?? .now
    }

    // MARK: Parsed values

    var heightCm: Double? { Self.number(from: heightText) }
    var weightKg: Double? { Self.number(from: weightText) }
    var bodyFatPercent: Double? { Self.number(from: bodyFatText) }
    var targetWeightKg: Double? { Self.number(from: targetWeightText) }

    var isLoseFatBlocked: Bool {
        guard goal == .loseFat, let height = heightCm, (100...250).contains(height),
              let weight = weightKg, (20...400).contains(weight) else { return false }
        return weight < Self.minimumHealthyKg(heightCm: height)
    }

    // MARK: Edits

    mutating func setBodyFatText(_ value: String) {
        bodyFatText = value
        bodyFatSource = Self.number(from: value) == nil ? nil : .selfEstimate
    }

    /// Fills only answers that are still empty. Returns how many fields were filled.
    @discardableResult
    mutating func prefill(from snapshot: HealthSnapshot) -> Int {
        var filled = 0
        if sex == nil, let value = snapshot.sex {
            sex = value
            filled += 1
        }
        if birthDate == nil, let value = snapshot.birthDate {
            birthDate = value
            filled += 1
        }
        if heightCm == nil, let value = snapshot.heightCm, (100...250).contains(value) {
            heightText = Self.text(for: value)
            filled += 1
        }
        if weightKg == nil, let value = snapshot.weightKg, (20...400).contains(value) {
            weightText = Self.text(for: value)
            filled += 1
        }
        if bodyFatPercent == nil, let value = snapshot.bodyFatPercent, (3...60).contains(value) {
            bodyFatText = Self.text(for: value)
            bodyFatSource = .smartScale
            filled += 1
        }
        return filled
    }

    // MARK: Validation

    /// Hard healthy-weight limit for a height: BMI 18.5.
    static func minimumHealthyKg(heightCm: Double) -> Double {
        18.5 * pow(heightCm / 100, 2)
    }

    /// What stops the user moving on from `step`, or nil when the step is ready.
    func problem(for step: OnboardingStep) -> String? {
        switch step {
        case .goal:
            if goal == nil {
                return String(localized: "Choose a goal to continue.")
            }
            if !targetWeightText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guard let target = targetWeightKg, (20...400).contains(target) else {
                    return String(localized: "Enter your goal weight in kg, for example 75, or leave it blank.")
                }
            }
            return goalWeightProblem
        case .aboutYou:
            if !heightText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guard let height = heightCm, (100...250).contains(height) else {
                    return String(localized: "Enter your height in cm, for example 175.")
                }
            }
            if !weightText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guard let weight = weightKg, (20...400).contains(weight) else {
                    return String(localized: "Enter your weight in kg, for example 75.5.")
                }
            }
            if !bodyFatText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guard let bodyFat = bodyFatPercent, (3...60).contains(bodyFat) else {
                    return String(localized: "Enter a body fat percentage between 3 and 60, or leave it blank.")
                }
            }
            return goalWeightProblem
        case .health:
            return goalWeightProblem
        case .training:
            return nil
        case .limits:
            return limitsProblem
        case .food:
            return nil
        case .agreement:
            return isAdult ? nil : String(localized: "Confirm that you're 18 or older to continue.")
        case .summary:
            return makeProfile(startDate: .now) == nil
                ? String(localized: "Some answers are missing. Go back and check each step.")
                : nil
        }
    }

    private var limitsProblem: String? {
        if let problem = Self.wholeNumberProblem(
            text: doctorMinCaloriesText,
            message: String(localized: "Enter calorie limits as whole numbers in kcal, or leave them blank.")
        ) {
            return problem
        }
        if let problem = Self.wholeNumberProblem(
            text: doctorMaxCaloriesText,
            message: String(localized: "Enter calorie limits as whole numbers in kcal, or leave them blank.")
        ) {
            return problem
        }
        if let minCalories = Self.wholeNumber(from: doctorMinCaloriesText),
           let maxCalories = Self.wholeNumber(from: doctorMaxCaloriesText),
           minCalories > maxCalories {
            return String(localized: "Your calorie minimum can't be higher than your calorie maximum.")
        }
        if let problem = Self.wholeNumberProblem(
            text: doctorSodiumText,
            message: String(localized: "Enter the sodium limit as a whole number in mg, or leave it blank.")
        ) {
            return problem
        }
        return Self.wholeNumberProblem(
            text: doctorMaxSessionText,
            message: String(localized: "Enter the session limit as a whole number of minutes, or leave it blank.")
        )
    }

    private static func wholeNumberProblem(text: String, message: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return wholeNumber(from: text) == nil ? message : nil
    }

    private static func wholeNumber(from text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let value = Int(trimmed), value > 0 else { return nil }
        return value
    }

    private var goalWeightProblem: String? {
        guard let goal, goal.direction != 0,
              let height = heightCm, (100...250).contains(height) else { return nil }
        let minimum = Self.minimumHealthyKg(heightCm: height)

        if goal == .loseFat, let weight = weightKg, (20...400).contains(weight), weight < minimum {
            return String(localized: "Your current weight is already in a healthy range for your height, so losing fat isn't a safe goal here. Maintain may suit you better.")
        }
        guard let target = targetWeightKg, (20...400).contains(target) else { return nil }
        if target < minimum {
            return String(localized: "That goal weight is below a healthy range for your height. Choose a higher weight, or pick Maintain if you want to hold steady.")
        }
        if let weight = weightKg, (20...400).contains(weight) {
            if goal.direction < 0, target >= weight {
                return String(localized: "For losing fat, your goal weight needs to be below your current weight.")
            }
            if goal.direction > 0, target <= weight {
                return String(localized: "For building up, your goal weight needs to be above your current weight.")
            }
        }
        return nil
    }

    // MARK: Profile

    /// Builds the profile once every required answer is present.
    func makeProfile(startDate: Date) -> UserProfile? {
        guard let goal, let sex, let birthDate, let heightCm, let weightKg else { return nil }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let bodyFat = bodyFatPercent
        var limits = doctorLimits
        limits.minCalories = Self.wholeNumber(from: doctorMinCaloriesText)
        limits.maxCalories = Self.wholeNumber(from: doctorMaxCaloriesText)
        limits.sodiumLimitMg = Self.wholeNumber(from: doctorSodiumText)
        limits.maxSessionMinutes = Self.wholeNumber(from: doctorMaxSessionText)
        limits.notes = doctorLimits.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        return UserProfile(
            name: trimmedName,
            sex: sex,
            birthDate: birthDate,
            heightCm: heightCm,
            startWeightKg: weightKg,
            bodyFatPercent: bodyFat,
            bodyFatSource: bodyFat == nil ? nil : (bodyFatSource ?? .selfEstimate),
            lifestyle: lifestyle,
            experience: experience,
            goal: goal,
            pace: pace,
            targetWeightKg: goal.direction == 0 ? nil : targetWeightKg,
            eventDate: nil,
            trainingDaysPerWeek: trainingDaysPerWeek,
            sessionMinutes: sessionMinutes,
            equipment: equipment,
            injuries: injuries,
            doctorLimits: limits,
            dietTags: dietTags,
            allergens: allergens,
            likedFoods: likedFoods,
            proteinPerKg: nil,
            unitSystem: unitSystem,
            startDate: startDate
        )
    }

    // MARK: Helpers

    private static func number(from text: String) -> Double? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }

    static func text(for value: Double) -> String {
        let rounded = UnitConverter.roundHalfUp(value, decimals: 1)
        if rounded == rounded.rounded() {
            return String(Int(rounded))
        }
        return String(format: "%.1f", rounded)
    }

    static func text(forKg value: Double) -> String {
        text(for: value)
    }
}
