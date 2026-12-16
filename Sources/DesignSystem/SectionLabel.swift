// Sources/DesignSystem/SectionLabel.swift — small-caps section label.
import SwiftUI

struct SectionLabel: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.system(size: 12, weight: .bold))
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundStyle(Theme.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview("Light") {
    SectionLabel("Today's targets")
        .padding(Theme.Spacing.xl)
        .background(Theme.background)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    SectionLabel("Today's targets")
        .padding(Theme.Spacing.xl)
        .background(Theme.background)
        .preferredColorScheme(.dark)
}
