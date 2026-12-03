import UIKit

/// A light tap of feedback, used when switching accounts.
enum HapticManager {
    private static let generator = UIImpactFeedbackGenerator(style: .medium)

    static func prepare() {
        generator.prepare()
    }

    static func selectionChanged() {
        generator.impactOccurred()
        generator.prepare()
    }
}
