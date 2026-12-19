// Sources/DesignSystem/HeroHeader.swift — photo-led hero with fallback gradient and dark overlay.
import SwiftUI
import UIKit

/// Downsampled image cache for hero photos, body maps and exercise thumbnails. Keyed by name and pixel size.
@MainActor
final class ThumbnailCache {
    static let shared = ThumbnailCache()
    private let cache = NSCache<NSString, UIImage>()

    /// Rounded pixel size buckets so small layout changes share one cached image.
    static func bucket(_ pixels: CGFloat) -> Int {
        guard pixels > 0 else { return 64 }
        return max(64, Int((pixels / 64).rounded(.up)) * 64)
    }

    static func key(name: String, maxPixelSize: Int) -> NSString {
        "\(name)#\(maxPixelSize)" as NSString
    }

    /// The named asset scaled so its longest side fits `maxPixelSize`, cached. Nil when missing.
    func image(named name: String, maxPixelSize: Int) -> UIImage? {
        guard HeroImage.isValidAssetName(name) else { return nil }
        let key = Self.key(name: name, maxPixelSize: maxPixelSize)
        if let cached = cache.object(forKey: key) { return cached }
        guard let full = UIImage(named: name) else { return nil }
        let side = CGFloat(maxPixelSize)
        let thumbnail = full.preparingThumbnail(of: CGSize(width: side, height: side)) ?? full
        cache.setObject(thumbnail, forKey: key)
        return thumbnail
    }
}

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
    @Environment(\.displayScale) private var displayScale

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
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            if let badge {
                Text(badge)
                    .scaledFont(size: 12, weight: .bold)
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
                    .scaledFont(size: 15, weight: .medium)
                    .foregroundStyle(Theme.heroText.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.xl + overlap)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Grow past the design height when large text needs the room.
        .frame(minHeight: height, alignment: .bottom)
        .background {
            ZStack {
                background
                Theme.heroOverlay
            }
        }
        .clipped()
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var background: some View {
        GeometryReader { proxy in
            let pixels = ThumbnailCache.bucket(max(proxy.size.width, proxy.size.height) * displayScale)
            if let uiImage = resolvedImage(pixelSize: pixels) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Theme.heroFallback
            }
        }
    }

    /// The first bundled photo among the names, downsampled for the hero size, or nil so the gradient shows.
    private func resolvedImage(pixelSize: Int) -> UIImage? {
        for name in [imageName, fallbackImageName].compactMap({ $0 }) {
            if let image = ThumbnailCache.shared.image(named: name, maxPixelSize: pixelSize) { return image }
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
