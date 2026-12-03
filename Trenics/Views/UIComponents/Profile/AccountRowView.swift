//
//  AccountRow2View.swift
//  Trenics
//
//  Created by Ida Bagus Putu Ryan Paramasatya Putra on 14/08/26.
//

import SwiftUI

struct AccountRowView: View {
    let account: APIAccount
    let isSelected: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The badges sit side by side, or stack when large text leaves no room.
    private var badgeLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 6))
    }

    private var initials: String {
        let trimmedLabel = account.label
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let letters = trimmedLabel.prefix(2)

        return String(letters).uppercased()
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(initials)
                .font(.subheadline)
                // Two letters in a fixed circle: past this size they'd be cut off.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color("primaryPurple"))
                .clipShape(Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(account.label.isEmpty ? String(localized: "Unnamed Account") : account.label)
                    .font(.headline)
                    .foregroundStyle(.primary)

                badgeLayout {
                    // Spelled out rather than left to the checkmark alone,
                    // which people were not reading as "this one is in use".
                    if isSelected {
                        Text("Active")
                            .font(.caption2.bold())
                            .foregroundStyle(Color("primaryPurple"))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule().fill(Color("primaryPurple").opacity(0.15))
                            )
                            .fixedSize()
                    }

                    if account.isDemo {
                        DemoBadge()
                        Text("Sample data")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    } else {
                        Text(
                            account.issuerId.isEmpty
                            ? "No Issuer ID"
                            : "Issuer: \(account.issuerId)"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    }
                }
            }

            Spacer()

            Image(
                systemName: isSelected
                    ? "checkmark.circle.fill"
                    : "circle"
            )
            .foregroundStyle(
                isSelected
                    ? Color("primaryPurple")
                    : .gray.opacity(0.5)
            )
            .font(.title2)
        }
        .contentShape(Rectangle())
        .listRowBackground(
            isSelected
                ? Color.gray.opacity(0.1)
                : Color("cardBGColor")
        )
    }
}
