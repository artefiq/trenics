import SwiftUI
import Charts

struct CrashChart: View {
    let points: [TrendPoint]

    var body: some View {
        Chart(points) { point in
            BarMark(
                x: .value("Date", point.date),
                y: .value("Crashes", point.value)
            )
            .foregroundStyle(.red.opacity(0.7))
        }
        .frame(height: 160)
    }
}
