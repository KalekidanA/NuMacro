// Sources/DesignSystem/Motion.swift — shared springs, transitions and symbol feedback, with Reduce Motion fades.
import SwiftUI

/// Shared motion: quick springs for card and value changes, fades only when Reduce Motion is on.
enum Motion {
    /// 0.25 s spring for buttons, cards and small state changes.
    static let snappy = Animation.spring(response: 0.25, dampingFraction: 0.85)
    /// 0.35 s spring for sheets, tab content and larger transitions.
    static let smooth = Animation.spring(response: 0.35, dampingFraction: 0.9)
    /// Opacity-only fade used when Reduce Motion is on.
    static let fade = Animation.easeInOut(duration: 0.2)

    /// Response times in seconds, as written in the design spec.
    static let snappySeconds = 0.25
    static let smoothSeconds = 0.35

    /// The spring to use, or a plain fade when Reduce Motion is on.
    static func resolved(_ animation: Animation = snappy, reduceMotion: Bool) -> Animation {
        reduceMotion ? fade : animation
    }

    /// Transition for appearing content: a small fade and scale, or fade only with Reduce Motion.
    static func transition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.98))
    }

    /// Press scale for buttons: slightly smaller while pressed, none with Reduce Motion.
    static func pressScale(isPressed: Bool, reduceMotion: Bool) -> CGFloat {
        isPressed && !reduceMotion ? 0.98 : 1
    }

    /// Runs a state change with the shared spring, or a fade with Reduce Motion.
    @MainActor
    static func run(_ animation: Animation = snappy, reduceMotion: Bool, _ changes: () -> Void) {
        withAnimation(resolved(animation, reduceMotion: reduceMotion), changes)
    }
}

extension View {
    /// Animates changes of `value` with a shared spring (fade only under Reduce Motion).
    func motion<V: Equatable>(_ value: V, _ animation: Animation = Motion.snappy) -> some View {
        modifier(MotionAnimation(value: value, animation: animation))
    }

    /// A bouncing SF Symbol, off under Reduce Motion.
    func bounceSymbol<V: Equatable>(value: V) -> some View {
        modifier(BounceSymbol(value: value))
    }
}

private struct MotionAnimation<V: Equatable>: ViewModifier {
    let value: V
    let animation: Animation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(Motion.resolved(animation, reduceMotion: reduceMotion), value: value)
    }
}

private struct BounceSymbol<V: Equatable>: ViewModifier {
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .symbolEffect(.bounce, options: .nonRepeating, value: value)
            .symbolEffectsRemoved(reduceMotion)
    }
}
