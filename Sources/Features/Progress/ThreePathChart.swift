// Sources/Features/Progress/ThreePathChart.swift — Swift Charts view of the three weight paths with logged weigh-ins and legend.
import Charts
import NuMacroKit
import SwiftUI

/// One logged weigh-in placed on the chart's week axis. `id` is the sample's index in the log.
struct LoggedWeightPoint: Identifiable, Equatable, Sendable {
    let id: Int
    let week: Double
    let kg: Double
}

struct ThreePathChart: View {
    let points: [ThreePathPoint]
    let logged: [LoggedWeightPoint]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            Chart {
                ForEach(points, id: \.week) { point in
                    // Fill only from the bottom of the visible range, not from 0 kg, so it stays inside the chart.
                    AreaMark(
                        x: .value("Week", Double(point.week)),
                        yStart: .value("Weight", yDomain.lowerBound),
                        yEnd: .value("Weight", point.yourPaceKg)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Theme.accent.opacity(0.18), Theme.accent.opacity(0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.linear)
                }

                ForEach(points, id: \.week) { point in
                    LineMark(
                        x: .value("Week", Double(point.week)),
                        y: .value("Weight", point.noChangeKg),
                        series: .value("Path", "No change")
                    )
                    .foregroundStyle(Theme.textSecondary)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))

                    LineMark(
                        x: .value("Week", Double(point.week)),
                        y: .value("Weight", point.fullPlanKg),
                        series: .value("Path", "Full plan")
                    )
                    .foregroundStyle(Theme.positive)
                    .lineStyle(StrokeStyle(lineWidth: 3))

                    LineMark(
                        x: .value("Week", Double(point.week)),
                        y: .value("Weight", point.yourPaceKg),
                        series: .value("Path", "Your pace")
                    )
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 3)) // drawn last so it stays on top of Full plan
                }

                if let last = points.last {
                    PointMark(
                        x: .value("Week", Double(last.week)),
                        y: .value("Weight", last.yourPaceKg)
                    )
                    .foregroundStyle(Theme.accent)
                    .symbolSize(70)
                }

                ForEach(logged) { point in
                    PointMark(
                        x: .value("Week", point.week),
                        y: .value("Weight", point.kg)
                    )
                    .foregroundStyle(Theme.textPrimary)
                    .symbol {
                        Circle()
                            .fill(Theme.textPrimary)
                            .frame(width: 7, height: 7)
                            .overlay(Circle().stroke(Theme.surface, lineWidth: 1.5))
                    }
                }
            }
            .chartXScale(domain: 0...xMax)
            .chartYScale(domain: yDomain)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { value in
                    AxisGridLine()
                        .foregroundStyle(Theme.track)
                    AxisValueLabel {
                        if let week = value.as(Double.self) {
                            Text("\(Int(week.rounded()))w")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine()
                        .foregroundStyle(Theme.track)
                    AxisValueLabel {
                        if let kg = value.as(Double.self) {
                            Text(kg.formatted(.number.precision(.fractionLength(0...1))))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
            }
            .chartPlotStyle { plot in
                plot.clipped()
            }
            .frame(height: 230)
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Weight path chart"))
            .accessibilityValue(Text(accessibilitySummary))

            legend

            Text("Estimates, not promises. The lines update as you log weigh-ins.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Legend

    private var legend: some View {
        VStack(spacing: Theme.Spacing.s) {
            legendRow(
                color: Theme.textSecondary,
                style: .dashed,
                title: "No change",
                value: weightText(points.last?.noChangeKg)
            )
            legendRow(
                color: Theme.accent,
                style: .solid,
                title: "Your pace",
                value: weightText(points.last?.yourPaceKg)
            )
            legendRow(
                color: Theme.positive,
                style: .solid,
                title: "Full plan",
                value: weightText(points.last?.fullPlanKg)
            )
            legendRow(
                color: Theme.textPrimary,
                style: .dot,
                title: "Logged weigh-ins",
                value: loggedWeightText
            )
        }
    }

    private func legendRow(
        color: Color,
        style: ChartSwatch.Style,
        title: LocalizedStringKey,
        value: String
    ) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            ChartSwatch(color: color, style: style)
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

    private var xMax: Double {
        let lastWeek = Double(points.last?.week ?? 4)
        let loggedWeek = logged.map(\.week).max() ?? 0
        return max(lastWeek, loggedWeek.rounded(.up), 1)
    }

    private var yDomain: ClosedRange<Double> {
        let projected = points.flatMap { [$0.noChangeKg, $0.yourPaceKg, $0.fullPlanKg] }
        let values = projected + logged.map(\.kg)
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let padding = max((high - low) * 0.12, 0.5)
        return (low - padding)...(high + padding)
    }

    private var loggedWeightText: String {
        guard let latest = logged.max(by: { $0.week < $1.week }) else {
            return String(localized: "None yet")
        }
        return weightText(latest.kg)
    }

    private func weightText(_ kg: Double?) -> String {
        guard let kg else { return String(localized: "None") }
        let rounded = (kg * 10).rounded() / 10
        return "\(rounded.formatted(.number.precision(.fractionLength(1)))) kg"
    }

    private var accessibilitySummary: String {
        guard let last = points.last else {
            return String(localized: "No projection available.")
        }
        let noChange = last.noChangeKg.formatted(.number.precision(.fractionLength(1)))
        let pace = last.yourPaceKg.formatted(.number.precision(.fractionLength(1)))
        let full = last.fullPlanKg.formatted(.number.precision(.fractionLength(1)))
        let loggedCount = logged.count
        return String(
            localized: "At week \(last.week): no change \(noChange) kg, your pace \(pace) kg, full plan \(full) kg. \(loggedCount) logged weigh-ins."
        )
    }
}

private struct ChartSwatch: View {
    enum Style {
        case dashed, solid, dot
    }

    let color: Color
    let style: Style

    var body: some View {
        Group {
            switch style {
            case .dashed:
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(color)
                            .frame(width: 4, height: 3)
                    }
                }
            case .solid:
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(color)
                    .frame(width: 18, height: 3)
            case .dot:
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                    .overlay(Circle().stroke(Theme.surface, lineWidth: 1.5))
            }
        }
        .frame(width: 18, height: 10)
    }
}
