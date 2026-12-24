# Releasing Trenics

What to fill in on App Store Connect, and the steps for each upload. Version 1.0 is the first release.

## App information

| Field | Value |
|---|---|
| Name | `Trenics: Easy App Analytics` (the home screen shows `Trenics`) |
| Category | Developer Tools (primary), Productivity (secondary) |
| Privacy Policy URL | `https://trenics-website.vercel.app/privacy` |
| Support URL | `https://trenics-website.vercel.app/support` |
| Marketing URL | `https://trenics-website.vercel.app` |
| Age rating | 4+ (no objectionable content) |

## App Privacy ("nutrition label")

Answer **"No, we do not collect data from this app."** That gives the label **Data Not Collected**.

Why that's true:

- No analytics, ads, crash-reporting or other third-party SDKs. The project has no package dependencies.
- No server of ours. The app talks only to Apple's App Store Connect API, with the user's own key.
- Keys stay in the Keychain on the device. Reports, reviews and icons are cached on the device.
- AI insights (Foundation Models) and translation (Translation framework) run on the device.

`Trenics/PrivacyInfo.xcprivacy` says the same: no tracking, no collected data types. It also declares the two required-reason APIs the app uses:

| API | Reason | Used for |
|---|---|---|
| `UserDefaults` | `CA92.1`: read and written by the app itself | Account list (without keys) and the dark mode switch |
| File timestamps | `C617.1`: files in the app's own container | Checking the age of cached reports and icons |

If a dependency or a new API is ever added, update both the manifest and this page.

## Export compliance

`ITSAppUsesNonExemptEncryption` is `NO` in both app configurations. The only cryptography is HTTPS and CryptoKit's ES256 signing of App Store Connect tokens, which is authentication and is exempt. App Store Connect therefore won't ask the encryption question on each upload.

## App Review notes

Paste this into **App Review Information → Notes**:

> Trenics shows a developer's own App Store Connect analytics and reviews, so using it for real needs an App Store Connect API key from a developer account.
>
> You don't need a key to review it. On the last onboarding page, tap **"Try with sample data"**. That opens a demo account with three made-up apps and their impressions, retention and reviews, and everything in the app works. The demo never contacts App Store Connect. To leave it, open the profile (top right) and tap **Leave Demo**.
>
> AI summaries need a device with Apple Intelligence turned on. On other devices the numbers still show, with a short note in place of the summary.

Leave **Sign-in required** unchecked: there's no Trenics account, and the demo covers the whole app.

## Screenshots and preview

Eight 6.9" screenshots (1320 × 2868) and a 30 s app preview, made from sample-data captures in the iPhone 17 Pro simulator. The Remotion project that frames them is kept outside this repo, in `trenics-adds/trenics-motion-video`; its `appstore/NOTES.md` has the upload order, the poster frame and how to re-render.

AI insights and translation don't run in the Simulator, so the AI and translation shots are captured with the debug-only launch argument `-templateInsights YES`. It makes the insight cards, the review themes and the translate button use hand-written text for the sample apps (`Utilities/Demo/TemplateInsights.swift`), so every take is the same. It is compiled out of Release builds.

## TestFlight public beta

Trenics opens as a public TestFlight beta before it goes to the App Store (Q29). The same build can be submitted for App Store review afterwards.

1. Upload a build (see "Versions and builds"). It appears under **TestFlight** once processing finishes.
2. **TestFlight → Test Information**: fill in the beta app description, feedback email `trenics.app@gmail.com`, Marketing URL `https://trenics-website.vercel.app` and Privacy Policy URL `https://trenics-website.vercel.app/privacy`. Under **Beta App Review Information**, paste the App Review notes above and leave **Sign-in required** unchecked.
3. **External Testing → +**: create a group (e.g. "Public beta") and add the build. Fill in **What to Test**. The first build of a version goes through Beta App Review, which usually takes about a day.
4. Once approved, open the group and **Enable Public Link**. Optionally set a tester limit.
5. On the website, set `ctaKind` to `"testflight"` and `ctaUrl` to the public link (`src/site.config.ts` in `artefiq/trenics-website`). The button then says "Join the beta on TestFlight".

Every new build needs a higher build number. Builds expire after 90 days. When the beta is over, submit the last tested build for App Store review, and switch the website to the App Store link on launch day.

## Versions and builds

- **Version** (`MARKETING_VERSION`) was **1.0** for the first release and is now **1.0.1**. Each release is a new version in App Store Connect (**+ Version or Platform**): **1.0.1** for fixes, **1.1** for new features. Change `MARKETING_VERSION` to match.
- **Build** (`CURRENT_PROJECT_VERSION`) must go up for every upload, including uploads that are rejected or only reach TestFlight. Bump it in both app configurations (Debug and Release) in the same commit as the release notes.
- Archive from `main` with the **Release** configuration: Product → Archive, then Distribute App → App Store Connect.

### Release history

Add a row for every upload. The next upload must be build **9** or higher.

| Version | Build | Commit | Uploaded | What happened |
|---|---|---|---|---|
| 1.0 | 4 | `f0c112e` | 14 Dec 2026 | Passed Beta App Review. First build of the public TestFlight beta |
| 1.0 | 5 | `c67d537` | 15 Dec 2026 | TestFlight only. Same app code as build 4 |
| 1.0 | 6 | `af4bc62` (tag `v1.0`) | 15 Dec 2026 | Adds the iPhone Duo margin fix on the credentials screen (#54). Submitted for review 15 Dec, approved 16 Dec after a 24-minute review, and **released on the App Store on 16 Dec 2026** |
| 1.0.1 | 7 | `b06fb6c` | 24 Dec 2026 | Accessibility fixes (#61). Uploaded, never submitted: replaced by build 8 |
| 1.0.1 | 8 | `bc200d9` (tag `v1.0.1`) | 24 Dec 2026 | Build 7 plus better contrast on review filters and a shape for each sentiment (#63). Submitted, approved and **released on the App Store on 24 Dec 2026** |

### What's New in 1.0.1

```text
Trenics is now easier to read and easier to use with accessibility features.

• Text is easier to read in light mode, and with Increase Contrast turned on
• VoiceOver reads charts as short summaries and each review in one go
• Layouts hold up better at the largest text sizes
• With Reduce Motion on, onboarding stays still
• Filters, translate and other small buttons are easier to tap
• New colours for review sentiment, and clearer funnel labels
```

## When Apple approves it

Tag the commit that was uploaded and push the tag:

```bash
git tag -a v1.0 -m "Trenics 1.0" <commit>
```

```bash
git push origin v1.0
```
