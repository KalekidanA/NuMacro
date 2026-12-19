// Sources/DesignSystem/SheetStyle.swift — one full-height sheet presentation (large detent, drag indicator, sheet radius).
import SwiftUI

extension View {
    /// The shared presentation for every full-height sheet.
    func sheetStyle() -> some View {
        self
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(Theme.Radius.sheet)
    }
}
