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

    /// Weight typed on the log-weight sheet, in the chosen unit.
    var weightInput = ""
    private(set) var isSaving = false
    var errorMessage: String?
    var healthErrorMessage: String?
    private(set) var goalErrorMessage: String?

    private struct TotalsKey: Equatable {
        let data: Int
        let food: Int
        let day: Date
    }

    private var cachedTotals: (key: TotalsKey, value: TodayDayTotals)?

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

    /// How weights are shown and typed. Storage stays in kg.
    var units: UnitSystem {
        model.profile?.unitSystem ?? .regionDefault()
    }

    var trendWeightText: String {
        guard let kg = model.currentWeightKg else { return "—" }
        return UnitConverter.displayWeight(kg: kg, in: units).formatted(.number.precision(.fractionLength(1)))
    }

    var trendWeightUnit: String? {
        model.currentWeightKg == nil ? nil : units.weightUnit
    }

    // MARK: Food

    /// Today's target and what is left, worked out once per render from one food sum.
    func dayTotals() -> TodayDayTotals {
        let today = now()
        let key = TotalsKey(
            data: model.dataRevision, food: model.foodCacheRevision, day: calendar.startOfDay(for: today)
        )
        if let cachedTotals, cachedTotals.key == key { return cachedTotals.value }
        let target = model.dayTarget(on: today, now: today)
        let totals = model.foodTotals(on: today)
        let value = TodayDayTotals(
            target: target,
            caloriesLeft: target.map { $0.calories - Int(totals.kcal.rounded()) },
            proteinLeft: target.map { $0.proteinGrams - Int(totals.protein.rounded()) }
        )
        cachedTotals = (key, value)
        return value
    }

    /// Calories left today, negative when over.
    var caloriesLeft: Int? {
        dayTotals().caloriesLeft
    }

    /// Protein grams left today, negative when over.
    var proteinLeft: Int? {
        dayTotals().proteinLeft
    }

    var calorieTileLabel: String {
        (caloriesLeft ?? 0) >= 0 ? String(localized: "Calories left") : String(localized: "Calories over")
    }

    var proteinTileLabel: String {
        (proteinLeft ?? 0) >= 0 ? String(localized: "Protein left") : String(localized: "Protein over")
    }

    var calorieTileValue: String {
        guard let left = caloriesLeft else { return "—" }
        return abs(left).formatted()
    }

    var proteinTileValue: String {
        guard let left = proteinLeft else { return "—" }
        return abs(left).formatted()
    }

    var calorieTargetCaption: String {
        guard let target = dayTotals().target?.calories else { return "" }
        return String(localized: "of \(target.formatted()) kcal per day")
    }

    var proteinTargetCaption: String {
        guard let target = dayTotals().target?.proteinGrams else { return "" }
        return String(localized: "of \(target.formatted()) g per day")
    }

    var hasWeighedInToday: Bool {
        let today = now()
        return model.samples.contains { calendar.isDate($0.date, inSameDayAs: today) }
    }

    /// True once a workout was finished today, so Start workout turns into a quiet completion row.
    var hasFinishedWorkoutToday: Bool {
        let today = now()
        return model.workouts.contains { workout in
            guard let finishedAt = workout.finishedAt else { return false }
            return calendar.isDate(finishedAt, inSameDayAs: today)
        }
    }

    /// Start workout is the primary action after today's weigh-in, unless a workout is already done
    /// today or a goal card is taking the primary slot.
    var showsStartWorkout: Bool {
        hasWeighedInToday && !hasFinishedWorkoutToday && !showsGoalStyleCard
    }

    /// After the weigh-in and a finished workout, Log food takes the primary slot. Before that it is a quiet row.
    var showsLogFoodPrimary: Bool {
        hasWeighedInToday && hasFinishedWorkoutToday && !showsGoalStyleCard
    }

    /// True when the goal-reached card or the event-day card owns the primary slot.
    var showsGoalStyleCard: Bool {
        goalReached != nil || showsEventEnd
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
            ? String(localized: "Enter today's weight in \(units.weightUnit).")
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
            String(localized: "Your results match the plan's estimate. Your target stays the same.")
        case .noRateData:
            String(localized: "Keep logging weigh-ins. The plan needs a few more days of data to check your pace.")
        case .invalidTarget:
            String(localized: "Your target already fits your limits. It stays the same this week.")
        case .missingBodyWeight:
            String(localized: "Log a weigh-in so the plan can check your progress.")
        case .atSafeLimit:
            String(localized: "Calories are already at a safe limit. Your target stays the same this week.")
        case .expenditureHigher:
            String(localized: "Your food log and weight show you burn more than estimated, so your target went up to match.")
        case .expenditureLower:
            String(localized: "Your food log and weight show you burn less than estimated, so your target came down to match.")
        }
    }

    // MARK: Goal reached

    var goalReached: GoalReached? { model.goalReached(on: now()) }

    /// True when losing stopped at the lowest healthy weight instead of at a goal weight.
    var hasNoGoalWeight: Bool { model.profile?.targetWeightKg == nil }

    /// What happened, in the user's own numbers.
    func goalReachedText(_ reached: GoalReached) -> String {
        let trend = units.weightText(kg: reached.trendKg)
        let goal = units.weightText(kg: reached.goalKg, trimmed: true)
        let base = hasNoGoalWeight
            ? String(localized: "Your trend weight is \(trend). That's the low end of a healthy range for your height, so this is where losing stops.")
            : String(localized: "Your trend weight is \(trend). Your goal was \(goal).")
        guard let profile = model.profile,
              reached.changeKg * Double(profile.goal.direction) >= 0.1 else { return base }
        let change = units.weightText(kg: abs(reached.changeKg), trimmed: true)
        let start = profile.startDate.formatted(date: .abbreviated, time: .omitted)
        let detail = reached.changeKg < 0
            ? String(localized: "You're \(change) down since \(start).")
            : String(localized: "You're \(change) up since \(start).")
        return "\(base) \(detail)"
    }

    /// What the one-tap switch does.
    var maintainText: String {
        guard let calories = model.maintainTargets(on: now())?.calories.formatted() else {
            return String(localized: "Maintain holds this weight and starts a new plan from today.")
        }
        return String(localized: "Maintain holds this weight at about \(calories) kcal a day and starts a new plan from today.")
    }

    func switchToMaintain() {
        saveGoalChoice { try model.switchToMaintain(now: now()) }
    }

    func keepGoing() {
        saveGoalChoice { try model.keepGoingPastGoal(now: now()) }
    }

    @ObservationIgnored private var isSavingGoalChoice = false

    private func saveGoalChoice(_ save: () throws -> Void) {
        guard !isSavingGoalChoice else { return }
        isSavingGoalChoice = true
        defer { isSavingGoalChoice = false }
        goalErrorMessage = nil
        do {
            try save()
        } catch {
            goalErrorMessage = String(localized: "We couldn't save your choice. Please try again.")
            logger.error("Goal choice not saved: \(error.localizedDescription)")
        }
    }

    // MARK: Event

    /// The event date lined up with the plan, or nil without an event.
    var eventPlan: EventPlan? {
        guard let profile = model.profile, let weight = model.currentWeightKg else { return nil }
        return EventPlan.make(profile: profile, currentWeightKg: weight, today: now(), calendar: calendar)
    }

    /// True while the event is today or ahead, so the countdown row shows.
    var showsEventCountdown: Bool {
        guard let plan = eventPlan else { return false }
        return plan.daysLeft >= 0
    }

    /// True after the event day, for the plan that was running when the date arrived.
    /// Maintain, a new goal or Keep going closes the card.
    var showsEventEnd: Bool {
        guard let profile = model.profile, let event = profile.eventDate,
              let plan = eventPlan, plan.daysLeft < 0 else { return false }
        let start = calendar.startOfDay(for: profile.startDate)
        let eventDay = calendar.startOfDay(for: event)
        // A new goal or Maintain restarts the plan after the event, so the card is done.
        guard start <= eventDay else { return false }
        if profile.goal == .maintain { return false }
        if let target = profile.targetWeightKg, profile.keptGoingPastKg == target { return false }
        return true
    }

    /// The event plan when the goal weight can't be reached by the date at the plan's pace.
    var needsMoreTimePlan: EventPlan? {
        guard let plan = eventPlan, plan.daysLeft >= 0,
              case .needsMoreTime = plan.status else { return nil }
        return plan
    }

    /// Changes when the event, goal weight or goal changes, so "Keep the plan" applies to that plan only.
    var eventCardKey: String {
        guard let profile = model.profile, let event = profile.eventDate else { return "" }
        let day = Int(calendar.startOfDay(for: event).timeIntervalSince1970)
        let grams = Int(((profile.targetWeightKg ?? 0) * 100).rounded())
        return "\(day)|\(grams)|\(profile.goal.rawValue)"
    }

    func eventCountdownText(_ plan: EventPlan) -> String {
        EventText.countdown(daysLeft: plan.daysLeft, name: model.profile?.eventName)
    }

    func eventReachableText(_ plan: EventPlan) -> String {
        guard case .needsMoreTime(let reachable) = plan.status else { return "" }
        let goalKg = model.profile?.targetWeightKg ?? reachable
        return EventText.reachable(
            weightText: units.weightText(kg: reachable),
            goalText: units.weightText(kg: goalKg),
            date: model.profile?.eventDate ?? now()
        )
    }

    func eventPassedText() -> String {
        let trend = model.currentWeightKg.map { units.weightText(kg: $0) } ?? "—"
        return EventText.eventPassed(trendText: trend, name: model.profile?.eventName)
    }

    // MARK: Weigh-in

    /// Resets the sheet and pre-fills the field with the current trend weight.
    func prepareEntry() {
        errorMessage = nil
        weightInput = model.currentWeightKg.map { OnboardingDraft.text(forKg: $0, in: units) } ?? ""
    }

    /// Saves the typed weigh-in, then runs the weekly check. Returns true when saved.
    func logWeight() async -> Bool {
        guard let kg = OnboardingDraft.weightKg(from: weightInput, in: units), (20...400).contains(kg) else {
            errorMessage = units == .metric
                ? String(localized: "Enter your weight between 20 and 400 kg, for example 75.5.")
                : String(localized: "Enter your weight between 44 and 880 lb, for example 165.")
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

    // MARK: Snapshot

    /// Derived values Today shows, built in a task per data revision so body only reads them.
    /// Building it may save tip dates, so it never runs during a render.
    func makeSnapshot() -> TodaySnapshot {
        let today = now()
        return TodaySnapshot(
            nextWorkoutKind: model.nextWorkoutDay(on: today)?.kind,
            checkIn: model.weeklyCheckIn(on: today),
            tip: model.tip(on: today)
        )
    }
}

/// Today's calorie and protein target and what is left of each.
struct TodayDayTotals: Equatable {
    let target: DayTarget?
    let caloriesLeft: Int?
    let proteinLeft: Int?
}

/// Values Today shows from the model, computed once per data revision.
struct TodaySnapshot: Equatable {
    let nextWorkoutKind: DayKind?
    let checkIn: WeeklyCheckIn?
    let tip: Tip?
}
