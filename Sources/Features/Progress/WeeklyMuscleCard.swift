// Sources/Features/Progress/WeeklyMuscleCard.swift — this week's muscles coloured by how much they were trained.
//
// 1. Objective: see at a glance which muscles were trained this week and how close each is to the weekly target.
// 2. Most important: the front and back body map coloured by level, with a few calm summary lines.
// 3. Primary action: none; this is a read-only card on Progress and in a sheet from Today.
// 4. Removed: per-muscle numbers on the drawing; the short lines under the map carry the details.
// 5. Feedback: colours follow the levels from the Kit and update whenever a workout finishes.
import NuMacroKit
import SwiftUI

struct WeeklyMuscleCard: View {
    struct LegendItem: Identifiable {
        let level: WeeklyMuscleSummary.Level
        let title: String
        let color: Color

        var id: WeeklyMuscleSummary.Level { level }
    }

    /// Level colours from plan 2.15. None means no overlay on the grey body map.
    nonisolated static let lightColor = Theme.muscleLight
    nonisolated static let buildingColor = Theme.muscleBuilding
    nonisolated static let onTargetColor = Theme.muscleOnTarget
    nonisolated static let aboveColor = Theme.muscleAbove

    static let emptyLine = String(localized: "Your first workout this week will show up here.")

    /// Part A uses the male body map; the parameter is here for the female maps in Part B.
    var sex: Sex = .male
    let summary: WeeklyMuscleSummary?

    nonisolated static func color(for level: WeeklyMuscleSummary.Level) -> Color? {
        switch level {
        case .none: nil
        case .light: lightColor
        case .building: buildingColor
        case .onTarget: onTargetColor
        case .above: aboveColor
        }
    }

    static var legend: [LegendItem] {
        [
            LegendItem(level: .light, title: String(localized: "Light"), color: lightColor),
            LegendItem(level: .building, title: String(localized: "Building"), color: buildingColor),
            LegendItem(level: .onTarget, title: String(localized: "On target"), color: onTargetColor),
            LegendItem(level: .above, title: String(localized: "Above"), color: aboveColor)
        ]
    }

    /// Map colours: groups with a level above none, each in its level colour.
    nonisolated static func colors(for levels: [MuscleGroup: WeeklyMuscleSummary.Level]) -> [MuscleGroup: Color] {
        var result: [MuscleGroup: Color] = [:]
        for group in MuscleGroup.allCases {
            guard let level = levels[group], let color = color(for: level) else { continue }
            result[group] = color
        }
        return result
    }

    /// True when nothing was trained this week.
    static func isEmpty(_ summary: WeeklyMuscleSummary?) -> Bool {
        guard let summary else { return true }
        return summary.sets.values.allSatisfy { $0 <= 0 }
    }

    var body: some View {
        let mapColors = Self.colors(for: summary?.levels ?? [:])
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("This week's muscles")
            MuscleMapPair(sex: sex, colors: mapColors)
            if let summary, !Self.isEmpty(summary) {
                legendView
                if !summary.lines.isEmpty {
                    linesView(summary.lines)
                }
            } else {
                Text(verbatim: Self.emptyLine)
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(radius: Theme.Radius.cardLarge)
    }

    private var legendView: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
            alignment: .leading,
            spacing: Theme.Spacing.xs
        ) {
            ForEach(Self.legend) { item in
                HStack(spacing: Theme.Spacing.s) {
                    Circle()
                        .fill(item.color)
                        .frame(width: 10, height: 10)
                    Text(verbatim: item.title)
                        .scaledFont(size: 13, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func linesView(_ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line)
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("This week's muscles") {
    let sets: [MuscleGroup: Double] = [.quads: 10, .glutes: 5, .core: 3, .chest: 4]
    let levels = Dictionary(uniqueKeysWithValues: MuscleGroup.allCases.map {
        ($0, WeeklyMuscleSummary.level(for: sets[$0] ?? 0))
    })
    WeeklyMuscleCard(
        summary: WeeklyMuscleSummary(
            sets: Dictionary(uniqueKeysWithValues: MuscleGroup.allCases.map { ($0, sets[$0] ?? 0) }),
            levels: levels,
            lines: ["Quads: 10 sets, on target", "Chest: 4 of 8 sets so far", "Back and biceps not trained yet this week"]
        )
    )
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
}
