//
//  ProfileView.swift
//  Trenics
//
//  Created by Ahmad Taufiq Hidayat on 13/08/26.
//

import SwiftUI
internal import Combine

// MARK: - MAIN VIEW
struct ProfileView: View {
    @AppStorage("isDarkMode") private var isDarkMode = false
    @ObservedObject var accountsStore: AccountsStore

    /// Name of the account just switched to, shown briefly then cleared.
    @State private var switchedToName: String?
    @State private var accountToEdit: APIAccount?
    @State private var accountToDelete: APIAccount?
    @State private var deleteError: String?
    @State private var isConfirmingLogOut = false
    @State private var bannerDismissTask: Task<Void, Never>?
    
    var body: some View {
        MainLayout {
            List {
                Section {
                    if accountsStore.accounts.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "person.crop.circle.badge.plus")
                                .font(.title2)
                                .foregroundStyle(Color("primaryPurple"))
                                .accessibilityHidden(true)

                            Text("No accounts yet")
                                .font(.headline)

                            Text("Add your first App Store Connect account to start viewing your app statistics.")
                                .font(.caption)
                                .foregroundStyle(.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .listRowBackground(Color("cardBGColor"))
                    } else {
                        ForEach(accountsStore.accounts) { account in
                            AccountRowView(
                                account: account,
                                isSelected: accountsStore.selectedAccountId == account.id
                            )
                            .onTapGesture {
                                select(account)
                            }
                            // A tap gesture alone isn't a button to VoiceOver.
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(
                                accountsStore.selectedAccountId == account.id ? [.isButton, .isSelected] : .isButton
                            )
                            .accessibilityHint("Switches to this account")
                            .accessibilityAction { select(account) }
                            // Swipe rather than always-visible buttons, so the
                            // row looks exactly as it did before. The demo is
                            // read-only, so it has none; it's left from below.
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if !account.isDemo {
                                    Button(role: .destructive) {
                                        accountToDelete = account
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }

                                    Button {
                                        accountToEdit = account
                                    } label: {
                                        Label("Edit", systemImage: "pencil")
                                    }
                                    .tint(Color("primaryPurple"))
                                }
                            }
                        }
                    }

                } header: {
                    VStack(alignment: .leading, spacing: 16) {

                        ProfileHeaderInfoView(
                            initials: String(accountsStore.selectedAccount?.label.prefix(2) ?? "?"),
                            name: accountsStore.selectedAccount?.label ?? String(localized: "No account connected"),
                            subtitle: appCountText,
                            avatarColor: Color("primaryPurple")
                        )

                        ViewThatFits(in: .horizontal) {
                            HStack {
                                accountsTitle
                                Spacer()
                                accountsHint
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                accountsTitle
                                accountsHint
                            }
                        }
                    }
                    .textCase(nil)
                    .padding(.horizontal, -12)
                    .padding(.bottom, 8)
                }
                .listRowBackground(Color("cardBGColor"))
                
                Section {
                    PreferenceToggleRowView(
                        title: "Dark Mode",
                        iconName: isDarkMode ? "sun.max.fill":"moon.stars.fill",
                        iconColor: isDarkMode ? Color.orange : Color("primaryPurple"),
                        isOn: $isDarkMode
                    )
                } header: {
                    Text("Preferences")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                        .textCase(nil)
                        .padding(.horizontal, -12)
                        .padding(.bottom, 8)
                }
                .listRowBackground(Color("cardBGColor"))

                // Sign-in actions kept apart from the account list: adding and
                // logging out change *which* accounts exist, while the rows
                // above only change which one is in use.
                Section {
                    AddAccountRowView(accountsStore: accountsStore)

                    if let selected = accountsStore.selectedAccount {
                        Button {
                            if selected.isDemo {
                                leaveDemo()
                            } else {
                                isConfirmingLogOut = true
                            }
                        } label: {
                            HStack(spacing: 16) {
                                ZStack {
                                    Circle()
                                        .fill(Color.red.opacity(0.12))
                                        .frame(width: 40, height: 40)

                                    Image(systemName: "rectangle.portrait.and.arrow.right")
                                        .foregroundColor(.red)
                                        .font(.body)
                                        .bold()
                                }
                                .accessibilityHidden(true)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(selected.isDemo ? "Leave Demo" : "Log Out")
                                        .font(.body)
                                        .fontWeight(.bold)
                                        .foregroundColor(.negativeText)
                                    Text(selected.isDemo
                                         ? String(localized: "Remove the sample data")
                                         : selected.label.isEmpty ? String(localized: "Unnamed Account") : selected.label)
                                        .font(.caption)
                                        .foregroundStyle(.textSecondary)
                                }

                                Spacer()
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Sign In & Out")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                        .textCase(nil)
                        .padding(.horizontal, -12)
                        .padding(.bottom, 8)
                }
                .listRowBackground(Color("cardBGColor"))
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 8)
        }
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .top) {
            if let switchedToName {
                AccountSwitchBanner(accountName: switchedToName)
            }
        }
        .navigationDestination(item: $accountToEdit) { account in
            CredentialsView(accountsStore: accountsStore, existingAccount: account)
        }
        .confirmationDialog(
            "Delete \(accountToDelete?.label ?? "this account")?",
            isPresented: Binding(
                get: { accountToDelete != nil },
                set: { if !$0 { accountToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Account", role: .destructive) {
                if let accountToDelete {
                    delete(accountToDelete)
                }
                accountToDelete = nil
            }
            Button("Cancel", role: .cancel) { accountToDelete = nil }
        } message: {
            Text("Its API key will be removed from this device. Your apps and data in App Store Connect are not affected.")
        }
        .confirmationDialog(
            "Log out of \(accountsStore.selectedAccount?.label ?? "this account")?",
            isPresented: $isConfirmingLogOut,
            titleVisibility: .visible
        ) {
            Button("Log Out", role: .destructive) { logOutSelected() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Its API key will be removed from this device. You can add it again at any time.")
        }
        .alert(
            "Couldn't remove the account",
            isPresented: Binding(
                get: { deleteError != nil },
                set: { if !$0 { deleteError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { deleteError = nil }
        } message: {
            Text(deleteError ?? "")
        }
        .onDisappear { bannerDismissTask?.cancel() }
    }

    /// "12 apps" once the dashboard has loaded the selected account's apps;
    /// hidden until then rather than showing a placeholder.
    private var accountsTitle: some View {
        Text("Accounts")
            .font(.title3)
            .fontWeight(.bold)
            .foregroundColor(.primary)
            .accessibilityAddTraits(.isHeader)
    }

    private var accountsHint: some View {
        Text("Tap to change")
            // The rows already say what activating them does.
            .accessibilityHidden(true)
            .font(.footnote)
            .foregroundColor(.textSecondary)
    }

    private var appCountText: String? {
        guard let id = accountsStore.selectedAccountId,
              let count = accountsStore.appCounts[id] else { return nil }
        return count == 1 ? String(localized: "1 app") : String(localized: "\(count) apps")
    }

    // MARK: Actions

    private func select(_ account: APIAccount) {
        guard accountsStore.selectedAccountId != account.id else { return }
        accountsStore.selectedAccountId = account.id
        HapticManager.selectionChanged()
        showBanner(for: account.label.isEmpty ? "Unnamed Account" : account.label)
    }

    /// Returns false, after showing why, when the key couldn't be removed.
    @discardableResult
    private func delete(_ account: APIAccount) -> Bool {
        do {
            try accountsStore.deleteAccount(account)
            return true
        } catch {
            deleteError = "Its API key couldn't be removed from the Keychain, so the account was kept. (\(error.localizedDescription))"
            return false
        }
    }

    private func logOutSelected() {
        guard let current = accountsStore.selectedAccount, delete(current) else { return }
        // Deleting the selected account promotes the next one, so say which,
        // rather than leaving the header to change silently again.
        if let next = accountsStore.selectedAccount {
            showBanner(for: next.label.isEmpty ? "Unnamed Account" : next.label)
        }
    }

    private func leaveDemo() {
        accountsStore.leaveDemo()
        if let next = accountsStore.selectedAccount {
            showBanner(for: next.label.isEmpty ? "Unnamed Account" : next.label)
        }
    }

    private func showBanner(for name: String) {
        bannerDismissTask?.cancel()
        Announce.post(String(localized: "Now using \(name)"))
        withAnimation(.easeOut(duration: 0.25)) { switchedToName = name }
        bannerDismissTask = Task {
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) { switchedToName = nil }
        }
    }
}

// MARK: - PREVIEW
// DEBUG only, like `AccountsStore.inMemory` it uses.
#if DEBUG
#Preview {
    NavigationStack {
        ProfileView(accountsStore: .inMemory())
    }
}
#endif
