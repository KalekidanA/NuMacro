// Sources/DesignSystem/Fonts.swift — Anton display font registration and helpers.
import CoreText
import SwiftUI
import UIKit

extension View {
    /// A system font at the design's point size that grows with Dynamic Type up to the largest accessibility sizes.
    func scaledFont(size: CGFloat, weight: Font.Weight = .regular) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight))
    }
}

private struct ScaledSystemFont: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let size: CGFloat
    let weight: Font.Weight

    func body(content: Content) -> some View {
        // Reading dynamicTypeSize makes the view redraw as soon as the text size changes.
        _ = dynamicTypeSize
        let scaled = UIFontMetrics.default.scaledValue(for: size)
        return content.font(.system(size: scaled, weight: weight))
    }
}

enum Fonts {
    static let anton = "Anton-Regular"

    /// Anton for hero titles, big numbers and record moments. Scales with Dynamic Type.
    static func display(size: CGFloat, relativeTo textStyle: Font.TextStyle = .largeTitle) -> Font {
        .custom(anton, size: size, relativeTo: textStyle)
    }

    /// Registers the bundled Anton font for this process. Safe to call more than once.
    static func register() {
        registerOnce
    }

    private static let registerOnce: Void = {
        let url = Bundle.main.url(forResource: anton, withExtension: "ttf")
            ?? Bundle.main.url(forResource: anton, withExtension: "ttf", subdirectory: "Fonts")
        guard let url else { return }
        _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()
}
