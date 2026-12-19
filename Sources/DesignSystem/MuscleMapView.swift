// Sources/DesignSystem/MuscleMapView.swift — body map with coloured muscle masks, front and back side by side.
//
// 1. Objective: see which muscles an exercise works on the front and back of the body.
// 2. Most important: the highlighted muscles on the grey anatomy drawing.
// 3. Primary action: none; this is a read-only figure shown inside a card.
// 4. Removed: muscle labels on the drawing; the legend beside it names the muscles.
// 5. Feedback: each muscle shape fills with the colour passed in for its group.
import NuMacroKit
import SwiftUI
import UIKit

struct MuscleMapView: View {
    enum Side: String, CaseIterable, Sendable {
        case front, back
    }

    /// Primary muscle highlight #FF5A1F (plan 2.15).
    nonisolated static let primaryColor = Theme.musclePrimary
    /// Secondary muscle highlight #FFBB95 (plan 2.15).
    nonisolated static let secondaryColor = Theme.muscleSecondary

    /// Muscle groups that have a mask on each view, in `MuscleGroup.allCases` order.
    nonisolated static let groupsBySide: [Side: [MuscleGroup]] = [
        .front: [.chest, .shoulders, .back, .biceps, .core, .quads, .calves],
        .back: [.shoulders, .back, .triceps, .glutes, .hamstrings, .calves]
    ]

    let sex: Sex
    let view: Side
    let colors: [MuscleGroup: Color]

    // MARK: Names

    nonisolated static func baseName(sex: Sex, view: Side) -> String {
        "musclemap-\(sex.rawValue)-\(view.rawValue)"
    }

    nonisolated static func maskName(sex: Sex, view: Side, group: MuscleGroup) -> String {
        "\(baseName(sex: sex, view: view))-\(group.rawValue)"
    }

    /// Every mask asset name for a sex, both views.
    nonisolated static func maskNames(sex: Sex) -> [String] {
        Side.allCases.flatMap { side in
            groups(on: side).map { maskName(sex: sex, view: side, group: $0) }
        }
    }

    nonisolated static func groups(on side: Side) -> [MuscleGroup] {
        MuscleGroup.allCases.filter { groupsBySide[side, default: []].contains($0) }
    }

    // MARK: Colours

    /// Colours for a primary muscle and its secondary muscles. The primary wins if listed twice.
    static func colors(primary: MuscleGroup, secondary: [MuscleGroup]) -> [MuscleGroup: Color] {
        var result: [MuscleGroup: Color] = [:]
        for group in secondary where group != primary {
            result[group] = secondaryColor
        }
        result[primary] = primaryColor
        return result
    }

    static func colors(for exercise: Exercise) -> [MuscleGroup: Color] {
        colors(primary: exercise.primary, secondary: exercise.secondary)
    }

    private var shownGroups: [MuscleGroup] {
        Self.groups(on: view).filter { colors[$0] != nil }
    }

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { proxy in
            // The drawings are 1:2, so the longest side in pixels is twice the width.
            let pixels = ThumbnailCache.bucket(max(proxy.size.width, 1) * displayScale * 2)
            ZStack {
                if let base = ThumbnailCache.shared.image(
                    named: Self.baseName(sex: sex, view: view), maxPixelSize: pixels
                ) {
                    Image(uiImage: base)
                        .resizable()
                        .scaledToFit()
                } else {
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(Theme.track)
                }
                ForEach(shownGroups, id: \.self) { group in
                    if let color = colors[group],
                       let mask = ThumbnailCache.shared.image(
                           named: Self.maskName(sex: sex, view: view, group: group), maxPixelSize: pixels
                       ) {
                        Image(uiImage: mask)
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(color)
                            .blendMode(.multiply)
                    }
                }
            }
        }
        .aspectRatio(CGSize(width: 600, height: 1200), contentMode: .fit)
        .compositingGroup()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(view == .front ? Text("Front view") : Text("Back view"))
    }
}

/// Front and back body maps side by side with the same colours.
struct MuscleMapPair: View {
    let sex: Sex
    let colors: [MuscleGroup: Color]

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            column(.front, title: Text("Front"))
            column(.back, title: Text("Back"))
        }
    }

    private func column(_ side: MuscleMapView.Side, title: Text) -> some View {
        VStack(spacing: Theme.Spacing.xs) {
            MuscleMapView(sex: sex, view: side, colors: colors)
            title
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview("Map pair") {
    MuscleMapPair(
        sex: .male,
        colors: MuscleMapView.colors(primary: .quads, secondary: [.glutes, .core])
    )
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
}
