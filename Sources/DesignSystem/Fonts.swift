// Sources/DesignSystem/Fonts.swift — Anton display font registration and helpers.
import CoreText
import SwiftUI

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
