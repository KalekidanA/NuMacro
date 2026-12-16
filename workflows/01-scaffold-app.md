# Workflow 01: scaffold a new app

Use when starting a project or when `project.yml` still says `AppName`.

1. **Read the spec.** From `state/plan.md`, note: app name, publisher, bundle ID, capabilities (HealthKit, App Groups, notifications, camera, etc.), Info.plist usage keys, and the `Sources/` folder layout.
2. **Confirm identity.** Check publisher and bundle ID pattern in `context/01-identity.md`.
3. **Update `project.yml`:**
   - Replace every `AppName` with the app name (target, test target, scheme).
   - Set `PRODUCT_BUNDLE_IDENTIFIER` for the app and `<bundleID>.tests` for tests.
   - Add each Info.plist usage string as `INFOPLIST_KEY_<Key>: "plain, friendly sentence"`.
   - For capabilities that need entitlements (HealthKit, App Groups, iCloud), add under the app target:
     ```yaml
     entitlements:
       path: Sources/AppName.entitlements
       properties:
         com.apple.developer.healthkit: true
         com.apple.developer.healthkit.access: []
     ```
     XcodeGen writes the `.entitlements` file for you.
4. **Create folders** under `Sources/` and `Tests/` exactly as the plan lists. Add an `Assets.xcassets` in `Sources/Resources/` with `AppIcon` and `AccentColor` (light/dark) sets.
5. **Minimal app that compiles:** `Sources/App/<AppName>App.swift` (with `@main`, SwiftData `modelContainer`) and `Sources/App/RootView.swift` showing a placeholder-free welcome screen.
6. **Run the build loop** in `context/03-build-loop.md`. Fix until `** BUILD SUCCEEDED **`.
7. **Log it** in `state/progress.md`: status, files created, decisions, next step.
8. Tell Kal: open `<AppName>.xcodeproj`, select his Team under Signing & Capabilities once (or set `DEVELOPMENT_TEAM` in `project.yml`), and run on his iPhone.
