//
//  DashboardModel.swift
//  Trenics
//
//  Created by Ahmad Taufiq Hidayat on 12/08/26.
//

import SwiftUI

struct AppItemModel: Identifiable {
    /// The App Store Connect app id, so rows keep a stable identity across refreshes.
    let id: String
    let name: String
    let description: String
    let iconName: String
    /// The App Store Connect resource this row came from, so tapping the row
    /// can open analytics for it.
    let resource: AppResource

    /// Maps an app fetched from App Store Connect onto the dashboard's row model.
    /// The API exposes no description field, so the bundle id (or SKU) stands in
    /// as the secondary line.
    init(app: AppResource) {
        self.id = app.id
        self.name = app.attributes.name
        self.description = app.attributes.bundleId ?? app.attributes.sku ?? ""
        self.iconName = "circle.hexagongrid.fill"
        self.resource = app
    }
}
