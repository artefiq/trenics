# Trenics polish plan

Status: agreed on 2026-12-01. Four decisions are still open (see [Open decisions](#open-decisions)).

## Goal

Polish the whole app, then ship **Trenics 1.0** to the App Store.

Ground rules:

- Taufiq can change any part of the code, Ryan's areas included, and can create and merge branches freely.
- No GitHub CI for now. Tests run locally:
  ```bash
  xcodebuild test -scheme Trenics -destination 'platform=iOS Simulator,name=iPhone 17'
  ```
- No Claude attribution lines in commits or PRs.

## Findings that led to this plan

1. **There are two App Store Connect clients doing the same job.**
   - `AppStoreConnectClient` is in `Utilities/APIClient.swift` and signs its JWTs with `Utilities/JWT.swift`.
   - `AnalyticsAPIClient` is in `Utilities/Analyticsapiclients.swift` and has its own copy of the JWT code.
   - Each client has its own error type, JSON:API envelope and review model (`CustomerReview` vs `CustomerReviewResource`).
   - The live app uses `AnalyticsAPIClient` only for `fetchReviewResponse`.
2. **There's dead code.** Nothing reachable from `TrenicsApp` references it (see step 1).
3. **Account Overview is built but never shown.** `AccountOverviewCard` and `AccountSummaryLoader` are finished, and the README lists "account overview" as a feature, but `DashboardView` never shows the card.
4. **Mock-data screens can still be reached.** `AppRowDestination` falls back to screens built on hard-coded fake numbers (`AppMetricsView`, `MetricDetailView`, `MetricDataStore`, `ReviewRowView`/`MockReview`, the `Detail/` charts) whenever an app has no `AppResource`.
5. **Keychain writes can fail silently.** All accounts are stored as one JSON blob, and the `SecItemAdd` result is never checked, so a failed write loses every account without any error.
6. **The cache isn't tied to an account and is never cleaned up.**
   - Cache keys use only `appId`.
   - Nothing calls `invalidateAll(appId:)`, so changing an account's credentials doesn't clear its cache.
   - `invalidateAll(appId:)` also deletes files by prefix, so clearing app `123` would wipe app `1234` too.
   - Old cache files are never deleted.
7. **Networking has no defences.** It uses `URLSession.shared` with default timeouts, has no retry or 429 handling and no limit on concurrent requests, and signs a new JWT for every request.
8. **Errors reach users as raw text.** Screens show `error.localizedDescription`, for example `HTTP 401: {"errors":[…]}`.
9. **Backing out of onboarding skips it.** Pressing Back on the key screen still sets `hasSeenOnboarding`, and the user lands on an empty dashboard.
10. **There are no tests and no CI.**
11. **The analytics page views are large.** Reviews, Retention and Impressions are 550–650 lines each.
12. **Config is inconsistent.**
    - The deployment target is 26.5 in one build configuration and 26.0 in the other, while the README says 26.
    - The project uses Swift 5 language mode.
    - There's no `PrivacyInfo.xcprivacy`.
13. **Accessibility and localization are thin.** The app has only 5 `accessibilityLabel`s and no String Catalog.

## Work order

Each step gets its own branch named `type/topic` (for example `chore/remove-dead-code`, `refactor/merge-api-clients`, `test/pure-logic`, `feat/demo-mode`), with a PR into `dev` that Taufiq merges. `dev` is merged into `main` three times:

- after step 5 (foundations)
- after step 8 (features)
- before release

The order is tentative and may be rearranged.

### 0. Code tour: `docs/code-tour.md`

For each screen, write down:

- which file it's in, who wrote it, and when
- what it does
- how a user gets to it
- a simulator or preview screenshot

Include the screens that may be unused. This tour is what unblocks Q8.

### 1. Cleanup (`chore/remove-dead-code`)

Delete the confirmed dead code:

- `CredentialsStore` (the old single-key store) and `KeychainHelper2`
- `AnalyticsAPIClient.fetchSalesReport` and `fetchVersionReviews`
- `AppsListView` and `AppDetailView` (an old navigation path)
- `DashboardScrollable.swift` (an old sample dashboard) and `DownloadTrendChart`
- `AppDropdownView` and `CustomDropdownPopupView`
- `MetricCardView` with `MetricModel`, and `SectionHeaderView`
- `AnalyticsCategory`, `DailyMetric`, `ReviewsSummary` and `ReportAggregation` in `Models/AnalyticsModel.swift`
- whatever Q8 adds

Also in this step:

- Move `KeychainHelper` from `CredentialsStore.swift` into its own file. `AccountsStore` still uses it.
- Set both build configurations to the iOS 26.0 deployment target, and run a build to confirm nothing needs 26.5.

### 2. Merge the API clients (`refactor/merge-api-clients`)

- One `AppStoreConnectClient` behind a protocol, so `DemoClient` can be swapped in later.
- One JWT signer, one request/validate/decode path, one error type, one JSON:API envelope and one review model.
- `fetchReviewResponse` moves into the merged client, and `Analyticsapiclients.swift` is deleted.
- Merge `AnalyticsModel.swift` into `AnalyticsModels.swift`.

### 3. Test target (`test/pure-logic`)

- `TrenicsTests` target using Swift Testing.
- Fixtures and the PR 1 suites from [test-plan.md](test-plan.md).
- No production code changes.

### 4. Storage (`fix/keychain-and-cache`)

Keychain:

- Store each account's private key in its own Keychain item, and the account list (label, issuer and key ID, no secrets) separately.
- Set the items to `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, so keys don't sync through iCloud or move to a new phone via backup.
- Check every Keychain status code and show an error if a save fails.
- Migrate existing data once from the old `accounts_v1` blob, and remove the stale `p8key` item.

Cache:

- Include the account in cache keys.
- Clear an account's cache when it's deleted or its key changes.
- Match files exactly when clearing, which fixes the prefix bug.
- Delete cache files older than 30 days at launch.

Then add the PR 2 storage tests from the test plan.

### 5. Networking (`feat/network-resilience`)

- Request timeout of 30 seconds.
- Retry 429 and 5xx responses up to 3 times with exponential backoff, and wait as long as `Retry-After` says when Apple sends it.
- At most 4 requests in flight per account.
- Reuse a JWT until shortly before it expires (tokens are valid for 19 minutes).
- Friendly error messages, with the raw error in a "Details" disclosure:

  | Error | Message |
  |---|---|
  | 401/403 | This key was rejected. Check the Issuer ID and Key ID, and that the key has Admin access. |
  | 429 | Apple is limiting requests. Try again in a minute. |
  | Offline | You're offline. |
  | Bad `.p8` | That doesn't look like a .p8 key. |

- Add the PR 3 networking tests (a `URLSession` stubbed through `URLProtocol`).

### 6. Split the views (`refactor/split-analytics-pages`)

- Move each page's model (Impressions, Retention, Reviews) into `Models/`.
- Put each section or chart in its own file under `UIComponents/AppAnalytics/<Page>/`, and leave the page file to arrange them.
- Keep every Swift file under about 300 lines.
- Move the `DashboardView` and `ProfileView` view models into their own files.
- Add the PR 4 page-model tests.

### 7. Demo mode (`feat/demo-mode`)

**`DemoClient`**

- Implements the client protocol and returns realistic JSON and gzipped TSV, so the real dashboard, pages, cache and AI insights all run on top of it.
- Its fixtures double as the unit test fixtures and the Xcode preview data.

**Story**: one fictional account with three made-up apps and no real brands, covering 90 days of data.

- A habit tracker that's growing steadily, to show what "good" looks like.
- A photo editor whose impressions dropped about 35% after an update. *Needs attention* picks it, and the AI insight explains the drop.
- A budgeting app with a cluster of 1–2★ reviews about sync crashes after a release, several of them in other languages. This shows review themes and translation.

**Entry point and onboarding**

- A **"Try with sample data"** button on onboarding, next to "Connect API key".
- The demo account is read-only, carries a clear "Demo" badge, and can be left from Profile.
- The app shows the dashboard when there's at least one real account or the demo is active, and onboarding otherwise. This replaces `hasSeenOnboarding`. Deleting the last account returns the user to onboarding.

**Cleanup**

- Delete the mock-data screens from finding 4.
- `AppRowDestination` always opens `AnalyticsRootView`.

### 8. Account Overview (`feat/account-overview`)

- On a throwaway branch, build three placements:
  - (a) the card at the top, above *Needs attention*
  - (b) the card below *Needs attention*, above "Your Apps"
  - (c) a smaller, collapsible version at the top
- Send simulator screenshots of each, in light and dark mode, using the demo data.
- Taufiq picks one, and the other two are deleted.
- If the card stays, the README stays as it is.

### 9. Swift 6 language mode (`chore/swift-6`)

- Switch to Swift 6 language mode and fix the data-race diagnostics. Behaviour doesn't change.
- This step comes after the tests exist, so they can catch any regression.

### 10. Accessibility and strings (`feat/accessibility`)

- Pass a VoiceOver check on every screen, with labels on charts, icon buttons, star ratings and the Demo badge.
- Support Dynamic Type up to the accessibility sizes.
- Move every string into a `Localizable.xcstrings` String Catalog. v1 ships in English only, and Indonesian can be added later.

### 11. App Store readiness (`chore/app-store-readiness`)

- `PrivacyInfo.xcprivacy`: declares that the app uses `UserDefaults` (reason `CA92.1`), doesn't track, and collects no data.
- App Store privacy label: **Data Not Collected**.
- A privacy policy page on GitHub Pages from this repo, with its URL in App Store Connect.
- A README update covering demo mode, the new structure, and how to run the tests.
- App Review notes that point reviewers to "Try with sample data".
- Version **1.0**, with the build number going up on every upload, and a `v1.0` tag on `main` when Apple approves it.

## Open decisions

| # | Decision | When |
|---|---|---|
| Q8 | ~~Delete `AllAppsListView`, `AppListRowView`, `AccountsListView` and `AccountEditView`?~~ **Decided 2026-12-03: delete all four.** The old form's privacy note and its edit-mode title move into `CredentialsView`. | Done in step 1 |
| Q9 | ~~Approve [test-plan.md](test-plan.md): the seams, the 80% coverage bar, and the PR order~~ **Decided 2026-12-03: approved, with the bar lowered to 70% and the CI line removed.** Tests run locally. | Done |
| Q29 | ~~TestFlight beta before submitting (proposed: one week of internal testing by Taufiq and Ryan)~~ **Decided 2026-12-14: a public TestFlight beta first.** Anyone can join through a public link, and 1.0 goes to App Review after it. The steps are in "TestFlight public beta" in [release.md](release.md). | Done |
| Q30 | ~~App Store screenshots from demo mode on the 6.9" simulator: dashboard, impressions drop with the AI insight, review themes, retention, onboarding~~ **Done 2026-12-14:** 8 screenshots at 1320×2868 and a 30 s preview, made from sample data. They live in the `trenics-motion-video` project; see "Screenshots and preview" in [release.md](release.md). | Done |
| Q31 | App Store name: **Decided 2026-12-16: keep `Trenics: Easy App Analytics`** for now, rather than just `Trenics`. Words in the name weigh the most in App Store search, nobody searches for "Trenics" yet, and the suffix says what the app does. The home screen shows `Trenics` either way. **Review between 30 Dec 2026 and 13 Jan 2027**, two to four weeks after launch: in App Store Connect → Analytics → Sources, check how many downloads come from App Store search and which terms bring them. "Easy" is rarely searched; a candidate to try instead is `Trenics: App Analytics & ASO` (28/30). The name can change only with a new version, which goes through review. | Review 30 Dec – 13 Jan |
| Q32 | EU Digital Services Act status: **Decided 2026-12-16: non-trader.** Trenics is free, with no in-app purchases or ads, and is published from a personal account. The status had never been set, so the 27 EU countries showed "Cannot Sell" at launch. Switch to trader before the first app on this account that makes money ships. A company would publish from its own organization account, and App Transfer can move Trenics there. | Done |
