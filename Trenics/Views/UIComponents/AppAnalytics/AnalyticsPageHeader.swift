import SwiftUI

/// The range picker and "last updated" line at the top of every analytics page.
struct AnalyticsPageHeader: View {
    @Binding var range: AnalyticsTimeRange
    let lastUpdated: Date?
    let isLoading: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TimeRangePicker(range: $range)
            HStack {
                LastUpdatedLabel(date: lastUpdated)
                Spacer()
                if isLoading {
                    ProgressView().controlSize(.small)
                        .accessibilityLabel("Updating")
                }
            }
        }
    }
}
