// NuMacroKit/Tests/NuMacroKitTests/ProgramBuilderTests.swift — the program builder picks safe, varied exercises for every profile.
import Foundation
import Testing
@testable import NuMacroKit

struct ProgramBuilderTests {
    private func profile(
        goal: Goal = .buildMuscle,
        experience: Experience = .returning,
        days: Int = 4,
        minutes: Int = 60,
        equipment: Equipment = .fullGym,
        injuries: Set<Injury> = [],
        doctorLimits: DoctorLimits = .none,
        pace: Pace = .standard
    ) -> UserProfile {
        let start = Date(timeIntervalSince1970: 1_780_000_000)
        return UserProfile(
            sex: .male,
            birthDate: start.addingTimeInterval(-30 * 365.25 * 86_400),
            heightCm: 180,
            startWeightKg: 80,
            experience: experience,
            goal: goal,
            pace: pace,
            trainingDaysPerWeek: days,
            sessionMinutes: minutes,
            equipment: equipment,
            injuries: injuries,
            doctorLimits: doctorLimits,
            startDate: start
        )
    }

    private func exercisesByID(_ catalog: [Exercise]) -> [String: Exercise] {
        var result: [String: Exercise] = [:]
        for exercise in catalog where result[exercise.id] == nil {
            result[exercise.id] = exercise
        }
        return result
    }

    @Test func sameInputTwiceGivesTheSameProgram() throws {
        let catalog = try ExerciseCatalog.load()
        let person = profile()
        let first = ProgramBuilder.make(profile: person, catalog: catalog)
        let second = ProgramBuilder.make(profile: person, catalog: catalog)
        #expect(first == second)
        #expect(first.days.count == 4)
    }

    @Test func fourDaysBeginnerGivesUpperLower() throws {
        let catalog = try ExerciseCatalog.load()
        let program = ProgramBuilder.make(profile: profile(experience: .beginner, days: 4), catalog: catalog)
        #expect(program.split == .upperLower)
        #expect(program.days.map(\.kind) == [.upperA, .lowerA, .upperB, .lowerB])
        #expect(program.days.map(\.index) == [0, 1, 2, 3])
    }

    @Test func sessionLengthSetsTheExerciseCount() throws {
        let catalog = try ExerciseCatalog.load()
        let hour = ProgramBuilder.make(profile: profile(days: 1, minutes: 60), catalog: catalog)
        let half = ProgramBuilder.make(profile: profile(days: 1, minutes: 30), catalog: catalog)
        #expect(hour.days.first?.exercises.count == 6)
        #expect(half.days.first?.exercises.count == 3)
    }

    @Test func doctorSessionLimitWinsOverTheProfileLength() throws {
        let catalog = try ExerciseCatalog.load()
        let limits = DoctorLimits(maxSessionMinutes: 30)
        let program = ProgramBuilder.make(
            profile: profile(days: 1, minutes: 60, doctorLimits: limits),
            catalog: catalog
        )
        #expect(program.days.first?.exercises.count == 3)
    }

    @Test func filtersRespectInjuriesEquipmentAndDoctorLimits() throws {
        let catalog = try ExerciseCatalog.load()
        let byID = exercisesByID(catalog)

        let shoulderProgram = ProgramBuilder.make(
            profile: profile(injuries: [.shoulder]),
            catalog: catalog
        )
        for day in shoulderProgram.days {
            for planned in day.exercises {
                let exercise = try #require(byID[planned.exerciseID])
                #expect(!exercise.avoidFor.contains(.shoulder))
            }
        }

        let bodyweightProgram = ProgramBuilder.make(
            profile: profile(equipment: .bodyweight),
            catalog: catalog
        )
        for day in bodyweightProgram.days {
            for planned in day.exercises {
                let exercise = try #require(byID[planned.exerciseID])
                #expect(exercise.equipment.contains(.bodyweight))
            }
        }

        let noHeavy = ProgramBuilder.make(
            profile: profile(doctorLimits: DoctorLimits(avoidHeavyLifting: true)),
            catalog: catalog
        )
        for day in noHeavy.days {
            for planned in day.exercises {
                let exercise = try #require(byID[planned.exerciseID])
                #expect(!exercise.isHeavy)
            }
        }

        let noImpact = ProgramBuilder.make(
            profile: profile(doctorLimits: DoctorLimits(avoidHighImpact: true)),
            catalog: catalog
        )
        for day in noImpact.days {
            for planned in day.exercises {
                let exercise = try #require(byID[planned.exerciseID])
                #expect(!exercise.isHighImpact)
            }
        }
    }

    @Test func noExerciseAppearsTwiceInOneDay() throws {
        let catalog = try ExerciseCatalog.load()
        let program = ProgramBuilder.make(profile: profile(days: 4), catalog: catalog)
        for day in program.days {
            let ids = day.exercises.map(\.exerciseID)
            #expect(Set(ids).count == ids.count)
        }
    }

    @Test func swapIsUsedAndAnUnsafeSwapIsIgnored() throws {
        let catalog = try ExerciseCatalog.load()
        let person = profile(days: 1, minutes: 60)
        let base = ProgramBuilder.make(profile: person, catalog: catalog)
        let firstPlanned = try #require(base.days.first?.exercises.first)
        let original = try #require(catalog.first { $0.id == firstPlanned.exerciseID })
        let replacement = try #require(
            ProgramBuilder.alternatives(to: original, profile: person, catalog: catalog).first
        )
        #expect(replacement.id != original.id)
        #expect(replacement.pattern == original.pattern)

        let swapped = ProgramBuilder.make(
            profile: person,
            catalog: catalog,
            swaps: [original.id: replacement.id]
        )
        let swappedIDs = swapped.days.first?.exercises.map(\.exerciseID) ?? []
        #expect(swappedIDs.contains(replacement.id))
        #expect(!swappedIDs.contains(original.id))

        let bodyweightPerson = profile(days: 1, minutes: 60, equipment: .bodyweight)
        let bodyweightBase = ProgramBuilder.make(profile: bodyweightPerson, catalog: catalog)
        let bodyweightFirst = try #require(bodyweightBase.days.first?.exercises.first)
        let gymOnly = try #require(catalog.first { $0.equipment == [.fullGym] })
        let ignored = ProgramBuilder.make(
            profile: bodyweightPerson,
            catalog: catalog,
            swaps: [bodyweightFirst.exerciseID: gymOnly.id]
        )
        #expect(ignored == bodyweightBase)
    }

    @Test func alternativesAreSamePatternAllowedAndRanked() throws {
        let catalog = try ExerciseCatalog.load()
        let person = profile()
        let exercise = try #require(catalog.first { $0.pattern == .squat })
        let choices = ProgramBuilder.alternatives(to: exercise, profile: person, catalog: catalog)
        #expect(!choices.contains { $0.id == exercise.id })
        #expect(choices.count <= 5)
        #expect(choices.allSatisfy { $0.pattern == exercise.pattern })
        #expect(choices.allSatisfy { $0.equipment.contains(person.equipment) })
        let sorted = choices.sorted {
            $0.priority != $1.priority ? $0.priority < $1.priority : $0.id < $1.id
        }
        #expect(choices.map(\.id) == sorted.map(\.id))
    }

    @Test func everyInjurySettingAndScheduleHasAtLeastTwoExercisesPerDay() throws {
        let catalog = try ExerciseCatalog.load()
        for injury in Injury.allCases {
            for equipment in Equipment.allCases {
                for days in 1...7 {
                    let person = profile(days: days, equipment: equipment, injuries: [injury])
                    let program = ProgramBuilder.make(profile: person, catalog: catalog)
                    #expect(program.days.count == min(days, 6))
                    for day in program.days {
                        let ids = day.exercises.map(\.exerciseID)
                        #expect(ids.count >= 2, "\(injury) \(equipment) \(days) \(day.kind)")
                        #expect(Set(ids).count == ids.count, "\(injury) \(equipment) \(days) \(day.kind)")
                    }
                }
            }
        }
    }
}
