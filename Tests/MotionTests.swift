// Tests/MotionTests.swift — shared motion constants and Reduce Motion helpers.
import CoreGraphics
import Testing
@testable import NuMacro

@MainActor
struct MotionTests {
    @Test func springsMatchSpec() {
        #expect(Motion.snappySeconds == 0.25)
        #expect(Motion.smoothSeconds == 0.35)
    }

    @Test func pressScaleUsesSmallScaleNormallyAndNoneWithReduceMotion() {
        #expect(Motion.pressScale(isPressed: true, reduceMotion: false) == 0.98)
        #expect(Motion.pressScale(isPressed: false, reduceMotion: false) == 1)
        #expect(Motion.pressScale(isPressed: true, reduceMotion: true) == 1)
    }

    @Test func resolvedReturnsFadeWithReduceMotion() {
        #expect(Motion.resolved(Motion.snappy, reduceMotion: true) == Motion.fade)
        #expect(Motion.resolved(Motion.smooth, reduceMotion: false) == Motion.smooth)
    }
}
