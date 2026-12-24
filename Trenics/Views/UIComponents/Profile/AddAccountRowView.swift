//
//  AddAccountRowView.swift
//  Trenics
//
//  Created by Ahmad Taufiq Hidayat on 13/08/26.
//

import SwiftUI

struct AddAccountRowView: View {
    @ObservedObject var accountsStore: AccountsStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationLink {
            CredentialsView(accountsStore: accountsStore)
        } label: {
            HStack(spacing: 16) {
                // Decorative, and at accessibility sizes it would take the room
                // the label needs.
                if !dynamicTypeSize.isAccessibilitySize {
                    ZStack {
                        Circle()
                            .fill(Color.secondary.opacity(0.2))
                            .frame(width: 40, height: 40)

                        Image(systemName: "plus")
                            .foregroundColor(.blue)
                            .font(.body)
                            .bold()
                    }
                    .accessibilityHidden(true)
                }

                Text("Add another account")
                    .font(.body)
                    .foregroundColor(.linkText)
                    .bold()

                Spacer()
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
