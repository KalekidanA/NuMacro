// Sources/DesignSystem/QuietRow.swift — tappable quiet row with an icon, title, optional subtitle and chevron.
import SwiftUI

struct QuietRow: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey? = nil
    let systemImage: String
    var hint: LocalizedStringKey? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: systemImage)
                    .scaledFont(size: 18, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle {
                        Text(subtitle)
                            .scaledFont(size: 13, weight: .regular)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 52)
            .cardSurface(elevated: false)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .modifier(QuietRowHint(hint: hint))
    }
}

private struct QuietRowHint: ViewModifier {
    let hint: LocalizedStringKey?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let hint {
            content.accessibilityHint(Text(hint))
        } else {
            content
        }
    }
}
