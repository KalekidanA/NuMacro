// Sources/DesignSystem/SheetStyle.swift — one full-height sheet presentation (large detent, drag indicator, sheet radius).
import SwiftUI

extension View {
    /// The shared presentation for every full-height sheet.
    func sheetStyle() -> some View {
        self
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(Theme.Radius.sheet)
            .sheetAppearMotion()
    }

    /// Content fades in with the shared smooth spring (opacity only under Reduce Motion).
    func sheetAppearMotion() -> some View {
        modifier(SheetAppearMotion())
    }
}

private struct SheetAppearMotion: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .animation(Motion.resolved(Motion.smooth, reduceMotion: reduceMotion), value: shown)
            .onAppear { shown = true }
    }
}
