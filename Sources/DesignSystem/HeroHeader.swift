// Sources/DesignSystem/HeroHeader.swift — photo-led hero with fallback gradient and dark overlay.
import SwiftUI
import UIKit

struct HeroHeader: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var badge: LocalizedStringKey?
    var imageName: String?
    /// Shown when the main photo is missing, for example the screen photo when the workout photo isn't bundled.
    var fallbackImageName: String?
    var height: CGFloat
    /// How much of the hero's bottom edge a sheet covers (screens pull the sheet up by `Theme.Radius.sheet`).
    /// The text is lifted by this much so the subtitle is never hidden under the sheet.
    var overlap: CGFloat

    init(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        badge: LocalizedStringKey? = nil,
        imageName: String? = nil,
        fallbackImageName: String? = nil,
        height: CGFloat = 300,
        overlap: CGFloat = 0
    ) {
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self.imageName = imageName
        self.fallbackImageName = fallbackImageName
        self.height = height
        self.overlap = overlap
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
            .padding(.bottom, Theme.Spacing.xl + overlap)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: height)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var background: some View {
        if let uiImage = resolvedImage {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else {
            Theme.heroFallback
        }
    }

    /// The first bundled photo among the names, or nil so the gradient shows.
    private var resolvedImage: UIImage? {
        for name in [imageName, fallbackImageName].compactMap({ $0 }) {
            if let image = HeroImage.image(named: name) { return image }
        }
        return nil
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
