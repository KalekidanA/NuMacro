# TestFlight readiness review (P38, 2026-12-18)

Reviewed by Claude from the repo and `project.yml`. Not run on a device or the App Store Connect site.

## Ready (done in the repo)
- Privacy manifest `Sources/PrivacyInfo.xcprivacy`: no tracking, one collected type (Other Data, not linked), UserDefaults reason CA92.1. No other required-reason APIs found in app code.
- Usage strings for Health read, Health write and camera exist. No microphone, location, contacts or photo-library strings are needed (dictation is the keyboard microphone; photos come through the system picker).
- Entitlements: HealthKit and CloudKit container `iCloud.com.upbeamtech.numacro`.
- Export compliance key set. Portrait only, iPhone only, iOS 26.
- Privacy answers for App Store Connect: `legal/app-store-privacy.md`. Policy text: `legal/privacy-draft.md`.
- Terms and Privacy open from Settings (About, Privacy rows).

## Kal must do before the first upload
1. Set `DEVELOPMENT_TEAM` in `project.yml` (empty now), run `xcodegen generate`.
2. In the Apple Developer site, create the iCloud container `iCloud.com.upbeamtech.numacro` and deploy the CloudKit schema (record types and indexes) to Production. Without this, shared foods fail in TestFlight. See `state/phone-tests.md` (P31f).
3. The app icon files exist (light, dark, tinted); look at them once. Bump `CURRENT_PROJECT_VERSION` for each upload.
4. Fill the placeholders in `legal/privacy-draft.md` and `legal/terms-of-use.md`: legal name, support email, effective date. Publish the policy at getupbeam.com/numacro/privacy. Have a lawyer read Terms and Privacy before public launch.
5. Decide the Open Food Facts contact address (feedback choice 5). If one is added, update the privacy files.
6. Hero photos, exercise pictures and `CREDITS.md`: optional for TestFlight (placeholders are fine, Kal's answer to choice 4). Anything added must be licensed.
7. Archive in Release (not Debug). Check `NudgePlan.debugDelayMinutes` is `nil` and the debug-only code is excluded.
8. Run every open item in `state/phone-tests.md` on the iPhone first.
9. Terms version bump to 1.1 waits for a re-agree flow (see `state/feedback.md`).

## Review risks to know about
- Health claims: the app gives weight, food and training guidance. Keep App Store text free of medical claims; the Terms and onboarding already say it is not medical advice.
- Shared foods are user-generated content: App Review expects a way to report and block it. Report exists (3 reports hide a food) and Kal reviews later. Say this in the App Review notes.
- Give App Review a note on how to test: a Health-less path works (type weight), the camera is optional.
