//
//  DashboardView.swift
//  Trenics
//
//  Created by Ahmad Taufiq Hidayat on 12/08/26.
//

import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()
    @ObservedObject var accountsStore: AccountsStore

    var body: some View {
        NavigationStack {
            MainLayout {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        HeaderView(
                            title: accountsStore.selectedAccount.map { String(localized: "Hello, \($0.label)") }
                                ?? String(localized: "Welcome"),
                            initials: String(accountsStore.selectedAccount?.label.prefix(2) ?? "?"),
                            accountsStore: accountsStore
                        )

                        DashboardSearchBar(text: $viewModel.searchText)

                        overviewCard

                        attentionSection

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Your Apps")
                                .font(.title2.bold())
                                .accessibilityAddTraits(.isHeader)
                            if !viewModel.apps.isEmpty {
                                Text(viewModel.isLoadingMetrics
                                     ? String(localized: "Loading metrics \(viewModel.loadedMetricsCount) of \(viewModel.apps.count)")
                                     : updatedText)
                                    .font(.subheadline)
                                    .foregroundColor(.textSecondary)
                            }
                        }

                        appList
                    }
                    .padding(24)
                }
            }
            .task(id: accountsStore.selectedAccountId) {
                await viewModel.loadApps(using: accountsStore)
            }
            .refreshable {
                await viewModel.refresh(using: accountsStore)
            }
            .announcesLoading(
                viewModel.isLoadingApps || viewModel.isLoadingMetrics,
                finished: "Your apps are up to date",
                error: viewModel.appsError?.message
            )
        }
    }

    @ViewBuilder
    private var overviewCard: some View {
        if accountsStore.selectedAccount != nil, viewModel.appsError == nil {
            AccountOverviewCard(
                summary: viewModel.summary,
                insight: viewModel.summaryInsight,
                isLoading: viewModel.isLoadingSummary || viewModel.isLoadingApps,
                isGeneratingInsight: viewModel.isGeneratingSummaryInsight,
                insightUnavailableMessage: viewModel.insightUnavailableMessage
            )
        }
    }

    private var updatedText: String {
        guard let fetchedAt = viewModel.oldestMetricsFetchedAt else { return "" }
        if Date().timeIntervalSince(fetchedAt) < 60 { return String(localized: "Updated just now") }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        let relative = formatter.localizedString(for: fetchedAt, relativeTo: Date())
        return String(localized: "Updated \(relative)")
    }

    // MARK: Sections

    @ViewBuilder
    private var attentionSection: some View {
        if accountsStore.selectedAccount == nil || viewModel.appsError != nil {
            EmptyView()
        } else if let attention = viewModel.appNeedingAttention {
            NavigationLink {
                destination(forAppId: attention.id)
            } label: {
                NeedsAttentionCard(
                    metrics: attention,
                    account: accountsStore.selectedAccount,
                    // The flagged app's own glyph, so the card never names one
                    // app while picturing another.
                    iconName: viewModel.apps.first { $0.id == attention.id }?.iconName
                        ?? "circle.hexagongrid.fill"
                )
            }
            .buttonStyle(PlainButtonStyle())
        } else if viewModel.isLoadingMetrics || (!viewModel.apps.isEmpty && viewModel.metricsByApp.isEmpty) {
            NeedsAttentionPlaceholder(message: "Checking which app needs your attention…", isLoading: true)
        }
    }

    @ViewBuilder
    private var appList: some View {
        if let appsError = viewModel.appsError {
            ErrorStateView(error: appsError) {
                Task { await viewModel.refresh(using: accountsStore) }
            }
        } else if accountsStore.selectedAccount == nil {
            DashboardEmptyState(
                systemImage: "person.crop.circle.badge.plus",
                title: "No account yet",
                message: "Add an App Store Connect account from your profile to see your apps here."
            )
        } else if viewModel.isLoadingApps && viewModel.apps.isEmpty {
            DataLoadingView(symbol: "square.stack.3d.up.fill", text: "Loading your apps…")
        } else if viewModel.apps.isEmpty {
            DashboardEmptyState(
                systemImage: "square.stack.3d.up.slash",
                title: "No apps found",
                message: "This account has no apps in App Store Connect."
            )
        } else if viewModel.filteredApps.isEmpty {
            DashboardEmptyState(
                systemImage: "magnifyingglass",
                title: "No matches",
                message: "No app matches “\(viewModel.searchText)”."
            )
        } else {
            LazyVStack(spacing: 16) {
                ForEach(viewModel.filteredApps) { app in
                    NavigationLink {
                        AppRowDestination(app: app, account: accountsStore.selectedAccount)
                    } label: {
                        AppMetricCard(
                            app: app,
                            metrics: viewModel.metrics(for: app),
                            isLoading: viewModel.isLoadingMetrics && viewModel.metrics(for: app) == nil,
                            account: accountsStore.selectedAccount
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
    }

    @ViewBuilder
    private func destination(forAppId id: String) -> some View {
        if let app = viewModel.apps.first(where: { $0.id == id }) {
            AppRowDestination(app: app, account: accountsStore.selectedAccount)
        } else {
            EmptyView()
        }
    }
}

// MARK: - States

struct DashboardEmptyState: View {
    let systemImage: String
    let title: LocalizedStringResource
    let message: LocalizedStringResource

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text(title).font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(.footnote)
                .foregroundColor(.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

struct ErrorStateView: View {
    let error: UserFacingError
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text("Couldn't load your apps")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(error.message)
                .font(.footnote)
                .foregroundColor(.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            ErrorDetailsDisclosure(details: error.details, alignment: .center)
                .padding(.horizontal, 24)
            Button("Try Again", action: retry)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Color("primaryPurple"))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}
