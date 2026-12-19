// Sources/Features/CheckIn/WeeklyCheckInText.swift — user-facing text for the weekly check-in and the Progress row.
import Foundation
import NuMacroKit

enum WeeklyCheckInText {
    /// One line of what happened in the week, for example "Workouts" and "3 of 4".
    struct Row: Identifiable, Equatable {
        let label: String
        let value: String

        var id: String { label }
    }

    /// "Week 1", "Week 2".
    static func title(weekNumber: Int) -> String {
        String(localized: "Week \(max(weekNumber, 1))")
    }

    /// One calm sentence on why the calories changed or stayed the same.
    static func reasonSentence(for reason: AdjusterReason) -> String {
        switch reason {
        case .alreadyAdjusted:
            String(localized: "This week's check is already done, so your target stays the same.")
        case .needMoreWeighIns:
            String(localized: "Four or more weigh-ins a week let the plan check your pace, so your target stays the same for now.")
        case .eatThePlanFirst:
            String(localized: "Your target stays the same this week because hitting it most days lets the plan adjust.")
        case .movingWrongWay:
            String(localized: "Your weight moved away from your goal this week, so your calories were nudged back toward it.")
        case .progressingSlowly:
            String(localized: "Your weight is moving slower than planned, so your calories moved a step toward your goal.")
        case .progressingQuickly:
            String(localized: "You're moving faster than planned, so your calories eased off a little to keep it steady.")
        case .maintainCorrection:
            String(localized: "Your weight drifted a little, so your calories shifted to steady it.")
        case .onTrack:
            String(localized: "Your results fit the calorie estimate, so your target stays the same.")
        case .noRateData:
            String(localized: "Keep logging weigh-ins until the plan has a few more days of data to check your pace.")
        case .invalidTarget:
            String(localized: "Your target already fits your limits, so it stays the same.")
        case .missingBodyWeight:
            String(localized: "Log a weigh-in so the plan can check your progress.")
        case .atSafeLimit:
            String(localized: "Calories are already at a safe limit, so your target stays the same this week.")
        case .expenditureHigher:
            String(localized: "Your food log and weight show you burn more than estimated, so your calories went up to match.")
        case .expenditureLower:
            String(localized: "Your food log and weight show you burn less than estimated, so your calories came down to match.")
        }
    }

    /// Shown in the check-in while food was logged on fewer than 5 days.
    static let foodLoggingNoteText = String(
        localized: "Log food on 5 or more days and your calories adapt to what you really eat."
    )

    /// The food-logging note, or nil once food was logged on enough days.
    static func foodLoggingNote(daysLogged: Int) -> String? {
        daysLogged < 5 ? foodLoggingNoteText : nil
    }

    /// What was done in the week. A row without data is left out instead of showing 0.
    static func doneRows(for checkIn: WeeklyCheckIn, units: UnitSystem) -> [Row] {
        doneRows(
            workoutsDone: checkIn.workoutsDone,
            workoutsPlanned: checkIn.workoutsPlanned,
            daysLogged: checkIn.daysLogged,
            daysNearCalories: checkIn.daysNearCalories,
            daysProteinMet: checkIn.daysProteinMet,
            kgPerWeek: checkIn.kgPerWeek,
            units: units
        )
    }

    static func doneRows(
        workoutsDone: Int,
        workoutsPlanned: Int,
        daysLogged: Int,
        daysNearCalories: Int,
        daysProteinMet: Int,
        kgPerWeek: Double?,
        units: UnitSystem
    ) -> [Row] {
        var rows: [Row] = []
        if workoutsPlanned > 0 {
            rows.append(Row(
                label: String(localized: "Workouts"),
                value: String(localized: "\(workoutsDone) of \(workoutsPlanned)")
            ))
        }
        if daysLogged > 0 {
            rows.append(Row(
                label: String(localized: "Days near calories"),
                value: String(localized: "\(daysNearCalories) of \(daysLogged) logged days")
            ))
            rows.append(Row(
                label: String(localized: "Protein target hit"),
                value: String(localized: "\(daysProteinMet) of \(daysLogged) logged days")
            ))
        }
        if let kgPerWeek {
            rows.append(Row(
                label: String(localized: "Weight change"),
                value: weightChangeText(kgPerWeek, units: units)
            ))
        }
        return rows
    }

    /// A signed weekly weight change in the user's units, for example "-0.4 kg" or "+0.8 lb".
    static func weightChangeText(_ kgPerWeek: Double, units: UnitSystem) -> String {
        let value = UnitConverter.displayWeight(kg: abs(kgPerWeek), in: units)
        guard value >= 0.05 else { return String(localized: "No change") }
        let number = value.formatted(.number.precision(.fractionLength(1)))
        let sign = kgPerWeek > 0 ? "+" : "-"
        return "\(sign)\(number) \(units.weightUnit)"
    }

    /// Whole calories with grouping, for example "2,200 kcal".
    static func calorieValue(_ kcal: Int) -> String {
        String(localized: "\(kcal.formatted()) kcal")
    }

    /// One line on what happened to the calorie target, for example "Your calories went up by 100 kcal."
    static func changeHeadline(before: Int, now: Int) -> String {
        let change = now - before
        if change > 0 {
            return String(localized: "Your calories went up by \(change.formatted()) kcal.")
        }
        if change < 0 {
            return String(localized: "Your calories came down by \(abs(change).formatted()) kcal.")
        }
        return String(localized: "Your calories stay the same.")
    }

    /// The calorie target before and after the check, for example "2,200 → 2,300 kcal".
    static func calorieChangeText(before: Int, now: Int) -> String {
        String(localized: "\(before.formatted()) → \(now.formatted()) kcal")
    }
}
