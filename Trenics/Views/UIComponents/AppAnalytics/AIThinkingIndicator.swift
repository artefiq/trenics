//
//  AIThinkingIndicator.swift
//  Trenics
//

import SwiftUI

// MARK: - AI

/// Shown while the on-device model is composing something. A plain spinner
/// reads as "fetching data"; this reads as "thinking", which is the difference
/// that matters here.
struct AIThinkingIndicator: View {
    enum Style {
        /// Summaries, explanations, themes.
        case insight
        /// Recommended next steps.
        case action

        var centerSymbol: String {
            switch self {
            case .insight: return "sparkle"
            case .action: return "lightbulb.fill"
            }
        }

        var tint: Color {
            switch self {
            case .insight: return Color("primaryPurple")
            case .action: return .orange
            }
        }

        var palette: [Color] {
            switch self {
            case .insight:
                return [Color("primaryPurple"), Color("primaryPurple").opacity(0.55), .indigo]
            case .action:
                return [.orange, .orange.opacity(0.55), Color(hex: 0xF5A524)]
            }
        }
    }

    var style: Style = .insight
    var size: CGFloat = 34

    var body: some View {
        OrbitLoader(
            centerSymbol: style.centerSymbol,
            satellites: [
                OrbitSatellite("sparkle"),
                OrbitSatellite(rocketFacingTravel: true),
                OrbitSatellite("sparkle")
            ],
            tint: style.tint,
            palette: style.palette,
            size: size,
            rotatesCenter: style == .insight
        )
        // Pure animation; the text beside it says what's happening.
        .accessibilityHidden(true)
    }
}

/// Indicator and text side by side, for a single row inside a card.
struct AIThinkingRow: View {
    var style: AIThinkingIndicator.Style = .insight
    let text: LocalizedStringResource

    var body: some View {
        HStack(spacing: 10) {
            AIThinkingIndicator(style: style, size: 30)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.textSecondary)
            Spacer(minLength: 0)
        }
    }
}

/// Indicator above its text, centred and larger. Used where the block has room
/// and the wait is the only thing in it.
struct AIThinkingBlock: View {
    var style: AIThinkingIndicator.Style = .insight
    let text: LocalizedStringResource

    var body: some View {
        VStack(spacing: 12) {
            AIThinkingIndicator(style: style, size: 76)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }
}

// MARK: - Data

/// The same orbit for waits that are a network fetch rather than the model
/// composing an answer. Dots instead of sparkles, and a symbol for whatever is
/// being fetched, so it doesn't claim to be doing something it isn't.
struct DataLoadingView: View {
    let symbol: String
    let text: LocalizedStringResource
    var size: CGFloat = 76

    var body: some View {
        VStack(spacing: 12) {
            OrbitLoader(
                centerSymbol: symbol,
                satellites: [OrbitSatellite("circle.fill")],
                tint: Color("primaryPurple"),
                palette: [
                    Color("primaryPurple"),
                    Color("primaryPurple").opacity(0.5),
                    .indigo.opacity(0.7)
                ],
                size: size,
                satelliteScale: 0.4,
                radiusScale: 1.15
            )
            .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}
