// Sources/Features/Train/ExerciseImage.swift — exercise figure image with a neutral placeholder until the real pictures are bundled.
import SwiftUI
import UIKit

struct ExerciseImage: View {
    enum Kind: String, CaseIterable, Sendable {
        case icon
        case start
        case end
    }

    enum Source: Equatable, Sendable {
        case asset(String)
        case placeholder
    }

    let exerciseID: String
    var kind: Kind = .icon
    var cornerRadius: CGFloat = Theme.Radius.card

    /// Image name in the asset catalog, for example `barbell-back-squat-icon`.
    nonisolated static func imageName(exerciseID: String, kind: Kind) -> String {
        "\(exerciseID)-\(kind.rawValue)"
    }

    /// The real image when the asset catalog has it, otherwise the placeholder.
    @MainActor
    static func source(
        exerciseID: String,
        kind: Kind,
        exists: @MainActor (String) -> Bool = { UIImage(named: $0) != nil }
    ) -> Source {
        let name = imageName(exerciseID: exerciseID, kind: kind)
        return exists(name) ? .asset(name) : .placeholder
    }

    /// Asset names only use ASCII letters, digits and hyphens.
    nonisolated static func isValidAssetName(_ name: String) -> Bool {
        guard !name.isEmpty else { return false }
        return name.allSatisfy { character in
            guard character.isASCII else { return false }
            return character.isLetter || character.isNumber || character == "-"
        }
    }

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { proxy in
            let side = max(min(proxy.size.width, proxy.size.height), 1)
            let pixels = ThumbnailCache.bucket(side * displayScale)
            if case .asset(let name) = Self.source(exerciseID: exerciseID, kind: kind),
               let image = ThumbnailCache.shared.image(named: name, maxPixelSize: pixels) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            } else {
                placeholder(side: side)
            }
        }
    }

    private func placeholder(side: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Theme.track)
            .overlay {
                Image(systemName: "figure.strengthtraining.traditional")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Theme.textSecondary)
                    .padding(side * 0.2)
            }
            .accessibilityHidden(true)
    }
}

#Preview("Placeholder") {
    ExerciseImage(exerciseID: "barbell-back-squat", kind: .icon, cornerRadius: 12)
        .frame(width: 44, height: 44)
        .padding(Theme.Spacing.xl)
        .background(Theme.background)
        .preferredColorScheme(.dark)
}
