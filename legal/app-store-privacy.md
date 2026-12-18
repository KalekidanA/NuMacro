# App Store privacy answers (NuMacro)

For App Store Connect > App Privacy. Matches `Sources/PrivacyInfo.xcprivacy` and `legal/privacy-draft.md`. Checked against the code on 2026-12-18: the only network calls are `OpenFoodFactsClient` (barcode lookups) and `CloudKitFoodStore` (shared foods, off by default). No analytics, ads or third-party SDKs.

## Tracking
No. "Do you or your third-party partners use data for tracking?" = No. No tracking domains.

## Data collected
Answer **Yes, we collect data** and list one type only:

| Type | Linked to identity | Used for tracking | Purpose |
|---|---|---|---|
| Other Data Types (a shared food's barcode, name, brand and nutrition numbers) | No | No | App Functionality |

Why this one is listed: when Shared foods is switched on, those food fields go to a public CloudKit database. They describe a product, not a person, and carry no account identifier. It is off by default.

## Data not collected (leave unticked)
Health and Fitness (weight, body fat, workouts, steps are read from and written to Apple Health on the phone and never sent to us), Contact Info, Financial Info, Location, Sensitive Info, Contacts, User Content, Browsing and Search History, Identifiers, Purchases, Usage Data, Diagnostics.

Barcode lookups to Open Food Facts send only the barcode, app name and version, with no identifier, so they add nothing to the label. If Kal later sets a contact address for Open Food Facts, re-read this file.

## Other App Store Connect fields
- Privacy Policy URL: https://getupbeam.com/numacro/privacy (publish `legal/privacy-draft.md` there after Kal fills the placeholders).
- Age rating: 17+ is not needed for content, but the Terms require 18+; pick the rating the questionnaire gives (medical/health topics: "Medical/Treatment Information" = infrequent).
- Export compliance: `ITSAppUsesNonExemptEncryption` is NO in `project.yml`.
- Health: App Review will ask why HealthKit is used. Use the two usage strings in `project.yml`. No health data goes to iCloud or any server.
- Support URL and marketing text: Kal.
