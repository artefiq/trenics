//
//  OnboardingView.swift
//  Trenics
//

import SwiftUI

/// Shown whenever the app has no account to work with: on first launch, and
/// again after the last account is removed.
///
/// The last page offers two ways in: connecting a real API key, or trying the
/// app on sample data. Either one adds an account, and the app then swaps this
/// screen for the dashboard. Backing out of the key form returns here.
struct OnboardingView: View {
    @ObservedObject var accountsStore: AccountsStore

    @State private var page = 0
    @State private var isShowingCredentials = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let pages = OnboardingPage.all
    private var isLastPage: Bool { page == pages.count - 1 }

    var body: some View {
        NavigationStack {
            MainLayout {
                VStack(spacing: 0) {
                    TabView(selection: $page) {
                        ForEach(Array(pages.enumerated()), id: \.element.id) { index, item in
                            OnboardingPageView(page: item, isCurrent: page == index)
                                .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))

                    PrimaryButton(title: pages[page].buttonTitle) {
                        advance()
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 8)

                    // Always laid out, so the button and dots don't jump when
                    // the last page appears.
                    Button {
                        accountsStore.startDemo()
                    } label: {
                        Text("Try with sample data")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.accentText)
                            .minimumHitArea()
                    }
                    .padding(.top, 4)
                    .opacity(isLastPage ? 1 : 0)
                    .disabled(!isLastPage)
                    .accessibilityHidden(!isLastPage)

                    PageDots(count: pages.count, current: page)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                }
            }
            .navigationDestination(isPresented: $isShowingCredentials) {
                CredentialsView(accountsStore: accountsStore)
            }
        }
    }

    /// The new page's copy, since focus stays on the button that turned it.
    private func spokenPage(_ item: OnboardingPage) -> String {
        [item.title, item.highlight, item.subtitle].map { String(localized: $0) }.joined(separator: " ")
    }

    private func advance() {
        if page < pages.count - 1 {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { page += 1 }
            Announce.post(spokenPage(pages[page]))
        } else {
            isShowingCredentials = true
        }
    }
}

// MARK: - Page content

struct OnboardingPage: Identifiable, Equatable {
    let id: Int
    let imageName: String
    let title: LocalizedStringResource
    /// Rendered in the accent colour, on its own line.
    let highlight: LocalizedStringResource
    let subtitle: LocalizedStringResource
    let buttonTitle: LocalizedStringResource
    /// True when the highlight follows the title, false when it leads.
    let highlightTrails: Bool

    static let all: [OnboardingPage] = [
        OnboardingPage(
            id: 0,
            imageName: "Onboarding1",
            title: "All your app numbers",
            highlight: "in one place.",
            subtitle: "Impressions, retention, and reviews — updated for every app you own.",
            buttonTitle: "NEXT",
            highlightTrails: true
        ),
        OnboardingPage(
            id: 1,
            imageName: "Onboarding2",
            title: "Explained in",
            highlight: "plain English.",
            subtitle: "Every chart comes with a short answer to “what does it mean?”",
            buttonTitle: "NEXT",
            highlightTrails: true
        ),
        OnboardingPage(
            id: 2,
            imageName: "Onboarding3",
            title: "You’re",
            highlight: "all set!",
            subtitle: "Let’s turn your data into growth.",
            buttonTitle: "CONNECT API KEY",
            highlightTrails: false
        )
    ]
}

private struct OnboardingPageView: View {
    let page: OnboardingPage
    /// Drives the entrance animation, so it replays each time the page is
    /// scrolled back to rather than only on first build.
    let isCurrent: Bool

    @State private var hasAppeared = false
    @State private var isFloating = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Large text needs the whole page, so the illustration steps
                // aside and the copy scrolls if it still doesn't fit.
                ScrollView {
                    copy
                        .padding(.vertical, 24)
                }
                .scrollBounceBehavior(.basedOnSize)
            } else {
                illustratedLayout
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { if isCurrent { play() } }
        .onChange(of: isCurrent) { _, current in
            if current { play() } else { reset() }
        }
    }

    private var illustratedLayout: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            Image(page.imageName)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 260, maxHeight: 300)
                .scaleEffect(hasAppeared || reduceMotion ? 1 : 0.72)
                .opacity(hasAppeared ? 1 : 0)
                .rotationEffect(.degrees(hasAppeared || reduceMotion ? 0 : -8))
                // A slow drift once it has landed, so the illustration doesn't
                // sit completely dead on the screen.
                .offset(y: reduceMotion ? 0 : isFloating ? -8 : 8)
                .animation(
                    .easeInOut(duration: 2.4).repeatForever(autoreverses: true),
                    value: isFloating
                )
                .accessibilityHidden(true)

            Spacer(minLength: 24)

            copy

            Spacer(minLength: 0)
        }
    }

    private var copy: some View {
        VStack(spacing: 10) {
            Text(headline)
                .font(.title.bold())
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                // Joined with a space; the line break on screen reads as one word.
                .accessibilityLabel("\(String(localized: page.title)) \(String(localized: page.highlight))")
                .accessibilityAddTraits(.isHeader)

            Text(page.subtitle)
                .font(.subheadline)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8)
        }
        .opacity(hasAppeared ? 1 : 0)
        .offset(y: hasAppeared || reduceMotion ? 0 : 16)
    }

    /// Built as an AttributedString so the accent phrase can carry its own
    /// colour inside one centred, wrapping headline.
    private var headline: AttributedString {
        var lead = AttributedString(localized: page.title)
        lead.foregroundColor = .primary

        var separator = AttributedString(page.highlightTrails ? "\n" : " ")
        separator.foregroundColor = .primary

        var accent = AttributedString(localized: page.highlight)
        accent.foregroundColor = Color("primaryPurple")

        return lead + separator + accent
    }

    private func play() {
        // Reduce Motion keeps the fade and drops everything that moves.
        guard !reduceMotion else {
            withAnimation(.easeInOut(duration: 0.25)) { hasAppeared = true }
            return
        }
        withAnimation(.spring(response: 0.65, dampingFraction: 0.62)) {
            hasAppeared = true
        }
        isFloating = true
    }

    private func reset() {
        isFloating = false
        hasAppeared = false
    }
}

// MARK: - Dots

private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(index == current ? Color("primaryPurple") : Color.secondary.opacity(0.3))
                    .frame(width: 7, height: 7)
                    .animation(.easeInOut(duration: 0.2), value: current)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(current + 1) of \(count)")
    }
}
