import Foundation

/// Turns chart data into the short fact lines an `ExplainerRow` hands to the model.
enum ExplainerFacts {
    /// Series are summarised rather than listed — a 90-day series would swamp
    /// the model's context and it only needs the shape.
    static func series(_ series: [TrendPoint]) -> String {
        guard !series.isEmpty else { return "no data" }
        let total = series.reduce(0) { $0 + $1.value }
        var parts = [
            "\(series.count) days",
            "total \(Int(total))",
            "average \(Int(total / Double(series.count)))",
            "first day \(Int(series.first?.value ?? 0))",
            "last day \(Int(series.last?.value ?? 0))"
        ]
        if let peak = series.max(by: { $0.value < $1.value }) {
            parts.append("peak \(Int(peak.value))")
        }
        return parts.joined(separator: ", ")
    }

    static func breakdown(_ items: [BreakdownItem]) -> String {
        guard !items.isEmpty else { return "no data" }
        let total = items.reduce(0) { $0 + $1.value }
        return items
            .map { "\($0.label) \(Int($0.value)) (\($0.share(of: total).percentFormatted))" }
            .joined(separator: ", ")
    }
}
