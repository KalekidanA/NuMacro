// Sources/Features/Onboarding/OnboardingDraft.swift — answers collected during onboarding, kept as plain values.
import Foundation
import NuMacroKit

extension UnitSystem {
    /// Starting choice for a new user, from the phone's region.
    static func regionDefault(for locale: Locale = .current) -> UnitSystem {
        locale.measurementSystem == .us ? .imperial : .metric
    }
}

/// Everything the onboarding steps edit. Weight and height texts are in the chosen unit;
/// `weightKg`, `heightCm` and `targetWeightKg` are always metric.
struct OnboardingDraft: Equatable, Codable {
    var name = ""
    var goal: Goal?
    var pace: Pace = .standard
    var targetWeightText = ""
    /// Optional event on top of the normal goal (wedding, trip).
    var hasEvent = false
    var eventName = ""
    var eventDate: Date = OnboardingDraft.defaultEventDate()

    var sex: Sex?
    var birthDate: Date?
    /// Height in cm, used with metric units.
    var heightText = ""
    /// Height in feet and whole inches, used with imperial units.
    var heightFeetText = ""
    var heightInchesText = ""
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
    /// Change it with `setUnitSystem`, which also converts numbers already typed.
    var unitSystem: UnitSystem = .regionDefault()

    /// The exact metric value behind a text the app wrote itself. It applies only while the text is unchanged,
    /// so switching units back and forth never drifts (165 lb stays 165 lb, not 164.9).
    struct ExactValue: Equatable, Codable {
        let text: String
        let metric: Double
    }

    private(set) var exactTargetWeight: ExactValue?
    private(set) var exactWeight: ExactValue?
    private(set) var exactHeight: ExactValue?

    /// About 30 years ago, used when the user starts entering a birth date by hand.
    var defaultBirthDate: Date {
        Calendar.current.date(byAdding: .year, value: -30, to: .now) ?? .now
    }

    /// Eight weeks ahead, a calm default when the user turns on an event date.
    static func defaultEventDate(now: Date = .now, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: 56, to: now) ?? now.addingTimeInterval(56 * 86_400)
    }

    /// The event date saved with the profile, or nil when no event is set.
    var eventDateValue: Date? {
        hasEvent ? eventDate : nil
    }

    /// The event name saved with the profile, or nil when blank.
    var eventNameValue: String? {
        let trimmed = eventName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Shown when the event date is outside the allowed 14 to 365 days from `today`.
    func eventProblem(today: Date = .now, calendar: Calendar = .current) -> String? {
        guard hasEvent else { return nil }
        return EventPlan.isAllowedDate(eventDate: eventDate, today: today, calendar: calendar)
            ? nil
            : EventText.dateProblem
    }

    // MARK: Parsed values

    var heightCm: Double? {
        if let exactHeight, exactHeight.text == shownHeightText { return exactHeight.metric }
        switch unitSystem {
        case .metric:
            return Self.number(from: heightText)
        case .imperial:
            let inchesText = heightInchesText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let feet = Int(heightFeetText.trimmingCharacters(in: .whitespacesAndNewlines)),
                  let inches = inchesText.isEmpty ? 0 : Int(inchesText),
                  feet >= 0, (0..<12).contains(inches) else { return nil }
            return UnitConverter.cm(feet: feet, inches: Double(inches))
        }
    }

    var weightKg: Double? {
        if let exactWeight, exactWeight.text == weightText { return exactWeight.metric }
        return Self.weightKg(from: weightText, in: unitSystem)
    }

    var bodyFatPercent: Double? { Self.number(from: bodyFatText) }

    var targetWeightKg: Double? {
        if let exactTargetWeight, exactTargetWeight.text == targetWeightText { return exactTargetWeight.metric }
        return Self.weightKg(from: targetWeightText, in: unitSystem)
    }

    private var isHeightBlank: Bool {
        let typed = unitSystem == .metric ? heightText : heightFeetText + heightInchesText
        return typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The height as typed, in one string, to compare with `exactHeight`.
    private var shownHeightText: String {
        unitSystem == .metric ? heightText : "\(heightFeetText)|\(heightInchesText)"
    }

    var isLoseFatBlocked: Bool {
        guard goal == .loseFat, let height = heightCm, (100...250).contains(height),
              let weight = weightKg, (20...400).contains(weight) else { return false }
        return weight < Self.minimumHealthyKg(heightCm: height)
    }

    // MARK: Edits

    /// Switches units and converts every number already typed.
    mutating func setUnitSystem(_ units: UnitSystem) {
        guard units != unitSystem else { return }
        let target = targetWeightKg
        let weight = weightKg
        let height = heightCm
        unitSystem = units
        exactTargetWeight = nil
        exactWeight = nil
        if let target { setTargetWeight(kg: target) }
        if let weight { setWeight(kg: weight) }
        setHeight(cm: height)
    }

    private mutating func setTargetWeight(kg: Double) {
        targetWeightText = Self.text(forKg: kg, in: unitSystem)
        exactTargetWeight = ExactValue(text: targetWeightText, metric: kg)
    }

    private mutating func setWeight(kg: Double) {
        weightText = Self.text(forKg: kg, in: unitSystem)
        exactWeight = ExactValue(text: weightText, metric: kg)
    }

    /// Fills the height fields of the chosen unit and clears the other ones.
    private mutating func setHeight(cm: Double?) {
        heightText = ""
        heightFeetText = ""
        heightInchesText = ""
        exactHeight = nil
        guard let cm, (0...1_000).contains(cm) else { return }
        switch unitSystem {
        case .metric:
            heightText = Self.text(for: cm)
        case .imperial:
            let height = UnitConverter.cmToFeetAndWholeInches(cm)
            heightFeetText = String(height.feet)
            heightInchesText = String(height.inches)
        }
        exactHeight = ExactValue(text: shownHeightText, metric: cm)
    }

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
            setHeight(cm: value)
            filled += 1
        }
        if weightKg == nil, let value = snapshot.weightKg, (20...400).contains(value) {
            setWeight(kg: value)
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
        GoalReached.minimumHealthyKg(heightCm: heightCm)
    }

    /// What stops the user moving on from `step`, or nil when the step is ready.
    func problem(for step: OnboardingStep, today: Date = .now, calendar: Calendar = .current) -> String? {
        switch step {
        case .goal:
            if goal == nil {
                return String(localized: "Choose a goal to continue.")
            }
            if !targetWeightText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guard let target = targetWeightKg, (20...400).contains(target) else {
                    return Self.goalWeightEntryProblem(in: unitSystem)
                }
            }
            return goalWeightProblem ?? eventProblem(today: today, calendar: calendar)
        case .aboutYou:
            if !isHeightBlank {
                guard let height = heightCm, (100...250).contains(height) else {
                    return unitSystem == .metric
                        ? String(localized: "Enter your height in cm, for example 175.")
                        : String(localized: "Enter your height in feet and inches, for example 5 ft 9 in.")
                }
            }
            if !weightText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guard let weight = weightKg, (20...400).contains(weight) else {
                    return unitSystem == .metric
                        ? String(localized: "Enter your weight in kg, for example 75.5.")
                        : String(localized: "Enter your weight in lb, for example 165.")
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

    /// Shown when a typed goal weight can't be used, in onboarding and in Settings.
    static func goalWeightEntryProblem(in units: UnitSystem) -> String {
        units == .metric
            ? String(localized: "Enter your goal weight in kg, for example 75, or leave it blank.")
            : String(localized: "Enter your goal weight in lb, for example 165, or leave it blank.")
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
        return mappedProfile(
            startDate: startDate,
            startWeightKg: weightKg,
            eventDate: eventDateValue,
            eventName: eventNameValue,
            proteinPerKg: nil,
            goal: goal,
            sex: sex,
            birthDate: birthDate,
            heightCm: heightCm
        )
    }

    /// The profile with every answer from the draft, keeping the plan's start date and weight,
    /// the event date, the protein target and a kept-going choice from `profile`. Nil when a required answer is missing.
    func applying(to profile: UserProfile) -> UserProfile? {
        guard let goal, let sex, let birthDate, let heightCm, weightKg != nil else { return nil }
        var edited = mappedProfile(
            startDate: profile.startDate,
            startWeightKg: profile.startWeightKg,
            eventDate: eventDateValue,
            eventName: eventNameValue,
            proteinPerKg: profile.proteinPerKg,
            goal: goal,
            sex: sex,
            birthDate: birthDate,
            heightCm: heightCm
        )
        edited.keptGoingPastKg = profile.keptGoingPastKg
        return edited
    }

    /// The shared mapping from draft answers to a profile. Used by onboarding and Settings edits.
    private func mappedProfile(
        startDate: Date,
        startWeightKg: Double,
        eventDate: Date?,
        eventName: String?,
        proteinPerKg: Double?,
        goal: Goal,
        sex: Sex,
        birthDate: Date,
        heightCm: Double
    ) -> UserProfile {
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
            startWeightKg: startWeightKg,
            bodyFatPercent: bodyFat,
            bodyFatSource: bodyFat == nil ? nil : (bodyFatSource ?? .selfEstimate),
            lifestyle: lifestyle,
            experience: experience,
            goal: goal,
            pace: pace,
            targetWeightKg: goal.direction == 0 ? nil : targetWeightKg,
            eventDate: eventDate,
            eventName: eventName,
            trainingDaysPerWeek: trainingDaysPerWeek,
            sessionMinutes: sessionMinutes,
            equipment: equipment,
            injuries: injuries,
            doctorLimits: limits,
            dietTags: dietTags,
            allergens: allergens,
            likedFoods: likedFoods,
            proteinPerKg: proteinPerKg,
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
            return String(format: "%.0f", rounded)
        }
        return String(format: "%.1f", rounded)
    }

    /// Field text for a stored weight, in the chosen unit with at most one decimal.
    static func text(forKg value: Double, in units: UnitSystem) -> String {
        text(for: UnitConverter.displayWeight(kg: value, in: units))
    }

    /// Reads a weight typed in the chosen unit, in kg.
    static func weightKg(from text: String, in units: UnitSystem) -> Double? {
        number(from: text).map { UnitConverter.kg(fromDisplay: $0, in: units) }
    }
}

extension OnboardingDraft {
    /// Fills every answer from a saved profile, with numbers shown in the profile's units.
    /// Pass `weightKg` (the current weight) when editing the goal, so a goal weight is checked against today
    /// and not against the start of the plan. It is never saved.
    init(profile: UserProfile, weightKg: Double? = nil) {
        self.init(unitSystem: profile.unitSystem)
        name = profile.name
        goal = profile.goal
        pace = profile.pace
        if profile.goal.direction != 0, let target = profile.targetWeightKg {
            targetWeightText = Self.text(forKg: target, in: profile.unitSystem)
            exactTargetWeight = ExactValue(text: targetWeightText, metric: target)
        }
        if let event = profile.eventDate {
            hasEvent = true
            eventDate = event
        }
        eventName = profile.eventName ?? ""
        sex = profile.sex
        birthDate = profile.birthDate
        setHeight(cm: profile.heightCm)
        setWeight(kg: weightKg ?? profile.startWeightKg)
        if let bodyFat = profile.bodyFatPercent {
            bodyFatText = Self.text(for: bodyFat)
            bodyFatSource = profile.bodyFatSource ?? .selfEstimate
        }
        lifestyle = profile.lifestyle
        experience = profile.experience
        trainingDaysPerWeek = profile.trainingDaysPerWeek
        sessionMinutes = profile.sessionMinutes
        equipment = profile.equipment
        injuries = profile.injuries
        doctorLimits = profile.doctorLimits
        doctorMaxCaloriesText = profile.doctorLimits.maxCalories.map(String.init) ?? ""
        doctorMinCaloriesText = profile.doctorLimits.minCalories.map(String.init) ?? ""
        doctorSodiumText = profile.doctorLimits.sodiumLimitMg.map(String.init) ?? ""
        doctorMaxSessionText = profile.doctorLimits.maxSessionMinutes.map(String.init) ?? ""
        dietTags = profile.dietTags
        allergens = profile.allergens
        likedFoods = profile.likedFoods
        isAdult = true
    }
}
