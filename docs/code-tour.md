# Trenics code tour

This tour goes through every screen in the app: where its code lives, who wrote it, how a user gets to it, and what it looks like. It covers the screens that are wired up, the one that is built but not shown, and the ones nothing can reach. Step 0 of the [polish plan](polish-plan.md) asked for it so you can decide **Q8** (see the [end](#deciding-q8)).

The screenshots were taken on 2026-12-03 on an iPhone 17 simulator running iOS 26.5, in light mode. I added a temporary harness to the app so the unreachable screens could be rendered, took the screenshots, and then deleted the harness. The app code is unchanged.

**Authors.** The git history uses these names:

| Name in this tour | Git authors |
|---|---|
| Taufiq | `artefiq` and `Ahmad Taufiq H` |
| Ryan | `GustuRyan` and `Gus Ryan` |
| Hans | `HansAlexander10` (2 commits) |

Where a creation date is missing, the file first appeared in a merge commit.

## How the screens connect

```mermaid
flowchart TD
    App["TrenicsApp"] -->|"no accounts"| Onb["Onboarding<br/>OnboardingView"]
    App -->|"a real account or the demo"| Dash["Dashboard<br/>DashboardView"]
    Onb --> Cred["Connect key<br/>CredentialsView"]
    Onb -->|"Try with sample data"| Dash
    Cred --> Guide["Key guide sheet<br/>PrivateKeyGuideSheet"]
    Cred -->|"Save"| Dash
    Cred -->|"Back"| Onb
    Dash -->|"avatar"| Prof["Profile<br/>ProfileView"]
    Prof -->|"Add / edit account"| Cred
    Dash -->|"app card or Needs attention"| Dest["AppRowDestination"]
    Dest --> Hub["App hub<br/>AnalyticsRootView"]
    Hub --> Imp["Impressions"]
    Hub --> Ret["Retention"]
    Hub --> Rev["Reviews"]
```

Seven screens are not in this graph, because nothing navigates to them. They're covered in [Screens nothing can reach](#screens-nothing-can-reach).

---

## Screens in use

### Onboarding

| | |
|---|---|
| File | [`Views/Onboarding/OnboardingView.swift`](../Trenics/Views/Onboarding/OnboardingView.swift), 218 lines |
| Author | Ryan, 2026-08-24, in one commit |
| How you get here | There are no accounts: the first launch, after leaving the demo, or after deleting the last account |

Three pages with a NEXT button: "All your app numbers in one place", then "Explained in plain language", then "You're ready". The last page offers CONNECT API KEY, which pushes the credentials form, and "Try with sample data", which starts [demo mode](#demo-mode). There is no "seen onboarding" flag: `TrenicsApp` shows the dashboard whenever `AccountsStore` holds an account, so backing out of the form lands back here (this was finding 9).

<img src="code-tour/onboarding-1.png" width="260"> <img src="code-tour/onboarding-3.png" width="260">

### Connect key (credentials)

| | |
|---|---|
| Files | [`Views/Credential/CredentialsView.swift`](../Trenics/Views/Credential/CredentialsView.swift), 263 lines. [`PrivateKeyGuideSheet.swift`](../Trenics/Views/Credential/PrivateKeyGuideSheet.swift), 134 lines |
| Author | Ryan, 2026-08-11 to 08-23 |
| How you get here | From onboarding. From Profile → "Add another account". From Profile → editing an account, which passes `existingAccount` |

A form with Account label, Issuer ID, Key ID, and the `.p8` contents (pasted, or imported with "Import .p8 File…"), plus a Save button. "How do I get my Private Key?" opens an eight-step guide sheet with a warning that the key needs the Admin role.

This is the only screen that adds or edits accounts in the running app. It calls `accountsStore.addAccount` or `updateAccount`.

<img src="code-tour/credentials.png" width="260"> <img src="code-tour/key-guide.png" width="260">

### Dashboard

| | |
|---|---|
| File | [`Views/Dashboard/DashboardView.swift`](../Trenics/Views/Dashboard/DashboardView.swift), 275 lines. It contains `DashboardViewModel`, `DashboardEmptyState` and `ErrorStateView` |
| Authors | Taufiq created it on 2026-08-12. Ryan rebuilt it around *Needs attention* on 2026-08-19 (`b972354`) and made most of the later edits |
| Components | `HeaderView`, `DashboardSearchBar`, `NeedsAttentionCard`, `AppMetricCard`, `AppIconView` (all in `UIComponents/Dashboard/`) |
| How you get here | It's the app's root while there is at least one account, real or demo |

From top to bottom:
1. "Hello, ⟨account label⟩" with an avatar that opens Profile
2. Search
3. Overview, a compact card of totals across the account (apps, average review score, reviews). Tapping it opens the summary and the best- and lowest-rated apps
4. *Needs attention*, the app with the highest `attentionScore`
5. "Your Apps", a card per app with its metrics

`DashboardMetricsLoader` loads the metrics app by app, and shows "Loading metrics 3 of 12" while it works. Tapping a card or *Needs attention* goes to `AppRowDestination`.

<img src="code-tour/dashboard-empty.png" width="260">

*This is the empty state from before step 7.* An account with no apps still shows it; to see a filled-in dashboard without a key, use "Try with sample data".

Things to polish that I noticed here:
- With no account, the header reads **"Hello, No Account"** and the avatar is "?".
- "Updated just now" is always shown, even when the metrics come from the cache.

### App hub

| | |
|---|---|
| Files | [`Views/Dashboard/AppRowDestination.swift`](../Trenics/Views/Dashboard/AppRowDestination.swift), 21 lines. [`Views/AppStats/Analytics/AnalyticsRootView.swift`](../Trenics/Views/AppStats/Analytics/AnalyticsRootView.swift), 97 lines |
| Author | Ryan, 2026-08-16 to 08-21 |
| Components | `AppDetailHeader`, `MetricNavCard` (in `UIComponents/AppAnalytics/`) |
| How you get here | Dashboard → an app card |

`AppRowDestination` always opens `AnalyticsRootView`; every app now carries an `AppResource`. The hub itself shows the app header and three cards, one each for Impressions, Retention and Reviews. Each page gets its own `AnalyticsSession`, which shares a single report "handshake" with Apple.

No screenshot yet. Demo mode now fills this screen without a key.

### Impressions, Retention and Reviews

| Page | File | Lines | Sections |
|---|---|---|---|
| Impressions | [`ImpressionsPageView.swift`](../Trenics/Views/AppStats/Analytics/ImpressionsPageView.swift) | 548 | Headline numbers (impressions, downloads, conversion), discovery funnel, impressions vs downloads, by source, top territories, by device, download type |
| Retention | [`RetentionPageView.swift`](../Trenics/Views/AppStats/Analytics/RetentionPageView.swift) | 646 | Retention curve, headline numbers (D1/D7/D28, sessions, deletions, crash rate), engagement vs churn, crashes over time, crashes by version, deletions by version |
| Reviews | [`ReviewsPageView.swift`](../Trenics/Views/AppStats/Analytics/ReviewsPageView.swift) | 657 | Ratings, sentiment filters, rating over time, themes and reviews (on-device AI themes, translation, developer responses) |

| | |
|---|---|
| Author | Ryan, 2026-08-16 to 08-25, with 9–12 commits per file |
| Components | All of `UIComponents/AppAnalytics/`: `AnalyticsSection`, `StatCard`, `FunnelView`, `BreakdownListView`, `InsightDisclosures`, `ExplainerRow`, `ReviewCard`, `ReviewRatingViews`, `ReviewThemeViews`, `TranslateButton`, `AIThinkingIndicator`, `OnDeviceBadge`, `AnalyticsControls`, `MetricFormatting` |
| How you get here | App hub → one of the three cards |

Each file holds the page view, its page model (`…PageModel`, `…Metrics`) and its private chart views together. Step 6 splits them up. The Reviews page also fetches developer replies through `fetchReviewResponse` on the shared client.

No screenshots yet. Demo mode now fills these pages without a key.

### Demo mode

| | |
|---|---|
| Files | [`Utilities/Demo/DemoStory.swift`](../Trenics/Utilities/Demo/DemoStory.swift), [`DemoReviews.swift`](../Trenics/Utilities/Demo/DemoReviews.swift), [`DemoClient.swift`](../Trenics/Utilities/Demo/DemoClient.swift), [`UIComponents/DemoBadge.swift`](../Trenics/Views/UIComponents/DemoBadge.swift) |
| How you get here | Onboarding → "Try with sample data" |
| How you leave | Profile → "Leave Demo", or deleting the demo row |

`DemoClient` implements `AppStoreConnectAPI`, so the real pipeline (reports, gzip, TSV parsing, cache) runs unchanged on made-up data. `DemoStory` generates 90 days ending yesterday for three apps, seeded so every launch shows the same numbers:

- **Habit Garden** grows steadily.
- **Lumen Photo** loses about a third of its impressions after version 4.1, eight days ago, so *Needs attention* picks it.
- **Pocket Ledger** shipped a sync crash in 3.2: crashes and deletions climb and recent reviews are 1–2★, several in Spanish, German, Indonesian and Japanese.

The demo is an `APIAccount` with a fixed id (`APIAccount.demo`). It is read-only, never written to the saved account list (a `demoActive` flag restores it on launch), and wears a "Demo" badge on the dashboard header, the app hub and its Profile row.

### Profile

| | |
|---|---|
| File | [`Views/Profile/ProfileView.swift`](../Trenics/Views/Profile/ProfileView.swift), 282 lines |
| Authors | Taufiq created it on 2026-08-13 (4 commits). Ryan wired it to real accounts (9 commits) |
| Components | `UIComponents/Profile/`: `ProfileHeaderInfoView`, `AccountRowView`, `AccountSwitchBanner`, `AddAccountRowView`, `PreferenceToggleRowView` |
| How you get here | Dashboard → avatar, top right |

From top to bottom:
- The header
- **Accounts**: tap one to switch, or swipe left to edit or delete
- **Preferences**: the Dark Mode toggle, stored in `@AppStorage("isDarkMode")`
- **Login**: "Add another account" and "Log Out"

Log Out deletes the selected account's key from the device.

<img src="code-tour/profile-empty.png" width="260">

Things to polish that I noticed here:
- With no account, the header reads "No Account" with "Apps" beneath it and no number in front.
- The section holding "Add another account" and "Log Out" is titled **"Login"**.
- **`ProfileViewModel` holds dummy data that's never shown.** It sets the name "Onlivit", three fake accounts (Onlivit, Aline, Adi) and `isDarkMode`, but nothing in the view reads `viewModel`. `AccountModel` exists only to feed it. Both can be deleted in step 1. This is also the "Onlivit" name you saw in the old dashboard below.

---

## Built but not shown (until step 8)

### Account Overview card

Back on the dashboard since step 8, in its compact form (see [Dashboard](#dashboard)). Ryan built it on 2026-08-17 (`94f7d11`) and it was unwired two days later in `b972354`. Step 8 restored the loading in `DashboardViewModel`, made `AccountSummaryLoader` use `account.makeClient()` so the demo works, and renamed the card's worst-app row to "Lowest rated" so it can't contradict *Needs attention*.

---|---|
| Files | [`UIComponents/Dashboard/AccountOverviewCard.swift`](../Trenics/Views/UIComponents/Dashboard/AccountOverviewCard.swift), 221 lines. [`Utilities/Analytics/AccountSummaryLoader.swift`](../Trenics/Utilities/Analytics/AccountSummaryLoader.swift), 137 lines. [`Models/AccountSummaryModel.swift`](../Trenics/Models/AccountSummaryModel.swift) |
| Author | Ryan, 2026-08-17 (`94f7d11`, "Add an account overview card above the app selector") to 08-25 |
| History | It was added to the old dashboard on 2026-08-17, then **removed two days later** in `b972354` ("Rebuild the dashboard around the app that needs attention"). Ryan kept polishing the card until 08-25, but nothing displays it |

The card shows the number of apps, the average score weighted by review count, the total number of reviews, a one-line summary, and the best- and worst-rated apps. On devices with Apple Intelligence, an on-device AI insight replaces the summary line.

Its doc comment still describes the old layout ("shown above the app selector… the pill underneath"). Step 8 puts it back on the dashboard in three possible placements for you to choose from.

<img src="code-tour/legacy-overview.png" width="260">

*Rendered with sample numbers, not real data.*

---

## Screens nothing can reach

None of these can be opened from the running app. The first four are **Q8**, which is yours to decide. The rest were already approved for deletion in steps 1 and 7, and are listed so you know what they are.

### Q8 candidate: All Apps list

| | |
|---|---|
| Files | [`Views/Dashboard/AllAppsListView.swift`](../Trenics/Views/Dashboard/AllAppsListView.swift), 54 lines. [`UIComponents/Dashboard/AppListRowView.swift`](../Trenics/Views/UIComponents/Dashboard/AppListRowView.swift), 44 lines |
| Authors | Taufiq created both on 2026-08-12. Ryan pointed the rows at `AppRowDestination` on 08-17 |
| What happened | On the old dashboard, tapping the "Your Apps" section header (`SectionHeaderView`) opened this list. The 08-19 rebuild moved every app straight onto the dashboard as cards, and the link went away |

It's a searchable list of every app, with an icon, name and bundle ID on each row, and each row opens the same app hub. The dashboard already does this, with metrics on every card.

<img src="code-tour/legacy-allApps.png" width="260">

**Keep it if** you want a compact view without metrics, for accounts with many apps where the cards get slow to scroll. That would also need a way to reach it, such as a "See all" link. **Delete it if** the dashboard list is enough.

### Q8 candidate: Accounts list and Add/Edit Account form

| | |
|---|---|
| Files | [`Views/MultiAccounts/AccountListView.swift`](../Trenics/Views/MultiAccounts/AccountListView.swift), 73 lines (it defines `AccountsListView`). [`AccountEditView.swift`](../Trenics/Views/MultiAccounts/AccountEditView.swift), 123 lines |
| Author | Ryan, 2026-08-14, in one commit |
| What happened | This was the first multi-account UI. The same day, in `c7e20f6` ("change the credential and profile screen… to multiple accounts"), Profile and `CredentialsView` took over everything these two screens did |

It's a plain system `List` of accounts with swipe-to-delete and a "+" button, plus a system `Form` for entering a key with a `.p8` importer. Profile and `CredentialsView` do the same jobs with the app's own styling.

<img src="code-tour/legacy-accountsList.png" width="260"> <img src="code-tour/legacy-accountEdit.png" width="260">

**Keep them if** you'd rather manage accounts in a separate screen than in Profile. **Delete them if** Profile is the place for accounts. Nothing else depends on either file.

### Already approved for deletion (reference only)

| Screen | Files | Author | What it was |
|---|---|---|---|
| First apps list | `AppStats/AppsListView.swift` (80), `AppStats/AppDetailView.swift` (13) | Ryan, 08-11 to 08-21 | The first test UI: an account picker, a Refresh button, and a plain list of apps. `AppDetailView` only forwards to `AnalyticsRootView` |
| Old dashboard | `Dashboard/DashboardScrollable.swift` (339), `UIComponents/DownloadTrendChart.swift` (99) | Ryan and Taufiq, 08-11 to 08-13 | The first dashboard design: "Hello, Onlivit", a Quick Summary chart, and a carousel of fishing-themed sample apps (Reel Planner, Bait Buddy…). All of its data is hard-coded |
| Mock app detail | `Dashboard/Detail/AppMetricsView.swift` (107), `MetricDetailView.swift` (156), `Models/AppMetricDetailModel.swift` (`MetricDataStore`), `UIComponents/Detail/*` (7 files) | Taufiq and Hans, 08-12 to 08-13 | Rating, Downloads and Rankings charts with 4W/8W/12W ranges and a Review tab, all generated fake numbers. The current rating doesn't even match its own chart (4.4 vs a line around 2–3). Deleted in step 7, replaced by demo mode |
| Old dropdowns | `UIComponents/Dashboard/AppDropdownView.swift`, `CustomDropdownPopupView.swift` | Taufiq, 08-12 | The app picker from the first dashboard |
| Unused cards | `UIComponents/Dashboard/MetricCardView.swift`, `SectionHeaderView.swift`, `Models/DashboardModel.swift` (`MetricModel` only) | Taufiq, 08-12 | Pieces of the first dashboard |

<img src="code-tour/legacy-scrollable.png" width="260"> <img src="code-tour/legacy-appMetrics.png" width="260"> <img src="code-tour/legacy-appsList.png" width="260">

---

## Shared building blocks

| Where | What |
|---|---|
| `Views/Layouts/MainLayout.swift` | The gradient background that almost every screen sits on |
| `UIComponents/PrimaryButton.swift` | The large purple button used in onboarding and the credentials form |
| `UIComponents/KeyboardDismiss.swift` | Dismisses the keyboard when you tap outside a text field |
| `UIComponents/AppAnalytics/AIThinkingIndicator.swift` (356 lines) | The orbiting-sparkle loaders and `DataLoadingView` shown while data or AI results load |
| `Utilities/Analytics/AppIconStore.swift` | Fetches each app's real icon from its newest build and caches it for a week |
| `Utilities/Analytics/ReviewTranslationStore.swift` | The state behind the Translate button on the Reviews page |
| `UIComponents/AccessibilitySupport.swift` | VoiceOver helpers (spoken deltas, chart point labels, the Audio Graph descriptor for date charts) and `scaledSystemFont`, a fixed-size font that still follows Dynamic Type |
| `Localizable.xcstrings` | The String Catalog. English only for now |

### Strings and accessibility conventions

- **Copy goes through the catalog.** A literal passed to `Text`, `Label` or `Button` is picked up on its own. A component that takes copy as a parameter types it `LocalizedStringResource`, not `String`. Text built in code uses `String(localized:)`. Things that aren't copy stay `String`: app names, figures, review text, AI output, and the facts handed to the on-device model, which stay in English.
- **Refreshing the catalog.** Xcode fills it while you build in the IDE. From the command line, build, then run `xcstringstool sync` over the build's `.stringsdata` files (see the step 10 PR).
- **VoiceOver.** Cards and rows are one element each, with a label and a spoken value. Decorative icons and chevrons are hidden. Charts use `chartAccessibility(_:)`: one stop with a spoken summary and an Audio Graph. The retention curve labels each point instead. A text field gets an `accessibilityLabel`, because its placeholder isn't a name.
- **Announcements.** Something that changes without the reader moving (loading finished, an error, a new account) is announced with `announcesLoading` or `Announce.post`.
- **Colour.** Small text uses `.textSecondary`, `.accentText`, `.positiveText`, `.negativeText`, `.warningText` and `.linkText`, not `.secondary` or `.red`. They pass 4.5:1 in light and dark and have Increase Contrast versions. Charts, icons and large bold text keep the bright colours (`primaryPurple`, `.orange`, `.red`, `.green`), stars use `.starRating`, and sentiment uses `SentimentDonutView.color(for:)` with `SentimentMarker`, or `textColor(for:)` for words. Colour is never the only difference between two things.
- **Touch and motion.** Small controls get `minimumHitArea()` (44 pt). Movement checks Reduce Motion.
- **Last audit.** See [accessibility-audit.md](accessibility-audit.md).
- **Dynamic Type.** At the accessibility sizes (`dynamicTypeSize.isAccessibilitySize`), side-by-side layouts stack. Things drawn inside a fixed shape (avatar initials, the donut's centre, chart axes) are capped with `.dynamicTypeSize(...)` so they can't overflow it.

---

## Q8 side by side: the unused screens and what does the job now

Each pair uses the same sample data: three made-up apps, and two made-up accounts with placeholder keys. The unused screen is on the left and the screen that does the job today is on the right. The dashboard on the right of the first pair is only the "Your Apps" section, rendered with sample metrics, because the full dashboard needs a live account.

### All Apps list vs the dashboard's "Your Apps"

![AllAppsListView compared with the dashboard app cards](code-tour/compare-all-apps.png)

Both list every app and open the same app hub. The current cards also show impressions, retention and reviews, each with its change from the previous period. The old list shows the bundle ID instead.

### Accounts list vs Profile

![AccountsListView compared with Profile](code-tour/compare-accounts.png)

Both list the accounts, mark the active one, and lead to add and edit. Profile also switches accounts with a tap, edits or deletes with a swipe, has Dark Mode and Log Out, and matches the app's design.

**A bug this comparison exposed:** with an account, the Profile header shows **the Issuer ID followed by "Apps"** ("6a1f0c2e-…00001 Apps"). [`ProfileView.swift:110`](../Trenics/Views/Profile/ProfileView.swift:110) passes `issuerId` into the `appCount` parameter of `ProfileHeaderInfoView`. That's a real bug in a live screen, and the fix belongs in step 1.

### Add Account form vs CredentialsView (adding)

![AccountEditView compared with CredentialsView when adding](code-tour/compare-add-account.png)

### Edit Account form vs CredentialsView (editing)

![AccountEditView compared with CredentialsView when editing](code-tour/compare-edit-account.png)

The two take the same fields and both have the `.p8` importer. The old form has two things worth keeping when it's deleted:
- **Its title follows what you're doing**: "Add Account" or "Edit Account". `CredentialsView` says "Connect your App Store account" even when editing an existing account.
- **A short privacy note:** the label never goes to Apple, and private keys stay in the Keychain on the device. That wording could move into `CredentialsView`.

## Deciding Q8

| Option | What it means |
|---|---|
| **A. Delete all four** (`AllAppsListView`, `AppListRowView`, `AccountsListView`, `AccountEditView`) | The dashboard and Profile already cover both jobs. About 290 fewer lines, and nothing left that a user could reach by mistake. *Recommended.* |
| **B. Keep All Apps, delete the account screens** | Then add a "See all" link from the dashboard, styled to match. The other three screens no one asked for still go. |
| **C. Keep all four** | Each one needs a way to reach it and a restyle to match the current design, which adds work to step 1. |

Tell me A, B or C. Whichever you choose, step 1 (cleanup) also:
- deletes `ProfileViewModel` and `AccountModel`
- fixes the Profile header bug that shows the Issuer ID as the app count

With A, the two good details of the old form (the title that changes for editing, and the privacy note) move into `CredentialsView`.
