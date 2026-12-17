// NuMacroKit/Sources/NuMacroKit/Training/ExerciseCatalog.swift — loads the bundled exercises and checks them against the catalog rules.
import Foundation

public enum ExerciseCatalog {
    public enum LoadError: Error, Equatable {
        case missingFile
    }

    /// Every bundled exercise, sorted by id.
    public static func load() throws -> [Exercise] {
        guard let url = Bundle.module.url(forResource: "exercises", withExtension: "json") else {
            throw LoadError.missingFile
        }
        return try JSONDecoder()
            .decode([Exercise].self, from: Data(contentsOf: url))
            .sorted { $0.id < $1.id }
    }

    /// One line per broken rule about single entries. Empty means the entries are valid.
    public static func problems(in catalog: [Exercise]) -> [String] {
        var lines: [String] = []
        var seen: Set<String> = []
        for exercise in catalog {
            if !seen.insert(exercise.id).inserted {
                lines.append("\(exercise.id): id is used more than once")
            }
            lines += entryProblems(exercise).map { "\(exercise.id): \($0)" }
        }
        return lines
    }

    /// One line per gap in the whole catalog: too few exercises for a setting, or none safe for an injury.
    public static func coverageProblems(in catalog: [Exercise]) -> [String] {
        var lines: [String] = []
        for equipment in Equipment.allCases {
            let usable = catalog.filter { $0.equipment.contains(equipment) }
            for pattern in MovementPattern.allCases {
                let needed = minimumCount(pattern, equipment)
                let count = usable.filter { $0.pattern == pattern }.count
                if count < needed {
                    lines.append("\(pattern.rawValue): \(count) of \(needed) for \(equipment.rawValue)")
                }
            }
        }
        let beginnerGym = catalog.filter { $0.equipment.contains(.fullGym) && $0.minExperience == .beginner }
        for injury in Injury.allCases {
            let safe = beginnerGym.filter { !$0.avoidFor.contains(injury) }
            for pattern in MovementPattern.allCases where !safe.contains(where: {
                $0.pattern == pattern || pattern.fallbackMuscles.contains($0.primary)
            }) {
                lines.append("\(pattern.rawValue): no beginner exercise or fallback for \(injury.rawValue) injury")
            }
        }
        return lines
    }

    private static func minimumCount(_ pattern: MovementPattern, _ equipment: Equipment) -> Int {
        switch equipment {
        case .fullGym: return 4
        case .homeDumbbells: return 2
        case .bodyweight:
            let exempt: [MovementPattern] = [.kneeExtension, .chestFly, .lateralRaise, .elbowFlexion, .verticalPull]
            return exempt.contains(pattern) ? 0 : 2
        }
    }

    private static func entryProblems(_ exercise: Exercise) -> [String] {
        var lines: [String] = []
        func check(_ isValid: Bool, _ problem: String) {
            if !isValid { lines.append(problem) }
        }
        let settings = exercise.equipment
        check(exercise.id.wholeMatch(of: /[a-z0-9]+(-[a-z0-9]+)*/) != nil, "id is not kebab-case")
        check(!isBlank(exercise.name), "name is empty")
        check(!isBlank(exercise.cue), "cue is empty")
        check(!exercise.name.contains("\u{2014}") && !exercise.cue.contains("\u{2014}"), "name or cue has an em-dash")
        check(!settings.isEmpty, "equipment is empty")
        check((0...1.5).contains(exercise.startLoadFactor), "startLoadFactor is not from 0 to 1.5")
        check(
            (exercise.startLoadFactor == 0) == (exercise.loadType.stepKg == 0),
            "startLoadFactor must be 0 for bodyweight and band, and above 0 for everything else"
        )
        check(
            !settings.contains(.bodyweight) || exercise.loadType == .bodyweight,
            "bodyweight equipment needs the bodyweight load type"
        )
        check(
            !settings.contains(.bodyweight) || settings.contains(.homeDumbbells),
            "an exercise that needs no equipment must also list homeDumbbells"
        )
        check(
            !settings.contains(.homeDumbbells) || settings.contains(.fullGym),
            "an exercise that can be done at home must also list fullGym"
        )
        check(!exercise.secondary.contains(exercise.primary), "primary muscle is also in secondary")
        check((1...3).contains(exercise.priority), "priority is not 1 to 3")
        return lines
    }

    private static func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
