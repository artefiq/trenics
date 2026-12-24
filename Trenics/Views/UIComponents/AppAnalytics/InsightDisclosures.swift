import SwiftUI

struct InsightDisclosure<Content: View>: View {
    let title: LocalizedStringResource
    let systemImage: String
    let tint: Color
    var startsExpanded: Bool = false
    /// While true the open block shows a loader; VoiceOver hears when it ends.
    var isLoading: Bool = false

    @State private var isExpanded: Bool?

    @ViewBuilder var content: Content

    private var expanded: Bool { isExpanded ?? startsExpanded }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { isExpanded = !expanded }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: systemImage)
                        .font(.subheadline)
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                        .foregroundStyle(.textSecondary)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")

            if expanded {
                VStack(alignment: .leading, spacing: 14) {
                    content
                    OnDeviceBadge()
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: isLoading) { wasLoading, isLoading in
            guard wasLoading, !isLoading, expanded else { return }
            Announce.post(String(localized: "\(String(localized: title)) ready"))
        }
        .background(RoundedRectangle(cornerRadius: 14).fill(tint.opacity(0.07)))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1)
        )
    }
}

/// "Summary" — what the numbers show, as numbered findings.
struct AISummaryDisclosure: View {
    let findings: [InsightFinding]
    var isLoading: Bool = false
    var unavailableMessage: String?

    var body: some View {
        InsightDisclosure(
            title: "Summary",
            systemImage: "wand.and.sparkles.inverse",
            tint: Color("primaryPurple"),
            isLoading: isLoading
        ) {
            if isLoading {
                AIThinkingBlock(style: .insight, text: "Reading your numbers…")
            } else if findings.isEmpty {
                (unavailableMessage.map { Text($0) } ?? Text("Not enough data to summarise this period yet."))
                    .font(.callout)
                    .foregroundStyle(.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(Array(findings.enumerated()), id: \.element.id) { index, finding in
                    if index > 0 { Divider() }
                    NumberedItem(index: index + 1, title: finding.title) {
                        ForEach(finding.points, id: \.self) { point in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("•").foregroundStyle(.textSecondary)
                                    .accessibilityHidden(true)
                                Text(point)
                                    .font(.subheadline)
                                    .foregroundStyle(.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if !finding.plainMeaning.isEmpty {
                            // The point of this line is that it carries no
                            // jargon, so it is set apart from the observations.
                            Text(Self.simpleTerms(finding.plainMeaning))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }
                    }
                }
            }
        }
    }
}

/// "Next Step" — what to do about it, as numbered actions.
extension AISummaryDisclosure {
    /// Built as an AttributedString so the label and the sentence can carry
    /// different styling within one wrapping paragraph.
    fileprivate static func simpleTerms(_ meaning: String) -> AttributedString {
        var label = AttributedString("In simple terms: ")
        label.font = .subheadline.bold()
        var body = AttributedString(meaning)
        body.font = .subheadline.italic()
        return label + body
    }
}

struct AINextStepDisclosure: View {
    let actions: [InsightAction]
    var isLoading: Bool = false

    var body: some View {
        InsightDisclosure(
            title: "Next Step",
            systemImage: "lightbulb.fill",
            tint: .orange,
            isLoading: isLoading
        ) {
            if isLoading {
                AIThinkingBlock(style: .action, text: "Working out what to do…")
            } else if actions.isEmpty {
                Text("No recommendation for this period.")
                    .font(.callout)
                    .foregroundStyle(.textSecondary)
            } else {
                ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                    if index > 0 { Divider() }
                    NumberedItem(index: index + 1, title: action.title) {
                        // Steps rather than a paragraph: the point of this block
                        // is that it can be worked through, not just read.
                        ForEach(Array(action.steps.enumerated()), id: \.offset) { step, text in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("•")
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundStyle(.textSecondary)
                                    .accessibilityHidden(true)
                                Text(text)
                                    .font(.subheadline)
                                    .foregroundStyle(.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// A numbered heading with its supporting lines indented underneath.
private struct NumberedItem<Content: View>: View {
    let index: Int
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(index).")
                .font(.subheadline.bold())
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.subheadline.bold())
                    .fixedSize(horizontal: false, vertical: true)
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
