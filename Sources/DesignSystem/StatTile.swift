// Sources/DesignSystem/StatTile.swift — card showing one key number.
import SwiftUI

struct StatTile: View {
    let label: LocalizedStringKey
    let value: String
    var unit: String?
    var caption: LocalizedStringKey?
    var valueColor: Color = Theme.textPrimary
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        label: LocalizedStringKey,
        value: String,
        unit: String? = nil,
        caption: LocalizedStringKey? = nil,
        valueColor: Color = Theme.textPrimary
    ) {
        self.label = label
        self.value = value
        self.unit = unit
        self.caption = caption
        self.valueColor = valueColor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            SectionLabel(label)
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                Text(value)
                    .font(Fonts.display(size: 34, relativeTo: .title))
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .animation(Motion.resolved(Motion.snappy, reduceMotion: reduceMotion), value: value)
                if let unit {
                    Text(unit)
                        .scaledFont(size: 13, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            if let caption {
                Text(caption)
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.l)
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
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light") {
    VStack(spacing: Theme.Spacing.m) {
        StatTile(label: "Trend weight", value: "81.4", unit: "kg", caption: "Down 0.4 kg this week")
        StatTile(label: "Calories left", value: "1,240", unit: "kcal", caption: "of 2,180 kcal")
    }
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    VStack(spacing: Theme.Spacing.m) {
        StatTile(label: "Trend weight", value: "81.4", unit: "kg", caption: "Down 0.4 kg this week", valueColor: Theme.positive)
        StatTile(label: "Calories left", value: "1,240", unit: "kcal", caption: "of 2,180 kcal")
    }
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
