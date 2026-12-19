// Sources/Features/Today/TodayExplanation.swift — one-sentence "how was this set" note for a Today number.
import SwiftUI

/// A tile's title and one plain sentence explaining how the number was set.
struct TodayExplanation: Identifiable, Equatable {
    let id: String
    let title: String
    let text: String
}

struct TodayExplanationSheet: View {
    @Environment(\.dismiss) private var dismiss
    let explanation: TodayExplanation

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                SectionLabel(LocalizedStringKey(explanation.title))
                Text(verbatim: explanation.text)
                    .scaledFont(size: 16, weight: .regular)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Done") { dismiss() }
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .buttonStyle(.plain)
            }
            .padding(Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .sheetAppearMotion()
    }
}
