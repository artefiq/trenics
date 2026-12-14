# Trenics

*by Trenics Team*

All your App Store numbers in one place, on your phone, explained in plain language.

Trenics is an iOS app for developers who ship on the App Store. Connect an App Store Connect API key and it shows impressions, retention and reviews for every app you own, across every account, with on-device AI that tells you what the numbers mean and what to do next.

## Why

**Your numbers are hard to reach.** App Store Connect spreads the figures indie developers check every day across slow web pages and downloadable reports. Checking "how is my app doing?" for several apps, or several accounts, takes many clicks and some spreadsheet work.

**Numbers alone don't say what to do.** A drop in impressions or a cluster of one-star reviews matters only once you know why and what to change. Trenics turns the data into findings and next steps.

**Your data should stay yours.** AI insights run on the device with Apple's Foundation Models, and reviews are translated with Apple's on-device Translation framework. Nothing goes to a third-party server. Your private key is stored in the Keychain.

## Features

- **Dashboard** for every app on an account, with an account overview and a *Needs attention* card that picks the app most worth opening right now
- **Multiple accounts**: add several App Store Connect keys and switch between them from your profile
- **Impressions, retention and reviews** pages for each app, with time ranges, breakdowns and charts
- **AI insights**: summaries, findings in plain language, suggested actions, and review themes, all generated on the device
- **On-demand translation** of reviews written in other languages
- **Daily caching**, so reopening the app doesn't refetch reports Apple only updates once a day
- **Sample data**: try every screen with three made-up apps, no API key needed
- **Accessible**: VoiceOver labels and Audio Graphs on every chart, and layouts that hold up at the largest text sizes
- **Dark mode**

## How it works

Everything except the App Store Connect API runs on the device:

```mermaid
flowchart LR
    subgraph Device["iPhone"]
        Views["SwiftUI views"]
        Stores["AccountsStore<br/>AnalyticsSession"]
        Loaders["Loaders & report fetcher"]
        Cache[("Disk cache<br/>daily reports, weekly icons")]
        Keychain[("Keychain<br/>.p8 private keys")]
        AI["Foundation Models<br/>insights & review themes"]
        Translate["Translation framework<br/>review translation"]

        Views --> Stores --> Loaders
        Keychain --> Stores
        Loaders <--> Cache
        Loaders --> AI
        Views --> Translate
    end

    Loaders -- "ES256-signed JWT" --> ASC["App Store Connect API<br/>Analytics Reports & Customer Reviews"]
```

Impressions and retention come from Apple's Analytics Reports pipeline (report request → reports → instances → segments → gzipped TSV). That costs several calls per app, and Apple refreshes it about once a day, so results are cached for the day and each metric is allowed to fail on its own. Reviews are a single call and are refreshed more often.

A first session goes like this:

```mermaid
flowchart TD
    A["Onboarding"] --> B["Connect App Store Connect API key<br/>Issuer ID · Key ID · .p8"]
    B --> C["Dashboard<br/>account overview + Needs attention"]
    C --> D["App hub"]
    D --> E["Impressions"]
    D --> F["Retention"]
    D --> G["Reviews"]
    E & F & G --> H["On-device AI insights<br/>findings · next steps"]
    C --> P["Profile<br/>switch or add accounts"]
```

## Requirements

- Xcode 26 or later
- An iPhone or simulator running iOS 26 or later. AI insights need a device that supports Apple Intelligence; other devices still get the numbers.
- An App Store Connect API key with the **Admin** role

## Getting started

1. Clone the repo and open `Trenics.xcodeproj` in Xcode.
2. To run on a real iPhone, set your signing team once. Simulator builds skip this step.

   ```bash
   echo 'DEVELOPMENT_TEAM = YOUR_TEAM_ID' > Config/Signing.local.xcconfig
   ```

   Find your team ID in Xcode → Settings → Accounts. This file is git-ignored, so each developer keeps their own. Don't set the team in **Signing & Capabilities**: Xcode saves that choice to the shared project file.
3. Choose the **Trenics** scheme and an iOS 26 simulator or device, then run.
4. Create an API key in App Store Connect under **Users and Access → Integrations → App Store Connect API**, with **Admin** access. Download the `.p8` file; Apple only lets you download it once.
5. In the app, enter the Issuer ID, Key ID and the contents of the `.p8` file. The in-app guide walks through each step.

To look around without a key, tap **Try with sample data** on the last onboarding page. The demo account has three made-up apps, each telling a different story (a launch that's growing, an app losing reach, and one with a crash bug its reviews complain about). It never contacts App Store Connect. Leave it from the profile.

> [!NOTE]
> On a new key, Apple can take **24–48 hours** to start producing analytics reports. Reviews show up right away; impressions and retention fill in once Apple's reports are ready.

## Project structure

```text
Config/
└── Signing.xcconfig        # shared signing; includes your Signing.local.xcconfig
Trenics/
├── TrenicsApp.swift        # entry point: onboarding or dashboard
├── Localizable.xcstrings   # String Catalog (English)
├── PrivacyInfo.xcprivacy   # privacy manifest
├── Models/                 # API resources, page models and metric maths
├── Utilities/
│   ├── APIClient.swift     # App Store Connect client
│   ├── AccountsStore.swift # accounts; keys live in the Keychain
│   ├── Analytics/          # report fetching, caching, AI insights, translation
│   ├── Networking/         # retries, rate limiting, user-facing errors
│   └── Demo/               # the sample-data client and its story
└── Views/
    ├── Onboarding/
    ├── Credential/         # API key entry and setup guide
    ├── Dashboard/
    ├── AppStats/           # per-app hub and the Impressions, Retention and Reviews pages
    ├── Profile/
    ├── Layouts/            # the textured background behind the screens
    └── UIComponents/       # shared components, grouped by screen
TrenicsTests/               # Swift Testing suites, with recorded API fixtures
docs/                       # code tour, test plan, privacy policy, release checklist
```

[docs/code-tour.md](docs/code-tour.md) walks through every screen and the conventions for strings and accessibility.

## Running the tests

In Xcode, press **⌘U** with the **Trenics** scheme. From the command line:

```bash
xcodebuild test -project Trenics.xcodeproj -scheme Trenics -destination 'platform=iOS Simulator,name=iPhone 17'
```

The tests use Swift Testing and never touch the network: API calls are answered from fixtures in `TrenicsTests/Fixtures`. Account tests keep keys in memory; only `KeychainHelperTests` uses the simulator's Keychain, under its own service name.

## Privacy

Trenics collects no data. Keys stay in the Keychain, AI runs on the device, and the only server it talks to is Apple's. See the [privacy policy](https://trenics-website.vercel.app/privacy) (source: [docs/privacy.md](docs/privacy.md)). [docs/release.md](docs/release.md) has the App Store privacy answers and the release checklist.

## Team

- **Ahmad Taufiq Hidayat** ([@artefiq](https://github.com/artefiq)): dashboard, profile, app list, UI polish
- **Ida Bagus Putu Ryan Paramasatya Putra** ([@GustuRyan](https://github.com/GustuRyan)): App Store Connect analytics, on-device AI insights, credentials and multiple accounts
- **Agatha Paskaline** (Aline): design lead
- **Adi Artha Wibawa**: UI/UX design

Trenics is published on the App Store by Ahmad Taufiq Hidayat.

## License

Copyright © 2026 Ahmad Taufiq Hidayat, Ida Bagus Putu Ryan Paramasatya Putra, Agatha Paskaline, Adi Artha Wibawa. All rights reserved.

No part of this code may be copied, modified, or distributed without written permission from the copyright holders.
