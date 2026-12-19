// Tests/WeeklyCheckInTextTests.swift — check-in title, reason sentences, rows without data and calorie text.
import Foundation
import NuMacroKit
import Testing
@testable import NuMacro

struct WeeklyCheckInTextTests {
    // MARK: Title

    @Test func titleNamesTheWeek() {
        #expect(WeeklyCheckInText.title(weekNumber: 1) == "Week 1")
        #expect(WeeklyCheckInText.title(weekNumber: 12) == "Week 12")
        #expect(WeeklyCheckInText.title(weekNumber: 0) == "Week 1")
    }

    // MARK: Reason sentences

    @Test func everyReasonHasOneCalmSentence() {
        for reason in AdjusterReason.allCases {
            let sentence = WeeklyCheckInText.reasonSentence(for: reason)
            #expect(!sentence.isEmpty)
            #expect(sentence.hasSuffix("."), "Reason \(reason) should end with a period.")
            #expect(!sentence.contains("—"), "Reason \(reason) has an em-dash.")
            #expect(!sentence.lowercased().contains("missed"), "Reason \(reason) mentions missed days.")
            #expect(sentence.filter { $0 == "." }.count == 1, "Reason \(reason) should be one sentence.")
        }
    }

    @Test func onTrackTalksAboutTheEstimateNotTheWeight() {
        let sentence = WeeklyCheckInText.reasonSentence(for: .onTrack)
        #expect(!sentence.lowercased().contains("on track"))
        #expect(sentence.lowercased().contains("estimate"))
    }

    @Test func foodLoggingNoteOnlyUnderFiveDays() {
        let note = "Log food on 5 or more days and your calories adapt to what you really eat."
        for days in 0...4 {
            #expect(WeeklyCheckInText.foodLoggingNote(daysLogged: days) == note)
        }
        for days in 5...7 {
            #expect(WeeklyCheckInText.foodLoggingNote(daysLogged: days) == nil)
        }
        #expect(!note.contains("—"))
        #expect(!note.lowercased().contains("missed"))
    }

    // MARK: Rows

    @Test func rowsWithoutDataAreLeftOut() {
        let empty = WeeklyCheckInText.doneRows(
            workoutsDone: 0, workoutsPlanned: 0,
            daysLogged: 0, daysNearCalories: 0, daysProteinMet: 0,
            kgPerWeek: nil, units: .metric
        )
        #expect(empty.isEmpty)

        let workoutsOnly = WeeklyCheckInText.doneRows(
            workoutsDone: 0, workoutsPlanned: 4,
            daysLogged: 0, daysNearCalories: 0, daysProteinMet: 0,
            kgPerWeek: nil, units: .metric
        )
        #expect(workoutsOnly.map(\.label) == ["Workouts"])
        #expect(workoutsOnly.first?.value == "0 of 4")
    }

    @Test func rowsShowTheWeekInTheUsersUnits() {
        let metric = WeeklyCheckInText.doneRows(
            workoutsDone: 3, workoutsPlanned: 4,
            daysLogged: 6, daysNearCalories: 5, daysProteinMet: 4,
            kgPerWeek: -0.4, units: .metric
        )
        #expect(metric.map(\.label) == ["Workouts", "Days near calories", "Protein target hit", "Weight change"])
        #expect(metric.map(\.value) == ["3 of 4", "5 of 6 logged days", "4 of 6 logged days", "-0.4 kg"])

        let imperial = WeeklyCheckInText.doneRows(
            workoutsDone: 2, workoutsPlanned: 3,
            daysLogged: 7, daysNearCalories: 7, daysProteinMet: 5,
            kgPerWeek: 0.4, units: .imperial
        )
        #expect(imperial.last?.value == "+0.9 lb")

        #expect(WeeklyCheckInText.weightChangeText(-0.04, units: .metric) == "No change")
        #expect(WeeklyCheckInText.weightChangeText(0, units: .imperial) == "No change")
    }

    // MARK: Calories

    @Test func calorieText() {
        #expect(WeeklyCheckInText.calorieValue(2200) == "\(2200.formatted()) kcal")
        #expect(
            WeeklyCheckInText.calorieChangeText(before: 2200, now: 2300)
                == "\(2200.formatted()) → \(2300.formatted()) kcal"
        )
        #expect(!WeeklyCheckInText.calorieChangeText(before: 2200, now: 2200).contains("—"))
    }

    @Test func changeHeadlineNamesTheChange() {
        #expect(WeeklyCheckInText.changeHeadline(before: 2200, now: 2300) == "Your calories went up by 100 kcal.")
        #expect(WeeklyCheckInText.changeHeadline(before: 2200, now: 2100) == "Your calories came down by 100 kcal.")
        #expect(WeeklyCheckInText.changeHeadline(before: 2200, now: 2200) == "Your calories stay the same.")
        for (before, now) in [(2200, 2300), (2300, 2200), (2200, 2200)] {
            let text = WeeklyCheckInText.changeHeadline(before: before, now: now)
            #expect(!text.contains("—"))
            #expect(text.hasSuffix("."))
        }
    }
}
