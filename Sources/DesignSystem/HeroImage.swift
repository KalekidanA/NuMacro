// Sources/DesignSystem/HeroImage.swift — hero photo names, asset lookup and gradient fallback.
import NuMacroKit
import SwiftUI
import UIKit

enum HeroImage {
    /// Screens with their own hero photo.
    enum Screen: String, CaseIterable, Sendable {
        case today
        case train
        case eat
        case progress
    }

    /// Workout types a hero can show. `rest` is used when there is no next workout.
    enum WorkoutType: String, CaseIterable, Sendable {
        case push
        case pull
        case legs
        case upper
        case lower
        case fullBody = "fullbody"
        case cardio
        case rest
    }

    /// Whether the asset catalog has the photo, or the hero falls back to the gradient.
    enum Source: Equatable, Sendable {
        case asset(String)
        case fallback
    }

    /// Every asset name a hero can look up, once each.
    nonisolated static var allNames: [String] {
        Screen.allCases.map { name(for: $0) } + WorkoutType.allCases.map { name(for: $0) }
    }

    /// `hero-<screen>`, for example `hero-eat`.
    nonisolated static func name(for screen: Screen) -> String {
        "hero-\(screen.rawValue)"
    }

    /// `hero-<type>`, for example `hero-push`.
    nonisolated static func name(for type: WorkoutType) -> String {
        "hero-\(type.rawValue)"
    }

    /// The photo type for a program day.
    nonisolated static func workoutType(for kind: DayKind) -> WorkoutType {
        switch kind {
        case .push:
            .push
        case .pull:
            .pull
        case .legs:
            .legs
        case .upperA, .upperB:
            .upper
        case .lowerA, .lowerB:
            .lower
        case .fullBodyA, .fullBodyB, .fullBodyC:
            .fullBody
        }
    }

    /// The photo for the next workout, or the rest-day photo when there is none.
    nonisolated static func name(for dayKind: DayKind?) -> String {
        let type = dayKind.map { workoutType(for: $0) } ?? .rest
        return name(for: type)
    }

    /// Asset names only use ASCII letters, digits and hyphens.
    nonisolated static func isValidAssetName(_ name: String) -> Bool {
        guard !name.isEmpty else { return false }
        return name.allSatisfy { character in
            guard character.isASCII else { return false }
            return character.isLetter || character.isNumber || character == "-"
        }
    }

    /// The photo when the asset catalog has it, otherwise the gradient fallback.
    @MainActor
    static func source(
        for name: String,
        exists: @MainActor (String) -> Bool = { UIImage(named: $0) != nil }
    ) -> Source {
        guard isValidAssetName(name), exists(name) else { return .fallback }
        return .asset(name)
    }

    @MainActor
    static func source(
        for screen: Screen,
        exists: @MainActor (String) -> Bool = { UIImage(named: $0) != nil }
    ) -> Source {
        source(for: name(for: screen), exists: exists)
    }

    @MainActor
    static func source(
        for type: WorkoutType,
        exists: @MainActor (String) -> Bool = { UIImage(named: $0) != nil }
    ) -> Source {
        source(for: name(for: type), exists: exists)
    }

    /// The bundled photo, or nil when it is missing. A missing or odd name never crashes.
    @MainActor
    static func image(named name: String) -> UIImage? {
        guard isValidAssetName(name) else { return nil }
        return UIImage(named: name)
    }
}
