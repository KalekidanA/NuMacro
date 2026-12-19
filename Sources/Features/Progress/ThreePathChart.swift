// Sources/Features/Progress/ThreePathChart.swift — Swift Charts view of three paths (body weight or a lift) with what was logged and a legend.
import Charts
import NuMacroKit
import SwiftUI

/// One logged weigh-in or lift placed on the chart's week axis. `id` is its index in the log.
struct LoggedWeightPoint: Identifiable, Equatable, Sendable {
    let id: Int
    let week: Double
    let kg: Double
    /// When the weigh-in or session happened, when known.
    let date: Date?

    init(id: Int, week: Double, kg: Double, date: Date? = nil) {
        self.id = id
        self.week = week
        self.kg = kg
        self.date = date
    }
}

/// What the chart shows for a tapped or dragged week: a logged point or the nearest projected week.
struct ChartSelection: Equatable, Sendable {
    let week: Int
    let loggedKg: Double?
    let loggedDate: Date?
    let yourPaceKg: Double?
    let fullPlanKg: Double?
    let noChangeKg: Double?

    static func make(
        selectedWeek: Double?,
        points: [ThreePathPoint],
        logged: [LoggedWeightPoint]
    ) -> ChartSelection? {
        guard let selectedWeek else { return nil }
        let loggedPoint = logged.min { abs($0.week - selectedWeek) < abs($1.week - selectedWeek) }
        let projected = points.min {
            abs(Double($0.week) - selectedWeek) < abs(Double($1.week) - selectedWeek)
        }
        let loggedDistance = loggedPoint.map { abs($0.week - selectedWeek) } ?? .infinity
        let projectedDistance = projected.map { abs(Double($0.week) - selectedWeek) } ?? .infinity
        if let loggedPoint, loggedDistance <= projectedDistance {
            return ChartSelection(
                week: Int(selectedWeek.rounded()),
                loggedKg: loggedPoint.kg,
                loggedDate: loggedPoint.date,
                yourPaceKg: projected?.yourPaceKg,
                fullPlanKg: projected?.fullPlanKg,
                noChangeKg: projected?.noChangeKg
            )
        }
        guard let projected else { return nil }
        return ChartSelection(
            week: projected.week,
            loggedKg: nil,
            loggedDate: nil,
            yourPaceKg: projected.yourPaceKg,
            fullPlanKg: projected.fullPlanKg,
            noChangeKg: projected.noChangeKg
        )
    }
}

/// The event date placed on the week axis, with the event's name.
struct ChartEventMarker: Equatable, Sendable {
    let week: Double
    let name: String
}

struct ThreePathChart: View {
    let points: [ThreePathPoint]
    let logged: [LoggedWeightPoint]
    let units: UnitSystem
    var subject = Subject.weight
    var event: ChartEventMarker?
    @State private var selectedWeek: Double?

    /// The words around the lines.
    enum Subject {
        case weight, strength

        var chartName: LocalizedStringKey {
            switch self {
            case .weight: "Weight path chart"
            case .strength: "Strength path chart"
            }
        }

        var loggedTitle: LocalizedStringKey {
            switch self {
            case .weight: "Logged weigh-ins"
            case .strength: "Your sessions"
            }
        }

        var singleLoggedTitle: LocalizedStringKey {
            switch self {
            case .weight: "Weigh-in"
            case .strength: "Session"
            }
        }

        var caption: LocalizedStringKey {
            switch self {
            case .weight: "Estimates, not promises. The lines update as you log weigh-ins and finish workouts."
            case .strength: "The most you could lift once, estimated from your best set each session. The lines update as you train."
            }
        }
    }

    var body: some View {
        let selection = ChartSelection.make(selectedWeek: selectedWeek, points: points, logged: logged)
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            Chart {
                ForEach(points, id: \.week) { point in
                    // Fill only from the bottom of the visible range, not from 0 kg, so it stays inside the chart.
                    AreaMark(
                        x: .value("Week", Double(point.week)),
                        yStart: .value("Weight", yDomain.lowerBound),
                        yEnd: .value("Weight", shown(point.yourPaceKg))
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
                        y: .value("Weight", shown(point.noChangeKg)),
                        series: .value("Path", "No change")
                    )
                    .foregroundStyle(Theme.textSecondary)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))

                    LineMark(
                        x: .value("Week", Double(point.week)),
                        y: .value("Weight", shown(point.fullPlanKg)),
                        series: .value("Path", "Full plan")
                    )
                    .foregroundStyle(Theme.positive)
                    .lineStyle(StrokeStyle(lineWidth: 3))

                    LineMark(
                        x: .value("Week", Double(point.week)),
                        y: .value("Weight", shown(point.yourPaceKg)),
                        series: .value("Path", "Your pace")
                    )
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 3)) // drawn last so it stays on top of Full plan
                }

                if let last = points.last {
                    PointMark(
                        x: .value("Week", Double(last.week)),
                        y: .value("Weight", shown(last.yourPaceKg))
                    )
                    .foregroundStyle(Theme.accent)
                    .symbolSize(70)
                }

                ForEach(logged) { point in
                    PointMark(
                        x: .value("Week", point.week),
                        y: .value("Weight", shown(point.kg))
                    )
                    .foregroundStyle(Theme.textPrimary)
                    .symbol {
                        Circle()
                            .fill(Theme.textPrimary)
                            .frame(width: 7, height: 7)
                            .overlay(Circle().stroke(Theme.surface, lineWidth: 1.5))
                    }
                }

                if let event {
                    RuleMark(x: .value("Event", event.week))
                        .foregroundStyle(Theme.textSecondary.opacity(0.7))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .annotation(position: .top, alignment: .trailing, spacing: 2) {
                            Text(verbatim: event.name)
                                .scaledFont(size: 10, weight: .semibold)
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)
                        }
                }

                if let selection {
                    RuleMark(x: .value("Selected", Double(selection.week)))
                        .foregroundStyle(Theme.accent.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            }
            .chartXSelection(value: $selectedWeek)
            .chartXScale(domain: 0...xMax)
            .chartYScale(domain: yDomain)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { value in
                    AxisGridLine()
                        .foregroundStyle(Theme.track)
                    AxisValueLabel {
                        if let week = value.as(Double.self) {
                            Text("\(Int(week.rounded()))w")
                                .scaledFont(size: 11, weight: .medium)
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
                        if let weight = value.as(Double.self) {
                            Text(weight.formatted(.number.precision(.fractionLength(0...1))))
                                .scaledFont(size: 11, weight: .medium)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
            }
            .chartPlotStyle { plot in
                plot.clipped()
            }
            .padding(.top, event == nil ? Theme.Spacing.s : Theme.Spacing.l) // room for a label at the very top
            .frame(height: 238)
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(subject.chartName))
            .accessibilityValue(Text(accessibilitySummary))

            selectionView(selection)

            legend

            Text(subject.caption)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Selection

    @ViewBuilder private func selectionView(_ selection: ChartSelection?) -> some View {
        if let selection {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                if let loggedKg = selection.loggedKg {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                        Text(verbatim: loggedTitle(selection))
                            .scaledFont(size: 15, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                        Spacer(minLength: Theme.Spacing.s)
                        Text(verbatim: units.weightText(kg: loggedKg))
                            .scaledFont(size: 15, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                            .monospacedDigit()
                    }
                    Text(subject.singleLoggedTitle)
                        .scaledFont(size: 12, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    Text(verbatim: String(localized: "Week \(selection.week)"))
                        .scaledFont(size: 15, weight: .bold)
                        .foregroundStyle(Theme.textPrimary)
                    pathRow("Your pace", selection.yourPaceKg)
                    pathRow("Full plan", selection.fullPlanKg)
                    pathRow("No change", selection.noChangeKg)
                }
            }
            .padding(Theme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.track.opacity(0.6))
            )
            .accessibilityElement(children: .combine)
        } else {
            Text("Tap or drag on the chart to see a date and value.")
                .scaledFont(size: 12, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func loggedTitle(_ selection: ChartSelection) -> String {
        guard let date = selection.loggedDate else {
            return String(localized: "Week \(selection.week)")
        }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    private func pathRow(_ title: LocalizedStringKey, _ kg: Double?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
            Text(title)
                .scaledFont(size: 13, weight: .medium)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Spacing.s)
            Text(verbatim: weightText(kg))
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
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
                title: subject.loggedTitle,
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
                .scaledFont(size: 14, weight: .medium)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Theme.Spacing.s)
            Text(value)
                .scaledFont(size: 14, weight: .semibold)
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

    /// Chart position of a stored weight, in the chosen unit so the axis gets round numbers.
    private func shown(_ kg: Double) -> Double {
        UnitConverter.weight(kg: kg, in: units)
    }

    private var yDomain: ClosedRange<Double> {
        let projected = points.flatMap { [$0.noChangeKg, $0.yourPaceKg, $0.fullPlanKg] }
        let values = (projected + logged.map(\.kg)).map(shown)
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let padding = max((high - low) * 0.12, shown(0.5))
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
        return units.weightText(kg: kg)
    }

    private var accessibilitySummary: String {
        guard let last = points.last else {
            return String(localized: "No projection available.")
        }
        let noChange = units.weightText(kg: last.noChangeKg)
        let pace = units.weightText(kg: last.yourPaceKg)
        let full = units.weightText(kg: last.fullPlanKg)
        let loggedCount = logged.count
        let base = String(
            localized: "At week \(last.week): no change \(noChange), your pace \(pace), full plan \(full). Logged: \(loggedCount)."
        )
        guard let event else { return base }
        return base + " " + String(localized: "Event: \(event.name) at week \(Int(event.week.rounded())).")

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
