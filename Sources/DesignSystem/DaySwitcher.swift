// Sources/DesignSystem/DaySwitcher.swift — previous/next day control shared by Eat and Plan.
import SwiftUI

struct DaySwitcher: View {
    let label: String
    var canGoBackward = true
    let canGoForward: Bool
    let onBackward: () -> Void
    let onForward: () -> Void
    @State private var selectionCount = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Button {
                onBackward()
                selectionCount += 1
            } label: {
                circle("chevron.left")
            }
            .buttonStyle(.plain)
            .disabled(!canGoBackward)
            .opacity(canGoBackward ? 1 : 0.35)
            .accessibilityLabel(Text("Previous day"))
            Spacer(minLength: 0)
            Text(verbatim: label)
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(reduceMotion ? .identity : .numericText())
                .motion(label)
            Spacer(minLength: 0)
            Button {
                onForward()
                selectionCount += 1
            } label: {
                circle("chevron.right")
            }
            .buttonStyle(.plain)
            .disabled(!canGoForward)
            .opacity(canGoForward ? 1 : 0.35)
            .accessibilityLabel(Text("Next day"))
        }
        .sensoryFeedback(.selection, trigger: selectionCount)
    }

    private func circle(_ systemImage: String) -> some View {
        Image(systemName: systemImage)
            .scaledFont(size: 15, weight: .bold)
            .foregroundStyle(Theme.textPrimary)
            .frame(width: 44, height: 44)
            .background(Circle().fill(Theme.surface))
            .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
    }
}
