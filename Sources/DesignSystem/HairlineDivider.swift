// Sources/DesignSystem/HairlineDivider.swift — one 1 pt theme-track divider for cards and rows.
import SwiftUI

struct HairlineDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.track)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}
