//
//  ProfileHeaderInfoView.swift
//  Trenics
//
//  Created by Ahmad Taufiq Hidayat on 13/08/26.
//

import SwiftUI

struct ProfileHeaderInfoView: View {
    let initials: String
    let name: String
    /// Shown under the name when known, such as "12 apps".
    let subtitle: String?
    let avatarColor: Color
    
    var body: some View {
        HStack() {
            Text(initials.uppercased())
                .font(.title2)
                // Two letters in a fixed circle: past this size they'd be cut off.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 56, height: 56)
                .background(Color.primaryPurple)
                .clipShape(Circle())
                .accessibilityHidden(true)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(Color.primary)
                
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundColor(.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            
            Spacer()
        }
    }
}
