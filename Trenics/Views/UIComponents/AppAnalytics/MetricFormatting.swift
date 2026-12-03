import SwiftUI

extension Double {
    /// The unit is chosen after rounding, so 999,999 shows as `1.0M`, not `1000.0K`.
    var compactFormatted: String {
        let magnitude = abs(self)
        if magnitude < 10, self != self.rounded() {
            return String(format: "%.1f", self)
        }
        if magnitude.rounded() < 1_000 {
            return String(format: "%.0f", self)
        }
        for (size, suffix) in [(1_000.0, "K"), (1_000_000.0, "M")]
        where (magnitude / size * 10).rounded() / 10 < 1_000 {
            return String(format: "%.1f", self / size) + suffix
        }
        return String(format: "%.1f", self / 1_000_000_000) + "B"
    }

    var percentFormatted: String { String(format: "%.1f%%", self * 100) }
}
