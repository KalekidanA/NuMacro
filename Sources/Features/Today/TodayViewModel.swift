// Sources/Features/Today/TodayViewModel.swift — Today screen logic: day count, targets, coach note, weigh-in entry and the weekly check.
import Foundation
import NuMacroKit
import Observation
import OSLog

@MainActor
@Observable
final class TodayViewModel {
    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let logger = Logger(subsystem: "com.upbeamtech.numacro", category: "today")

    /// Weight typed on the log-weight sheet, in kg.
    var weightInput = ""
    private(set) var isSaving = false
    var errorMessage: String?
    var healthErrorMessage: String?

    init(
        model: AppModel,
        now: @escaping () -> Date = { .now },
        calendar: Calendar = .current
    ) {
        self.model = model
        self.now = now
        self.calendar = calendar
    }

    // MARK: Hero

    var goalTitle: String {
        model.profile?.goal.title ?? String(localized: "Today")
    }

    var goalDetail: String {
        model.profile?.goal.detail ?? String(localized: "Your plan starts here.")
    }

    var dayNumber: Int {
        guard let profile = model.profile else { return 1 }
        return Self.dayNumber(startDate: profile.startDate, today: now(), calendar: calendar)
    }

    /// Whole plan days, starting at 1 on the start date.
    static func dayNumber(startDate: Date, today: Date, calendar: Calendar) -> Int {
        let start = calendar.startOfDay(for: startDate)
        let day = calendar.startOfDay(for: today)
        let days = calendar.dateComponents([.day], from: start, to: day).day ?? 0
        return max(1, days + 1)
    }

    // MARK: Targets and weight

    var calorieText: String {
        model.targets(on: now())?.calories.formatted() ?? "—"
    }

    var proteinText: String {
        guard let targets = model.targets(on: now()) else { return "—" }
        return "\(targets.proteinGrams)"
    }

    var trendWeightText: String {
        guard let kg = model.currentWeightKg else { return "—" }
        return kg.formatted(.number.precision(.fractionLength(1)))
    }

    var trendWeightUnit: String? {
        model.currentWeightKg == nil ? nil : String(localized: "kg")
    }

    var hasWeighedInToday: Bool {
        let today = now()
        return model.samples.contains { calendar.isDate($0.date, inSameDayAs: today) }
    }

    var trendCaption: String {
        if hasWeighedInToday {
            return String(localized: "Weighed in today.")
        }
        guard let latest = model.samples.last else {
            return String(localized: "Your starting weight.")
        }
        return String(localized: "Last weigh-in \(latest.date.formatted(date: .abbreviated, time: .omitted))")
    }

    var entryCaption: String {
        model.currentWeightKg == nil
            ? String(localized: "Enter today's weight in kg.")
            : String(localized: "Pre-filled with your trend weight. Change it to today's reading.")
    }

    // MARK: Coach note

    var coachNote: String {
        guard let adjustment = model.latestAdjustment else {
            return Self.startingCoachNote
        }
        return Self.coachNote(for: adjustment.reason)
    }

    static let startingCoachNote = String(
        localized: "Log your weight most days. After your first full week, your plan adapts to your results."
    )

    /// One calm line for the newest weekly check reason.
    static func coachNote(for reason: AdjusterReason) -> String {
        switch reason {
        case .alreadyAdjusted:
            String(localized: "This week's check is done. Your target is set.")
        case .needMoreWeighIns:
            String(localized: "A few more weigh-ins this week will let the plan check your pace.")
        case .eatThePlanFirst:
            String(localized: "Your target stays the same this week. Hitting it most days lets the plan adjust.")
        case .movingWrongWay:
            String(localized: "Your weight moved away from your goal this week, so your target was nudged back toward it.")
        case .progressingSlowly:
            String(localized: "Your weight is moving slower than planned, so your target moved a step toward your goal.")
        case .progressingQuickly:
            String(localized: "You're moving faster than planned, so your target eased off a little to keep it steady.")
        case .maintainCorrection:
            String(localized: "Your weight drifted a little, so your target shifted to steady it.")
        case .onTrack:
            String(localized: "Your weight is on track for your goal. Your target stays the same.")
        case .noRateData:
            String(localized: "Keep logging weigh-ins. The plan needs a few more days of data to check your pace.")
        case .invalidTarget:
            String(localized: "Your target already fits your limits. It stays the same this week.")
        case .missingBodyWeight:
            String(localized: "Log a weigh-in so the plan can check your progress.")
        case .atSafeLimit:
            String(localized: "Calories are already at a safe limit. Your target stays the same this week.")
        }
    }

    // MARK: Weigh-in

    /// Resets the sheet and pre-fills the field with the current trend weight.
    func prepareEntry() {
        errorMessage = nil
        weightInput = Self.entryText(forKg: model.currentWeightKg)
    }

    /// Saves the typed weigh-in, then runs the weekly check. Returns true when saved.
    func logWeight() async -> Bool {
        let cleaned = weightInput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let kg = Double(cleaned), kg.isFinite, (20...400).contains(kg) else {
            errorMessage = String(localized: "Enter your weight in kg between 20 and 400, for example 75.5.")
            return false
        }
        guard !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }

        let date = now()
        do {
            try await model.logWeight(kg: kg, date: date)
        } catch {
            errorMessage = String(localized: "We couldn't save your weigh-in. Please try again.")
            return false
        }
        runWeeklyCheck(today: date)
        errorMessage = nil
        return true
    }

    /// Runs the weekly check through the Kit entry point. Safe to call often.
    func runWeeklyCheck(today: Date? = nil) {
        do {
            try model.runWeeklyCheck(today: today ?? now())
        } catch {
            logger.error("Weekly check failed: \(error.localizedDescription)")
        }
    }

    // MARK: Apple Health

    func connectHealth() async {
        healthErrorMessage = nil
        do {
            try await model.connectHealth()
        } catch {
            healthErrorMessage = String(localized: "Couldn't connect Apple Health. Please try again.")
            logger.error("Apple Health connection failed: \(error.localizedDescription)")
        }
    }

    // MARK: Helpers

    /// Field text for a weight in kg, at most one decimal.
    static func entryText(forKg kg: Double?) -> String {
        guard let kg else { return "" }
        let rounded = UnitConverter.roundHalfUp(kg, decimals: 1)
        if rounded == rounded.rounded() {
            return String(Int(rounded))
        }
        return String(format: "%.1f", rounded)
    }
}
