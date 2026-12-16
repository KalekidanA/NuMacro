// Sources/DesignSystem/HeroHeader.swift — photo-led hero with fallback gradient and dark overlay.
import SwiftUI
import UIKit

struct HeroHeader: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var badge: LocalizedStringKey?
    var imageName: String?
    var height: CGFloat

    init(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        badge: LocalizedStringKey? = nil,
        imageName: String? = nil,
        height: CGFloat = 300
    ) {
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self.imageName = imageName
        self.height = height
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            background
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            Theme.heroOverlay
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                if let badge {
                    Text(badge)
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.0)
                        .textCase(.uppercase)
                        .foregroundStyle(Theme.heroText)
                        .padding(.horizontal, Theme.Spacing.m)
                        .padding(.vertical, Theme.Spacing.xs + 2)
                        .background(.ultraThinMaterial, in: Capsule())
                        .background(Theme.glassFill, in: Capsule())
                        .overlay(Capsule().stroke(Theme.glassBorder, lineWidth: 1))
                }
                Text(title)
                    .font(Fonts.display(size: 42, relativeTo: .largeTitle))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.heroText)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.heroText.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.bottom, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: height)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var background: some View {
        if let imageName, let uiImage = UIImage(named: imageName) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else {
            Theme.heroFallback
        }
    }
}

#Preview("Light") {
    HeroHeader(title: "Push day", subtitle: "Chest, shoulders and triceps", badge: "Day 12")
        .background(Theme.background)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    HeroHeader(title: "Push day", subtitle: "Chest, shoulders and triceps", badge: "Day 12")
        .background(Theme.background)
        .preferredColorScheme(.dark)
}
