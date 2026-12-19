// Sources/DesignSystem/PrimaryButton.swift — full-width accent action button.
import SwiftUI

struct PrimaryButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    let action: () -> Void

    init(_ title: LocalizedStringKey, systemImage: String = "arrow.right", action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.s) {
                Text(title)
                Image(systemName: systemImage)
                    .scaledFont(size: 16, weight: .heavy)
                    .accessibilityHidden(true)
            }
            .scaledFont(size: 16, weight: .heavy)
            .tracking(0.8)
            .textCase(.uppercase)
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.accent)
            )
            .shadow(color: Theme.accentGlow, radius: 14, x: 0, y: 6)
        }
        .buttonStyle(PrimaryButtonStyle())
    }
}

private struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonPress(configuration: configuration)
    }
}

private struct PrimaryButtonPress: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let configuration: ButtonStyleConfiguration

    var body: some View {
        configuration.label
            .scaleEffect(Motion.pressScale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(Motion.resolved(Motion.snappy, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

#Preview("Light") {
    PrimaryButton("Log weight", systemImage: "scalemass") {}
        .padding(Theme.Spacing.xl)
        .background(Theme.background)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    PrimaryButton("Start workout", systemImage: "play.fill") {}
        .padding(Theme.Spacing.xl)
        .background(Theme.background)
        .preferredColorScheme(.dark)
}
