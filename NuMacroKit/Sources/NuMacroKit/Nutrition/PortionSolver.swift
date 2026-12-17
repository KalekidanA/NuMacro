// NuMacroKit/Sources/NuMacroKit/Nutrition/PortionSolver.swift — finds how much of each ingredient gets a meal closest to its target.
import Foundation

public enum PortionSolver {
    public struct Part: Sendable, Equatable {
        public let per100g: Nutrients
        /// The recipe's own amount.
        public let grams: Double
        public let stepGrams: Double
        public let isFixed: Bool

        public init(per100g: Nutrients, grams: Double, stepGrams: Double, isFixed: Bool) {
            self.per100g = per100g
            self.grams = grams
            self.stepGrams = stepGrams
            self.isFixed = isFixed
        }

        /// Half to two and a half times the recipe, in whole steps, so it still is that meal.
        var allowedSteps: ClosedRange<Int> {
            let lowest = max(1, Int((grams * 0.5 / stepGrams).rounded(.up)))
            return lowest...max(lowest, Int((grams * 2.5 / stepGrams).rounded(.down)))
        }
    }

    /// Grams for every part, in the same order. The same input always gives the same answer.
    ///
    /// Starts from the whole recipe scaled to the calories, then changes one or two ingredients by a step
    /// for as long as that gets closer.
    public static func solve(_ parts: [Part], target: Nutrients) -> [Double] {
        let baseKcal = parts.reduce(0) { $0 + $1.per100g.kcal * $1.grams / 100 }
        guard target.kcal > 0, baseKcal > 0 else { return parts.map(\.grams) }
        let scale = target.kcal / baseKcal
        let free = parts.indices.filter { !parts[$0].isFixed }

        var steps = parts.map { part in
            let wanted = Int((part.grams * scale / part.stepGrams).rounded())
            return min(max(wanted, part.allowedSteps.lowerBound), part.allowedSteps.upperBound)
        }
        func grams(_ steps: [Int]) -> [Double] {
            parts.indices.map { parts[$0].isFixed ? parts[$0].grams : Double(steps[$0]) * parts[$0].stepGrams }
        }
        func cost(_ steps: [Int]) -> Double { Self.cost(parts, grams: grams(steps), scale: scale, target: target) }

        let changes = [-1, 1]
        var moves = free.flatMap { index in changes.map { [(index, $0)] } }
        for (position, first) in free.enumerated() {
            for second in free.dropFirst(position + 1) {
                for a in changes { for b in changes { moves.append([(first, a), (second, b)]) } }
            }
        }

        var best = cost(steps)
        // Every round gets strictly closer, so this ends by itself. The limit is only a safety net.
        for _ in 0..<1_000 {
            var next: (steps: [Int], cost: Double)?
            for move in moves {
                var tried = steps
                for (index, change) in move { tried[index] += change }
                guard move.allSatisfy({ parts[$0.0].allowedSteps.contains(tried[$0.0]) }) else { continue }
                let triedCost = cost(tried)
                if triedCost < (next?.cost ?? best) - 1e-9 { next = (tried, triedCost) }
            }
            guard let next else { break }
            steps = next.steps
            best = next.cost
        }
        return grams(steps)
    }

    /// Calories matter most, then not being short on protein. Carbs and fat are a tie-breaker, and so is
    /// keeping the recipe's own proportions.
    static func cost(_ parts: [Part], grams: [Double], scale: Double, target: Nutrients) -> Double {
        let total = zip(parts, grams).reduce(Nutrients.zero) { $0 + $1.0.per100g.scaled(by: $1.1 / 100) }
        let kcal = (total.kcal - target.kcal) / target.kcal
        // At least 10% of the calories, so a target near zero can't outweigh everything else.
        let protein = (total.protein - target.protein) / max(target.protein, target.kcal * 0.1 / 4)
        let carbs = (total.carbs - target.carbs) * 4 / target.kcal
        let fat = (total.fat - target.fat) * 9 / target.kcal
        let shape = zip(parts, grams).filter { !$0.0.isFixed }
            .map { pow($0.1 / ($0.0.grams * scale) - 1, 2) }
            .reduce(0, +)
        return 4 * kcal * kcal + (protein < 0 ? 2 : 0.3) * protein * protein
            + 0.3 * carbs * carbs + 0.3 * fat * fat + 0.01 * shape
    }
}
