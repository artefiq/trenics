import SwiftUI

/// Where an app row goes when tapped: the three analytics pages for that app.
/// Used by both the app list and the *Needs attention* card, so they behave
/// identically.
struct AppRowDestination: View {
    let app: AppItemModel
    let account: APIAccount?

    var body: some View {
        if let account {
            AnalyticsRootView(app: app.resource, account: account)
        }
    }
}
