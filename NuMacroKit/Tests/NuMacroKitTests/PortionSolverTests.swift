// NuMacroKit/Tests/NuMacroKitTests/PortionSolverTests.swift — portions land on the target and match a search of every combination.
import Foundation
import Testing
@testable import NuMacroKit

struct PortionSolverTests {
    private let chicken = PortionSolver.Part(
        per100g: Nutrients(kcal: 120, protein: 22.5, carbs: 0, fat: 2.6), grams: 175, stepGrams: 25, isFixed: false
    )
    private let rice = PortionSolver.Part(
        per100g: Nutrients(kcal: 365, protein: 7.1, carbs: 80, fat: 0.7), grams: 80, stepGrams: 10, isFixed: false
    )
    private let oil = PortionSolver.Part(
        per100g: Nutrients(kcal: 900, protein: 0, carbs: 0, fat: 100), grams: 7, stepGrams: 7, isFixed: true
    )

    private func total(_ parts: [PortionSolver.Part], _ grams: [Double]) -> Nutrients {
        zip(parts, grams).reduce(.zero) { $0 + $1.0.per100g.scaled(by: $1.1 / 100) }
    }

    @Test func aTargetMadeFromTheRecipeGivesTheRecipe() {
        let parts = [chicken, rice, oil]
        let grams = PortionSolver.solve(parts, target: total(parts, [175, 80, 7]))
        #expect(grams == [175, 80, 7])
    }

    @Test func moreProteinMeansMoreChickenAndLessRice() {
        let parts = [chicken, rice, oil]
        let base = total(parts, [175, 80, 7])
        let target = Nutrients(kcal: base.kcal, protein: base.protein + 15, carbs: base.carbs - 20, fat: base.fat)
        let grams = PortionSolver.solve(parts, target: target)
        #expect(grams[0] > 175)
        #expect(grams[1] < 80)
        #expect(grams[2] == 7)
    }

    @Test func amountsStayWithinTheRecipe() {
        let parts = [chicken, rice, oil]
        let tiny = PortionSolver.solve(parts, target: Nutrients(kcal: 50, protein: 5, carbs: 5, fat: 1))
        #expect(tiny == [100, 40, 7])
        let huge = PortionSolver.solve(parts, target: Nutrients(kcal: 9_000, protein: 500, carbs: 900, fat: 300))
        #expect(huge == [425, 200, 7])
        #expect(PortionSolver.solve(parts, target: .zero) == [175, 80, 7])
    }

    /// Tries every allowed combination, so the quick search can't be stuck somewhere worse.
    @Test(arguments: [(350.0, 35.0), (500, 30), (650, 50), (800, 45), (950, 70)])
    func asGoodAsTryingEverything(kcal: Double, protein: Double) {
        let parts = [chicken, rice, oil]
        let target = Nutrients(kcal: kcal, protein: protein, carbs: (kcal * 0.73 - protein * 4) / 4, fat: kcal * 0.27 / 9)
        let scale = kcal / total(parts, [175, 80, 7]).kcal
        func cost(_ grams: [Double]) -> Double {
            PortionSolver.cost(parts, grams: grams, scale: scale, target: target)
        }
        var best = Double.infinity
        for a in chicken.allowedSteps {
            for b in rice.allowedSteps { best = min(best, cost([Double(a) * 25, Double(b) * 10, 7])) }
        }
        #expect(cost(PortionSolver.solve(parts, target: target)) <= best + 1e-9)
    }
}
