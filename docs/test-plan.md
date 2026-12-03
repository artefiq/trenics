# Trenics unit test plan

Status: draft for review. Nothing here is built yet.

## Goal

Cover the logic that turns App Store Connect data into the numbers, deltas, and "needs attention" picks the app shows. A bug there is invisible to the user: the screen looks fine but the number is wrong. The tests should catch those bugs before they ship.

We test the code that doesn't depend on the UI: the models in `Models/` and the code in `Utilities/`. The UI, the live Apple API, and the wording the on-device model produces are out of scope (see [Out of scope](#out-of-scope)).

## Setup

| Item | Choice |
|---|---|
| Target | `TrenicsTests`, an iOS unit test bundle hosted by the Trenics app, so the Keychain works in the simulator |
| Framework | Swift Testing (`import Testing`, `@Test`, `#expect`), with `@testable import Trenics` |
| Destination | iOS 26 simulator, iPhone 17 |
| Scheme | Add a test action to the shared **Trenics** scheme so that `xcodebuild test` runs the bundle |
| Fixtures | `TrenicsTests/Fixtures/`, loaded through `Bundle.module`-style helpers |
| Command | `xcodebuild test -scheme Trenics -destination 'platform=iOS Simulator,name=iPhone 17'` |

### Fixtures to add

- `apps.json`, `apps_page2.json`: two pages of `/v1/apps`, so pagination can follow `links.next`
- `customerReviews.json`: reviews with mixed ratings, territories, and languages, plus one with an empty body
- `reviewResponse_404.json`, and an empty response
- `analyticsReportRequests_ongoing.json`, `analyticsReportRequests_empty.json`
- `reports.json`: several report names in each category, including near-duplicates such as "App Store Discovery and Engagement" vs "… Detailed"
- `instances.json`, `segments.json`
- `discovery_segment.tsv.gz`: a real-format gzipped TSV, with a matching plain `.tsv`
- `retention_segment.tsv`, `crashes_segment.tsv`
- `test_key.p8`: a throwaway P-256 key made with `openssl ecparam -genkey -name prime256v1 | openssl pkcs8 -topk8 -nocrypt`. It is never a real App Store Connect key, and a comment at the top of the file says so.

## Seams needed first

Today some of this code can't be tested because it reaches for globals (`URLSession.shared`, `UserDefaults.standard`, the Keychain, `Date()`) or hides its logic inside view files. Each seam below is a small change that keeps the code's behaviour the same:

1. **Networking.** After the two API clients are merged into one, the client takes a `URLSession` in its `init`. The default stays `.shared`. Tests pass a session configured with a `StubURLProtocol`, which returns fixture data and records every request it receives.
2. **Clock.** Functions that call `Date()` take a `now: Date = Date()` parameter instead. This applies to `JWT.generate`, `AnalyticsCacheStore.isFresh*`, `AnalyticsTimeRange.bounds` (which already takes one), and the metric loaders.
3. **Storage.**
   - `AccountsStore` takes a `UserDefaults` (tests pass one from `UserDefaults(suiteName:)`) and a `SecretStore` protocol. In the app, `SecretStore` is backed by `KeychainHelper`; in tests, by an in-memory dictionary.
   - `AnalyticsCacheStore` takes the URL of its cache directory, so each test can use its own temporary folder.
4. **Page models.** Move `ImpressionsPageModel`/`DiscoveryMetrics`, `RetentionPageModel`/`RetentionMetrics` and `ReviewsPageModel`/`ReviewMetrics` out of the view files into `Models/`. This also starts the work of splitting the 550–650-line page views.
5. **Visibility.** Change these from `private` to `internal`:
   - `DashboardMetricsLoader.impressionTotals`, `retentionDay7` and `reviewStats`
   - `InsightGenerator.corpus`, `summaryPrompt` and `suggestionPrompt`
   - the JWT `base64URLEncode` helper

## Test suites

### 1. Pure logic (no seams needed, so this is the first PR)

**`JWTTests`**
- The token has three base64url segments with no `+`, `/` or `=`.
- The header decodes to `alg=ES256`, `kid=<keyId>`, `typ=JWT`.
- The payload has `iss`, `aud=appstoreconnect-v1`, and `exp - iat == 1140`. Apple's limit is 20 minutes.
- The signature verifies against the public key of the test key.
- A garbage PEM throws `JWTError.invalidKey`. A PEM with whitespace or CRLF line endings is either accepted or rejected consistently, matching whatever `CredentialsView` lets users paste.

**`GzipTests`**
- The `.tsv.gz` fixture decompresses to exactly the matching `.tsv` fixture.
- Data without the gzip magic bytes throws `GzipError.invalidHeader`.
- Truncated gzip input throws `decompressionFailed` and does not crash.
- Empty `Data` throws and does not crash.

**`ReportParserTests`**
- `parseTSV` reads the header row and the data rows.
- Quoted fields and surrounding whitespace are trimmed.
- CRLF line endings and a trailing newline don't produce an empty row.
- An empty file gives an empty table where `isEmpty` is true.
- `merge` of tables with the same headers concatenates their rows.
- `merge` of tables with different headers is tested to pin down what it does now, and the behaviour gets a written decision.
- `merge([])` returns an empty table.

**`ASCDateTests`**
- Every date format Apple sends parses: `yyyy-MM-dd`, and ISO 8601 with and without fractional seconds.
- Malformed input returns `nil`.
- Results are in UTC, so a test pinned to another time zone doesn't shift the day.

**`MetricExtractorTests`**
- `columnIndex` matches keywords case-insensitively and returns the first match.
- `valueColumn` and `dateColumn` find the right column in each TSV fixture.
- A table without the column returns `nil`.

**`AnalyticsTimeRangeTests`**
- Each case maps to the expected `granularity` and `instanceCount`.
- `bounds(relativeTo:)` with a fixed `now` returns the expected current and previous windows, including across a month boundary and a DST change.

**`ReportMetricTests`**
- Every case has at least one `reportNameCandidates` entry.
- The `category` mapping matches the categories in Apple's documentation.

**`MetricDeltaTests`**
- `between(current:previous:)` gives the right `change` when the value goes up or down.
- A `previous` of zero gives the agreed result, `nil` or something else, which gets pinned down.
- `lowerIsBetter` flips `isPositive`.
- `formatted` shows the sign and rounds as expected.

**`BreakdownItemTests`**
- `share(of: 0)` returns 0 and doesn't produce NaN or infinity.

**`AppDashboardMetricsTests`**
- `decliningMetrics` lists only the metrics that went down.
- `comparableCount` and `hasAnyValue` handle all-nil metrics.
- `attentionScore` ranks a big drop above a small one.
- `needingMostAttention` picks the highest score, breaks ties the same way every time, and returns `nil` when no app is declining.
- `attentionSummary` wording is checked for zero, one and several declining metrics.

**`AccountSummaryTests`** (only if Account Overview is kept)
- `averageRating` is weighted by review count, and an account with no reviews gives 0.
- `bestApp` and `worstApp` ignore apps without ratings.
- `factSheet` contains the account label and the period.
- `AccountSummaryLoader.makeSnapshot` with a fixed `now` counts recent reviews correctly at the edge of the window.

**`FormattingTests`**
- `compactFormatted` for 0, 999, 1 000, 1 500, 999 999, 1 000 000, and negative numbers.
- `percentFormatted` for 0, 0.1234 and 1.

**`ImageAssetTests`**
- `url(size:format:)` fills in `{w}`, `{h}` and `{f}` in Apple's template.

**`DecodingTests`**
- Every JSON fixture decodes into its resource type.
- Optional fields that are missing don't make decoding fail.

### 2. Storage (needs the storage and clock seams)

**`AnalyticsCacheStoreTests`**, each using its own temporary folder
- A value saved and then loaded comes back with its `fetchedAt` time.
- Loading a key that was never saved returns `nil`.
- A corrupt file returns `nil` and doesn't throw.
- `isFreshForToday` is true at 23:59 and false at 00:01 the next day.
- `isFresh(within:)` is checked just inside and just outside the interval.
- After `invalidate(key:)`, that key is gone.
- **`invalidateAll(appId: "123")` must not delete the cache for app `"1234"`.** Today it removes files by prefix, so it would. This test fails now and is the first known bug the suite catches.
- Cache keys include the account, once the cache is scoped by account. This follows the cache-scoping decision.

**`AccountsStoreTests`**, using a fake `SecretStore` and a temporary `UserDefaults` suite
- Adding the first account selects it.
- Adding a second account keeps the current selection.
- `updateAccount` replaces the account in place, and does nothing for an unknown id.
- Deleting the selected account selects the first remaining one, or `nil` if none are left.
- After persisting, a new store instance loads the same accounts and the same selection.
- A saved selection id that no longer exists falls back to the first account.
- A failed Keychain write is reported to the caller and the accounts aren't silently lost. This follows the Keychain-hardening work.

**`KeychainHelperTests`**: an integration test against the real simulator Keychain, under a test-only service name
- A value saved and then loaded comes back unchanged.
- Saving an empty string deletes the item.
- Loading a missing item returns `nil`.

**`ReviewTranslationStoreTests`**
- The state moves from idle to translating to done, or to failed.
- `display` returns the translation or the original depending on the toggle.
- `isCovered` is checked with some items translated and with all translated.

### 3. Networking (needs the merged client and `StubURLProtocol`)

**`AppStoreConnectClientTests`**
- Every API request has `Authorization: Bearer <three-part JWT>`.
- **Segment downloads don't send an `Authorization` header.** The URLs are pre-signed.
- Pagination follows `links.next` and stops at `maxPages`.
- A 401, 403 or 500 response throws an error that carries the status code and the body.
- A 429 response is retried with backoff, following the rate-limit decision.
- A decoding failure is reported as a decoding error.
- A 404 for a review response returns `nil`.
- `findOrCreateOngoingRequest` uses an existing ONGOING request and sends no POST. When none exists, it sends a POST whose body matches the JSON:API shape.

**`AnalyticsSessionTests`**
- `report(for:)` prefers an exact name match to a partial match, and earlier candidates to later ones.
- It looks within the metric's category, and falls back to all reports when no report in the category matches.
- It throws `reportUnavailable` when nothing matches.
- **`ensureHandshake` deduplicates concurrent calls.** Five `async let` calls send exactly one request-list call and at most one POST.
- A failed handshake isn't cached, so the next call tries again.
- `reset()` forces a new handshake.

**`AnalyticsReportFetcherTests`**
- A cache entry from today means no network call.
- An entry from yesterday is fetched again.
- `refresh` skips the cache.
- When one metric fails, the others still load.
- Reviews use the interval-based freshness rule, not the daily one.

**`DashboardMetricsLoaderTests`**
- `impressionTotals` splits the current and previous windows correctly with a fixed `now`.
- `retentionDay7` returns the mean for each window, and `nil` when there's no data.
- `reviewStats` counts and averages reviews inside each window.

### 4. Page models (needs the page models moved out of the views)

**`ImpressionsPageModelTests`, `RetentionPageModelTests`, `ReviewsPageModelTests`**
- Each test builds metrics from TSV or review fixtures and checks:
  - totals
  - trend points, sorted and with no duplicate dates
  - breakdown shares that add up to about 1
  - funnel conversion
  - the retention curve and churn
  - the crash series
  - the rating distribution and review filters
- Each model also handles an empty table without crashing and shows its empty state.

### 5. On-device AI (only the parts we control)

**`InsightPromptTests`**
- `corpus(from:maxReviews:maxCharacters:)` respects both limits, keeps the newest reviews first, and skips empty bodies.
- `summaryPrompt` and `suggestionPrompt` contain the facts that are passed in.
- `InsightAvailability.message` returns a message for each unavailable reason.

The model's actual output isn't tested, because it changes between devices and OS versions.

## Out of scope

- UI and snapshot tests. These can be revisited after the large views are split.
- Calls to the live App Store Connect API.
- What Foundation Models generates, and the Translation framework's output.
- Performance tests.

## Done when

- `xcodebuild test` passes on a clean checkout with no signing setup.
- Each suite in sections 1–4 exists and passes, apart from tests marked as known bugs.
- Every known-bug test, starting with `invalidateAll`, is fixed in the same PR as its test or marked `withKnownIssue` with a linked issue.
- Line coverage of `Models/` and `Utilities/` is at least 80%, not counting the Foundation Models calls in `AIInsights.swift`.
- CI runs the suite on every PR to `dev` and `main`. This follows the CI decision.

## PR order

1. **Test target, fixtures, and section 1.** No production code changes, so this PR is safe to land first.
2. **Storage seams and section 2**, including the `invalidateAll` fix.
3. **Merged API client, `StubURLProtocol`, and section 3.** This waits until the two clients have been merged.
4. **Page models moved out of the views, and section 4.** This is part of splitting the views.
5. **Section 5 and the CI workflow.**
