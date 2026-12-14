import SwiftUI
import Testing
@testable import NeedlbarApp

@Suite("MotionPolicy")
struct MotionPolicyTests {
    @Test func reduceMotionDropsTheAnimation() {
        #expect(MotionPolicy.animation(.easeInOut(duration: 0.2), reduceMotion: true) == nil)
        #expect(MotionPolicy.animation(.default, reduceMotion: true) == nil)
    }

    @Test func withoutReduceMotionTheAnimationPassesThroughUnchanged() {
        let animation = Animation.easeOut(duration: 0.3)
        #expect(MotionPolicy.animation(animation, reduceMotion: false) == animation)
    }
}
