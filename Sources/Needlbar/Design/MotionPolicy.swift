import SwiftUI

/// One rule for motion that is not essential: with Reduce Motion on, a change
/// happens at once instead of animating.
enum MotionPolicy {
    /// The animation to run, or nil (no animation) when Reduce Motion is on.
    static func animation(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}
