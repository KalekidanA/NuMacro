// Sources/DesignSystem/CardSurface.swift — one card surface (surface fill, soft shadow, 1 pt border) used across screens.
import SwiftUI

extension View {
    /// Card surface with the shared radius, soft shadow and 1 pt border.
    func cardSurface(
        radius: CGFloat = Theme.Radius.card,
        elevated: Bool = true
    ) -> some View {
        modifier(CardSurface(radius: radius, elevated: elevated))
    }
}

struct CardSurface: ViewModifier {
    var radius: CGFloat = Theme.Radius.card
    var elevated = true

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: elevated ? Theme.cardShadow : .clear, radius: 2, x: 0, y: 1)
                    .shadow(color: elevated ? Theme.cardShadow : .clear, radius: 20, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
    }
}
