// Sources/Features/Onboarding/SummaryStep.swift — onboarding step 8: starting targets and the mini three-path weight chart.
import Charts
import NuMacroKit
import SwiftUI

struct SummaryStep: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: OnboardingDraft

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            OnboardingStepHeader(
                title: "Your plan",
                subtitle: "Your starting targets and where the plan leads. You can change them later in Settings."
            )

            WhyWeAsk("Your targets come from your answers and adjust each week from your weigh-ins.")

            if let plan = makePlan() {
                targetsSection(plan.targets)
                chartSection(plan)
                if let event = plan.eventPlan, let reachable = reachableKg(event) {
                    eventCard(reachableKg: reachable)
                }
            } else {
                Text("Some answers are missing. Go back and check each step.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(Theme.Spacing.l)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                            .fill(Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                            .stroke(Theme.surfaceBorder, lineWidth: 1)
                    )
            }
        }
    }

    // MARK: Sections

    private func targetsSection(_ targets: Targets) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Daily targets")
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                StatTile(
                    label: "Calories",
                    value: targets.calories.formatted(),
                    unit: "kcal",
                    caption: "per day"
                )
                StatTile(
                    label: "Protein",
                    value: "\(targets.proteinGrams)",
                    unit: "g",
                    caption: "per day"
                )
            }
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                StatTile(
                    label: "Fat",
                    value: "\(targets.fatGrams)",
                    unit: "g",
                    caption: "per day"
                )
                StatTile(
                    label: "Carbs",
                    value: "\(targets.carbGrams)",
                    unit: "g",
                    caption: "per day"
                )
            }
        }
    }

    private func chartSection(_ plan: SummaryPlan) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("Weight path")
                Spacer(minLength: Theme.Spacing.s)
                Text("Week \(plan.horizonWeeks)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }

            MiniThreePathChart(points: plan.points, units: draft.unitSystem)
                .frame(height: 170)

            VStack(spacing: Theme.Spacing.s) {
                legendRow(
                    color: Theme.textSecondary,
                    dashed: true,
                    title: "No change",
                    value: weightText(plan.points.last?.noChangeKg)
                )
                legendRow(
                    color: Theme.accent,
                    dashed: false,
                    title: "Your pace",
                    value: weightText(plan.points.last?.yourPaceKg)
                )
                legendRow(
                    color: Theme.positive,
                    dashed: false,
                    title: "Full plan",
                    value: weightText(plan.points.last?.fullPlanKg)
                )
            }

            Text("Estimates, not promises. The lines update as you log weigh-ins.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    /// Quiet card when the event date is sooner than the goal weight needs at the plan's pace.
    private func eventCard(reachableKg: Double) -> some View {
        let goalKg = draft.targetWeightKg ?? reachableKg
        return VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel(LocalizedStringKey(EventText.sectionLabel))
            Text(verbatim: EventText.reachable(
                weightText: draft.unitSystem.weightText(kg: reachableKg),
                goalText: draft.unitSystem.weightText(kg: goalKg),
                date: draft.eventDate
            ))
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Theme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: EventText.summaryChoicesNote)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    private func reachableKg(_ plan: EventPlan) -> Double? {
        guard plan.daysLeft >= 0, case .needsMoreTime(let reachable) = plan.status else { return nil }
        return reachable
    }

    private func legendRow(color: Color, dashed: Bool, title: LocalizedStringKey, value: String) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            LineSwatch(color: color, dashed: dashed)
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Theme.Spacing.s)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Values

    private func makePlan() -> SummaryPlan? {
        let now = Date.now
        let calendar = Calendar.current
        guard let profile = draft.makeProfile(startDate: now) else { return nil }
        let weightKg = model.currentWeightKg ?? profile.startWeightKg
        let targets = Targets.make(profile: profile, weightKg: weightKg, offsetKcal: 0, on: now, calendar: calendar)
        let points = ThreePathProjection.make(
            profile: profile,
            samples: model.samples,
            targets: targets,
            today: now,
            calendar: calendar
        )
        let eventPlan = EventPlan.make(
            profile: profile,
            currentWeightKg: weightKg,
            today: now,
            calendar: calendar
        )
        return SummaryPlan(
            targets: targets,
            points: points,
            horizonWeeks: points.last?.week ?? 0,
            eventPlan: eventPlan
        )
    }

    private func weightText(_ kg: Double?) -> String {
        guard let kg else { return "—" }
        return draft.unitSystem.weightText(kg: kg)
    }
}

private struct SummaryPlan {
    let targets: Targets
    let points: [ThreePathPoint]
    let horizonWeeks: Int
    let eventPlan: EventPlan?
}

private struct MiniThreePathChart: View {
    let points: [ThreePathPoint]
    let units: UnitSystem

    var body: some View {
        Chart {
            ForEach(points, id: \.week) { point in
                LineMark(
                    x: .value("Week", point.week),
                    y: .value("Weight", point.noChangeKg),
                    series: .value("Path", "No change")
                )
                .foregroundStyle(Theme.textSecondary)
                .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))

                LineMark(
                    x: .value("Week", point.week),
                    y: .value("Weight", point.yourPaceKg),
                    series: .value("Path", "Your pace")
                )
                .foregroundStyle(Theme.accent)
                .lineStyle(StrokeStyle(lineWidth: 3))

                LineMark(
                    x: .value("Week", point.week),
                    y: .value("Weight", point.fullPlanKg),
                    series: .value("Path", "Full plan")
                )
                .foregroundStyle(Theme.positive)
                .lineStyle(StrokeStyle(lineWidth: 3))
            }
        }
        .chartYScale(domain: yDomain)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine()
                    .foregroundStyle(Theme.track)
                AxisValueLabel {
                    if let week = value.as(Int.self) {
                        Text("\(week)w")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Weight path chart"))
        .accessibilityValue(Text(accessibilitySummary))
    }

    private var yDomain: ClosedRange<Double> {
        let values = points.flatMap { [$0.noChangeKg, $0.yourPaceKg, $0.fullPlanKg] }
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let padding = max((high - low) * 0.15, 0.5)
        return (low - padding)...(high + padding)
    }

    private var accessibilitySummary: String {
        guard let last = points.last else {
            return String(localized: "No projection available.")
        }
        let noChange = units.weightText(kg: last.noChangeKg)
        let pace = units.weightText(kg: last.yourPaceKg)
        let full = units.weightText(kg: last.fullPlanKg)
        return String(
            localized: "At week \(last.week): no change \(noChange), your pace \(pace), full plan \(full)."
        )
    }
}

private struct LineSwatch: View {
    let color: Color
    let dashed: Bool

    var body: some View {
        if dashed {
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(color)
                        .frame(width: 4, height: 3)
                }
            }
            .frame(width: 18)
        } else {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(color)
                .frame(width: 18, height: 3)
        }
    }
}

#Preview("Light") {
    @Previewable @State var draft = OnboardingDraft(
        goal: .loseFat,
        targetWeightText: "75",
        sex: .male,
        birthDate: Calendar.current.date(byAdding: .year, value: -30, to: .now) ?? .now,
        heightText: "180",
        weightText: "84",
        unitSystem: .metric
    )
    if let model = PreviewData.model() {
        ScrollView {
            SummaryStep(draft: $draft)
                .padding(Theme.Spacing.xl)
        }
        .background(Theme.background)
        .environment(model)
        .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    @Previewable @State var draft = OnboardingDraft(
        goal: .buildMuscle,
        targetWeightText: "86",
        sex: .female,
        birthDate: Calendar.current.date(byAdding: .year, value: -28, to: .now) ?? .now,
        heightText: "168",
        weightText: "64.5",
        unitSystem: .metric
    )
    if let model = PreviewData.model() {
        ScrollView {
            SummaryStep(draft: $draft)
                .padding(Theme.Spacing.xl)
        }
        .background(Theme.background)
        .environment(model)
        .preferredColorScheme(.dark)
    }
}
