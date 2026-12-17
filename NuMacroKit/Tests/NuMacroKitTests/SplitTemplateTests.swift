// NuMacroKit/Tests/NuMacroKitTests/SplitTemplateTests.swift — the split for each week, and the day templates.
import Foundation
import Testing
@testable import NuMacroKit

struct SplitTemplateTests {
    private func choose(_ days: Int, _ experience: Experience = .returning, _ goal: Goal = .buildMuscle) -> SplitTemplate {
        SplitTemplate.choose(goal: goal, experience: experience, days: days)
    }

    @Test func everyChoiceGivesTheRightNumberOfDays() {
        for goal in Goal.allCases {
            for experience in Experience.allCases {
                for days in 1...7 {
                    #expect(choose(days, experience, goal).days.count == min(days, 6))
                }
            }
        }
        #expect(choose(0).days == [.fullBodyA])
    }

    @Test func splitsFollowTheTable() {
        #expect(choose(2).days == [.fullBodyA, .fullBodyB])
        #expect(choose(3).days == [.fullBodyA, .fullBodyB, .fullBodyC])
        #expect(choose(3, .experienced).days == [.push, .pull, .legs])
        #expect(choose(3, .experienced, .strength).split == .fullBody)
        #expect(choose(4) == SplitTemplate(split: .upperLower, days: [.upperA, .lowerA, .upperB, .lowerB]))
        #expect(choose(5).days == [.push, .pull, .legs, .upperA, .lowerA])
        #expect(choose(5, .beginner).days == [.fullBodyA, .upperA, .lowerA, .upperB, .lowerB])
        #expect(choose(6).days == [.push, .pull, .legs, .push, .pull, .legs])
        #expect(choose(7) == choose(6))
    }

    @Test func everyDayHasEightSlots() {
        for kind in DayKind.allCases {
            #expect(kind.slots.count == 8)
        }
        #expect(Array(DayKind.fullBodyA.slots.prefix(3)) == [.squat, .horizontalPush, .horizontalPull])
    }

    @Test func everyPatternIsUsedAndHasAFallback() {
        #expect(Set(DayKind.allCases.flatMap(\.slots)) == Set(MovementPattern.allCases))
        for pattern in MovementPattern.allCases {
            #expect(!pattern.fallbackMuscles.isEmpty)
        }
    }

    @Test func programSurvivesSaving() throws {
        let reps = Prescription(sets: 3, minReps: 20, maxReps: 60, targetRIR: nil, restSeconds: 60)
        let day = ProgramDay(index: 0, kind: .push, exercises: [PlannedExercise(exerciseID: "forearm-plank", prescription: reps)])
        let program = Program(split: .pushPullLegs, days: [day])
        #expect(try JSONDecoder().decode(Program.self, from: JSONEncoder().encode(program)) == program)
    }
}
