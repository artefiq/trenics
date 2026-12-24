//
//  CredentialsView.swift
//  Trenics
//
//  Created by Ida Bagus Putu Ryan Paramasatya Putra on 14/08/26.
//

import SwiftUI
import UniformTypeIdentifiers

struct CredentialsView: View {
    @ObservedObject var accountsStore: AccountsStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let existingAccount: APIAccount?

    @State private var label: String
    @State private var issuerId: String
    @State private var keyId: String
    @State private var privateKeyPEM: String

    @State private var isImporterPresented = false
    @State private var isGuidePresented = false
    @State private var statusMessage: String?
    @State private var errorMessage: String?

    init(
        accountsStore: AccountsStore,
        existingAccount: APIAccount? = nil
    ) {
        self.accountsStore = accountsStore
        self.existingAccount = existingAccount

        _label = State(initialValue: existingAccount?.label ?? "")
        _issuerId = State(initialValue: existingAccount?.issuerId ?? "")
        _keyId = State(initialValue: existingAccount?.keyId ?? "")
        _privateKeyPEM = State(initialValue: existingAccount?.privateKeyPEM ?? "")
    }

    private var p8Type: UTType {
        UTType(filenameExtension: "p8") ?? .data
    }

    private var isValid: Bool {
        !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !issuerId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !keyId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !privateKeyPEM.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @State private var trailingSafeArea: CGFloat = 0

    var body: some View {
        MainLayout {
            Form {
                Section {
                    VStack(alignment: .center, spacing: 16) {
                        Image(.appstoreLogo)
                            .resizable()
                            .frame(width: 64, height: 64)
                            .accessibilityHidden(true)

                        Text(existingAccount == nil ? "Connect your App Store account" : "Edit account")
                            .font(.title.bold())
                            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? nil : 248)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .multilineTextAlignment(.center)

                        Text("We'll use this to read your own app's numbers. Nothing is shared publicly.")
                            .foregroundStyle(.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }

                Section {
                    TextField(
                        "Label for this account",
                        text: $label,
                        prompt: Text("Label for this account").foregroundStyle(.textSecondary)
                    )
                    // A placeholder isn't a name: it goes once there's text.
                    .accessibilityLabel("Account Label")
                } header: {
                    sectionHeader("Account Label")
                }
                .listRowBackground(Color("cardBGColor"))

                Section {
                    TextField(
                        "Issuer ID",
                        text: $issuerId,
                        prompt: Text("Issuer ID").foregroundStyle(.textSecondary)
                    )
                    .accessibilityLabel("Issuer ID")
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                } header: {
                    sectionHeader("Issuer ID")
                }
                .listRowBackground(Color("cardBGColor"))

                Section {
                    TextField(
                        "Key ID",
                        text: $keyId,
                        prompt: Text("Key ID").foregroundStyle(.textSecondary)
                    )
                    .accessibilityLabel("Key ID")
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                } header: {
                    sectionHeader("Key ID")
                }
                .listRowBackground(Color("cardBGColor"))

                Section {
                    VStack(alignment: .leading) {
                        TextEditor(text: $privateKeyPEM)
                            .font(.system(.body, design: .monospaced))
                            .frame(height: 120)
                            .border(Color.gray.opacity(0.3))
                            .accessibilityLabel("Private key")
                            .accessibilityHint("Paste the contents of your .p8 file")

                        Button("Import .p8 File...") {
                            isImporterPresented = true
                        }
                        .frame(minHeight: 44)
                        .tint(.linkText)
                    }
                } header: {
                    sectionHeader("Private Key (.p8 contents)")
                } footer: {
                    Text("The label is only for telling accounts apart in this app. It isn't sent to Apple. Your private key never leaves this device: it's stored in the Keychain and used only to sign requests to App Store Connect.")
                        .foregroundStyle(.textSecondary)
                }
                .listRowBackground(Color("cardBGColor"))

                if let statusMessage {
                    Text(statusMessage)
                        .foregroundStyle(.textSecondary)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.negativeText)
                }

                Section {
                    VStack(spacing: 16) {
                        Button {
                            // Was opening the file importer, which is the step
                            // *after* you already have a key.
                            isGuidePresented = true
                        } label: {
                            Label("How do I get my Private Key?", systemImage: "questionmark.square")
                                .frame(minHeight: 44)
                        }
                        .tint(.linkText)

                        PrimaryButton(title: "Save") {
                            save()
                        }
                        .disabled(!isValid)
                        .accessibilityHint(isValid ? "" : String(localized: "Fill in every field first"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .listRowBackground(Color("cardBGColor"))
            }
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            // Where the safe area covers one side only (the status bar column
            // on iPhone Duo), the inset grouped rows ran right up to it, with no
            // margin. Add one on that side only, so iPhone stays as it was.
            .safeAreaPadding(.trailing, trailingSafeArea > 0 ? 20 : 0)
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.trailing } action: { trailingSafeArea = $0 }
            .fileImporter(
                isPresented: $isImporterPresented,
                allowedContentTypes: [p8Type, .data, .text],
                allowsMultipleSelection: false
            ) { result in
                handleImportResult(result)
            }
            .sheet(isPresented: $isGuidePresented) {
                PrivateKeyGuideSheet()
            }
        }
        .dismissesKeyboardOnTap()
    }

    private func sectionHeader(_ title: LocalizedStringResource) -> some View {
        Text(title).foregroundStyle(.textSecondary)
    }

    /// Shows the message in the form and reads it out, since it appears away
    /// from the button that caused it.
    private func showError(_ message: String) {
        errorMessage = message
        Announce.post(message)
    }

    private func save() {
        let account = APIAccount(
            id: existingAccount?.id ?? UUID(),
            label: label.trimmingCharacters(
                in: .whitespacesAndNewlines
            ),
            issuerId: issuerId.trimmingCharacters(
                in: .whitespacesAndNewlines
            ),
            keyId: keyId.trimmingCharacters(
                in: .whitespacesAndNewlines
            ),
            privateKeyPEM: privateKeyPEM.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
        )

        // Signing a throwaway token is the cheapest way to know the key will
        // work, and it catches a bad paste here instead of on the dashboard.
        do {
            _ = try AppStoreConnectJWT.generate(
                issuerId: account.issuerId, keyId: account.keyId, privateKeyPEM: account.privateKeyPEM
            )
        } catch {
            showError(UserFacingError.badKey)
            return
        }

        do {
            if existingAccount != nil {
                try accountsStore.updateAccount(account)
            } else {
                try accountsStore.addAccount(account)
            }
        } catch {
            // Nothing was saved, so stay on the form with the key still filled in.
            showError(String(
                localized: "Couldn't save the key to the Keychain. Try again. (\(error.localizedDescription))"
            ))
            return
        }

        dismiss()
    }

    private func handleImportResult(
        _ result: Result<[URL], Error>
    ) {
        errorMessage = nil

        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }

            let didStartAccess =
                url.startAccessingSecurityScopedResource()

            defer {
                if didStartAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let content = try String(
                    contentsOf: url,
                    encoding: .utf8
                )

                privateKeyPEM = content
                let message = String(localized: "Loaded key from \(url.lastPathComponent)")
                statusMessage = message
                Announce.post(message)

            } catch {
                showError(String(localized: "Couldn't read that file: \(error.localizedDescription)"))
            }

        case .failure(let error):
            showError(error.localizedDescription)
        }
    }
}

#if DEBUG

private extension AccountsStore {
    static var preview: AccountsStore {
        .inMemory([
            APIAccount(
                id: UUID(),
                label: "My App Store Account",
                issuerId: "69a6de70-03db-47e3-e053-5b8c7c11a4d1",
                keyId: "ABCD1234EF",
                privateKeyPEM: """
                -----BEGIN PRIVATE KEY-----
                MIGTAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBHkwdwIBAQQg
                ...sample...key
                -----END PRIVATE KEY-----
                """
            )
        ])
    }
}

struct CredentialsView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            NavigationStack {
                CredentialsView(
                    accountsStore: .inMemory()
                )
            }
            .previewDisplayName("Add Account")

            NavigationStack {
                CredentialsView(
                    accountsStore: .preview,
                    existingAccount: AccountsStore.preview.accounts.first
                )
            }
            .previewDisplayName("Edit Account")
        }
    }
}

#endif
