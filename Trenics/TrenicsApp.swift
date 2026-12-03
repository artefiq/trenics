//
//  TrenicsApp.swift
//  Trenics
//
//  Created by Ida Bagus Putu Ryan Paramasatya Putra on 11/08/26.
//

import SwiftUI

@main
struct TrenicsApp: App {
    @AppStorage("isDarkMode") private var isDarkMode = false
    @StateObject private var accountsStore = AccountsStore()

    var body: some Scene {
        WindowGroup {
            Group {
                // Onboarding until there's something to show: a real account
                // or the demo. Removing the last one comes back here.
                if accountsStore.accounts.isEmpty {
                    OnboardingView(accountsStore: accountsStore)
                } else {
                    DashboardView(accountsStore: accountsStore)
                }
            }
            .preferredColorScheme(isDarkMode ? .dark : .light)
            .task(priority: .background) {
                await AnalyticsCacheStore.shared.pruneExpired()
            }
        }
    }
}
