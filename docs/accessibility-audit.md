# Accessibility audit, 23–24 December 2026

What was checked, what changed, and what still needs a person with a phone. The work is on the `feat/accessibility-fixes` branch.

## How it was tested

- **Automated audit.** Apple's accessibility audit (`performAccessibilityAudit`) ran over onboarding, the form, the key guide, the dashboard, the app hub, Profile and the three analytics pages. Each build was audited in light mode, in dark mode, and at the largest text size (AX5).
- **By hand.** The accessibility tree was read screen by screen, with sample data, on an iPhone 18 Pro simulator (iOS 27.2).
- **Settings.** Reduce Motion and Increase Contrast were turned on and compared with the default.
- **Unit tests.** The full unit test suite passes, including new tests for the spoken text.

The audit harness lives outside the repo, so it isn't part of the test plan.

## Automated results

Both builds were run with the same version of the harness. The table counts elements that are on screen. It leaves out ones behind the navigation bar or past the edge, where the audit can't judge them.

| Finding | Light, before → after | Dark, before → after | AX5, before → after |
|---|---|---|---|
| Contrast failed | 51 → 21 | 39 → 15 | 18 → 8 |
| Contrast nearly passed | 143 → 1 | 5 → 1 | 0 → 0 |
| Touch area too small | 36 → 14 | 36 → 14 | 3 → 3 |
| Text clipped | 8 → 20 | 8 → 20 | 6 → 1 |
| Possibly inaccessible text | 6 → 2 | 6 → 2 | 3 → 3 |
| Dynamic Type partly or not supported | 92 → 83 | 90 → 83 | 51 → 31 |
| **Total** | **336 → 141** | **184 → 135** | **81 → 46** |

The three runs together went from 601 to 322. The "after" figures are from the build with the bright chart and icon colours restored. Onboarding screens audited twice are counted once. One dark run on a brand new simulator reported 60 contrast failures, including plain white text on black. A second run on the usual simulator gave the 15 in the table.

### What the remaining findings are

- **Text clipped went up.** Each guide step is now spoken as "Step 1: …", which is longer than the title on screen, so the audit reports it as cut off. That accounts for 16 of the 20. The other four in light mode are "Sample data", "−32%", "Account Label" and the form's footer. All four are whole on the screenshots.
- **Touch area.** What's left isn't tappable: the page dots, the "Updating" spinner, and the rating and sentiment rows.
- **Contrast.** "Updated just now", which sits on the background gradient, is readable on the screenshot. "What does it mean?" is plain black or white text. The selected "Active" badge (4.35:1) and a selected star filter (4.32:1) were just under the 4.5:1 target in light mode. Build 8 lightens both backgrounds, and the star filter is now 4.65:1. Others are just under the navigation bar. Some have no name in the report and weren't traced.
- **Dynamic Type.** Mostly small text. The AX5 screenshots that were viewed show it growing, but the findings weren't checked one by one.

## Findings and fixes

| Finding | Now | Checked by |
|---|---|---|
| Form fields lost their name once filled in | Each field keeps its name: "Issuer ID", then the text | Tree, with text typed in |
| Combined charts were read as "2 Metrics" | One stop with a summary per series: start, end and highest value with dates | Tree, all four charts |
| Day 1, 7 and 28 cards said "0%" and "no change" | Only the figure and "Retained" | Tree (Day 1 and 7) |
| Low contrast in light mode | New colours for small text: secondary, accent, positive, negative, warning and link. Charts, icons and stars keep their bright colours | Audit, screenshots |
| Text cut off at AX5 | Theme chips wrap, step numbers fit, funnel labels sit above their bars | AX5 screenshots |
| Decorative images were read out | Hidden | Tree |
| Onboarding ignored Reduce Motion | The illustration stays still and pages only fade | Frames compared: old build moves, new build doesn't |
| Nothing announced after a change | Announcements for loading, form errors, translation errors and account switches | **Code only, not heard** |
| Small touch areas | Filter chips, clear, translate and link buttons are at least 44 pt | Audit, tree |
| A review took about five stops | One stop per review | Tree |
| The funnel's conversion rate was read apart from its stage | One stop per stage: "Impressions, 67.3K, 22.4% convert to Product Page Views" | Tree, unit test |
| Chart lines differed only by colour | Downloads is dashed, and deletions are bars | Screenshots |
| Missing headings, and "DE" read as one | "Your Apps" and the form title are headings. The avatar button is "Profile" | Tree |
| Odd readings ("1 reviews", "5★", "7D") | "1 review", "5 stars", "7 days" | Tree, unit tests |
| The selected sentiment filter was 2.8–3.0:1 in light mode | Its text uses the darker text colours: 4.9:1 or more in light, higher in dark | Calculated, screenshot |
| A theme's sentiment was shown by dot colour alone | Each sentiment has its own shape: up triangle, circle, down triangle | Screenshots |
| Rating stars didn't grow with the text | They scale | Code |
| Overview was read in the wrong order after opening | Header first, then its contents | Tree, right after opening |

Each new colour also has a stronger version for Increase Contrast, and so do the stars. The change was visible on the Reviews page, the only page compared.

**Build 8** was audited again in light and dark: contrast findings in light went from 22 to 19, and dark stayed at 16. The unnamed ones were checked on three light screenshots, where the only faint text was the disabled Save button and rows sliding under the navigation bar. AX5 wasn't rerun.

**Sentiment colours** were changed after the audit in the table. They are now a teal, a purple-grey and a coral that pass 3:1 on the page background in light and dark, with a gap between the parts of the ring.

**Known limit:** yellow stars (1.5:1), and orange and green shapes (2.2–2.3:1), are below the 3:1 target for graphics on white. This was chosen to keep the design bright. Ratings are spoken. On a review card, a sighted reader has only the stars.

## Visible design changes

- Secondary text is slightly darker in light mode throughout the app.
- Small coloured text (changes, errors, "Demo") is darker in light mode. The icons beside it keep the bright colour.
- Funnel labels sit above the bars instead of on them. The bars keep their original colours.
- The Overview card opens and closes from its header area only, not from anywhere on the card.
- Charts have their own legends, and the downloads line is dashed.

## Tested on an iPhone

On 24 December 2026 the owner tried 1.0.1 (7) on an iPhone 17 with VoiceOver and reported it fine, apart from two things: the funnel's conversion rate was a separate stop (fixed above), and scrolling with VoiceOver was hard. The pages use standard scroll views, which VoiceOver scrolls with a three-finger swipe, so no code was changed for scrolling. The report didn't go through the list below item by item, so it stays open.

## Not confirmed yet

These need a real iPhone:

- [ ] VoiceOver by ear, on every screen
- [ ] Audio Graphs on the four charts
- [ ] Announcements: finish loading a page, save a wrong key, switch accounts
- [ ] Voice Control and Switch Control

On the App Store page, claim only what has been tested. Leave Voice Control out until it has been tried. The owner confirmed VoiceOver on 24 December 2026. Labels go live as soon as they are published, so publish them after 1.0.1 is released.
