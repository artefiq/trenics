//
//  HeaderView.swift
//  Trenics
//
//  Created by Ahmad Taufiq Hidayat on 12/08/26.
//

import SwiftUI

struct HeaderView: View {
    let title: String
    let initials: String
    /// Must be the app's single store, not a fresh one. Creating one here gave
    /// ProfileView a different instance to mutate, so switching accounts there
    /// never reached the dashboard — the header and app list kept showing the
    /// previously selected account until the next launch.
    @ObservedObject var accountsStore: AccountsStore

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .accessibilityAddTraits(.isHeader)
                if accountsStore.selectedAccount?.isDemo == true {
                    DemoBadge()
                }
            }
            
            Spacer()
            
            NavigationLink {
                ProfileView(accountsStore: accountsStore)
            } label: {
                Text(initials)
                    .textCase(.uppercase)
                    .font(.title2)
                    // Two letters in a fixed circle: past this size they'd be cut off.
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .frame(width: 48, height: 48)
                    .background(Color("primaryPurple"))
                    .clipShape(Circle())
            }
            .buttonStyle(PlainButtonStyle())
            // The initials alone would be read letter by letter.
            .accessibilityLabel("Profile")
            .accessibilityHint("Switch accounts and change settings")
            .accessibilityShowsLargeContentViewer {
                Label("Profile", systemImage: "person.crop.circle")
            }
        }
    }
}

