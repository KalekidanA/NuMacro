// Sources/Features/Settings/HowItWorksView.swift — the formulas and sources behind every number in the app.
//
// 1. Objective: show where the targets and projections come from, in plain words.
// 2. Most important: the energy, macro and weekly check formulas.
// 3. Primary action: none; this is a read-only reference.
// 4. Removed: jargon and long citations; each formula gets one or two short lines.
// 5. Feedback: grouped cards make each part easy to scan in light and dark.
import SwiftUI

struct HowItWorksView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                Text("NuMacro uses established formulas, then adjusts them from your own weigh-ins and food log. Every number is an estimate, not a promise.")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                section(
                    title: "Energy burned",
                    groups: [
                        FormulaGroup(
                            heading: "Resting burn (BMR)",
                            lines: [
                                "Mifflin-St Jeor: 10 × weight (kg) + 6.25 × height (cm) − 5 × age + 5 for men, and − 161 for women.",
                                "With a trusted body-scan body fat, Katch-McArdle is used instead: 370 + 21.6 × lean mass (kg)."
                            ]
                        ),
                        FormulaGroup(
                            heading: "Daily burn (TDEE)",
                            lines: [
                                "BMR × lifestyle factor (1.2 sedentary, 1.375 light, 1.55 moderate, 1.725 active), plus 5 kcal per kg of body weight for each weekly hour of training."
                            ]
                        )
                    ]
                )

                section(
                    title: "Daily targets",
                    groups: [
                        FormulaGroup(
                            heading: "Goal rate",
                            lines: [
                                "Fat loss: 0.5 to 1.0% of body weight a week, at most 0.5% when lean.",
                                "Muscle gain: 0.25 to 0.5% a week by experience. Strength: 0.1%. Recomp and maintain: 0%."
                            ]
                        ),
                        FormulaGroup(
                            heading: "Calories",
                            lines: [
                                "Change per day: weight × weekly rate × 7,700 kcal ÷ 7. Surpluses stay between 100 and 500 kcal, deficits between 0 and 1,000.",
                                "Target: daily burn plus the change, rounded to the nearest 10.",
                                "Floors: never below BMR × 1.1, or 1,500 kcal for men and 1,200 kcal for women. Doctor limits are applied last and always win."
                            ]
                        ),
                        FormulaGroup(
                            heading: "Macros",
                            lines: [
                                "Protein: 2.0 g/kg for fat loss, 1.8 g/kg otherwise.",
                                "Fat: 27% of calories, at least 0.6 g/kg. Carbs fill what is left at 4 kcal per gram."
                            ]
                        )
                    ]
                )

                section(
                    title: "Learning from your results",
                    groups: [
                        FormulaGroup(
                            heading: "Trend weight",
                            lines: [
                                "Smoothed weight moves 10% of the way toward each day's reading, with a bigger step after a gap.",
                                "Your rate is the slope of the last 14 days of daily averages. It needs 7 weigh-in days over at least 10 days."
                            ]
                        ),
                        FormulaGroup(
                            heading: "Weekly check",
                            lines: [
                                "The plan checks your calories once a week, with at least 4 weigh-ins in the last 7 days. It never passes a safe limit.",
                                "With 10 days of food logged in the last 14, it works out your real daily burn: average calories eaten − weekly weight change (kg) × 1,100. Your calories move half the difference, at most 150 kcal a week.",
                                "With less food logged, it compares your actual rate with the planned rate and nudges calories by 100 to 150 kcal.",
                                "A day counts as logged from 60% of its calorie target, so a half-finished log never lowers your calories."
                            ]
                        )
                    ]
                )

                section(
                    title: "Three paths",
                    groups: [
                        FormulaGroup(
                            heading: "No change",
                            lines: ["Where weight stays with maintenance calories and no new habits."]
                        ),
                        FormulaGroup(
                            heading: "Your pace",
                            lines: [
                                "Built from your logged weigh-ins, the share of planned workouts you finish and the share of logged days near your calorie target. Before 14 days of weigh-ins, it follows the plan."
                            ]
                        ),
                        FormulaGroup(
                            heading: "Full plan",
                            lines: ["Every workout done and every target hit, at the goal rate."]
                        )
                    ]
                )

                section(
                    title: "Strength",
                    groups: [
                        FormulaGroup(
                            heading: "Estimated max",
                            lines: ["Epley: load × (1 + reps ÷ 30), from your best set of 1 to 12 reps."]
                        ),
                        FormulaGroup(
                            heading: "Full plan",
                            lines: [
                                "Each week adds 1.5% of your first estimated max for beginners, 1.25% if you're returning and 0.5% if you're experienced. Half of that while losing fat, and half again after 12 weeks."
                            ]
                        ),
                        FormulaGroup(
                            heading: "Your pace",
                            lines: [
                                "The full plan times the share of planned workouts you finish. After 3 sessions over 14 days, it's averaged with your measured gain and kept within twice the full plan."
                            ]
                        )
                    ]
                )

                Text("Sources: Mifflin-St Jeor and Katch-McArdle energy equations, the Epley one-rep max formula, and standard energy balance of about 7,700 kcal per kg of body mass.")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text("How NuMacro calculates"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func section(title: LocalizedStringKey, groups: [FormulaGroup]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(title)
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                    if index > 0 {
                        Divider()
                            .background(Theme.surfaceBorder)
                    }
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(group.heading)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        ForEach(Array(group.lines.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 14, weight: .regular))
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                    .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
        }
    }
}

private struct FormulaGroup {
    let heading: String
    let lines: [String]
}

#Preview("Light") {
    NavigationStack {
        HowItWorksView()
    }
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack {
        HowItWorksView()
    }
    .preferredColorScheme(.dark)
}
