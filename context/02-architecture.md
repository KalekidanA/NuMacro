# 02 Architecture: hard technical rules

These rules apply to every file. `state/plan.md` may add to them, and only `state/plan.md` may relax one (it must say so explicitly).

## Language and frameworks
- Swift 6.0 language mode with `SWIFT_STRICT_CONCURRENCY = complete`. Zero concurrency errors; aim for zero warnings.
- SwiftUI for all UI. SwiftData for persistence. Observation (`@Observable`) for view models. Swift Charts for charts.
- 100% native Apple frameworks. No third-party packages, SDKs, analytics, network calls or API keys unless `state/plan.md` names them.
- Minimum deployment target iOS 26.0. iPhone only.

## Structure
- MVVM: views stay thin, logic lives in plain structs/services, view models are `@Observable` and `@MainActor`.
- Folder layout under `Sources/` follows `state/plan.md`. Tests mirror it under `Tests/`.
- Pure logic (math, planners, generators) is written as `struct`s with no UI or SwiftData imports, so it is easy to unit test.

## Determinism
- The same inputs must always produce the same output.
- No `random()`, `shuffled()`, `randomElement()`, or ordering by `UUID`, `hashValue` or `Set`/`Dictionary` iteration order.
- Variety comes from fixed rules, e.g. `items[dayIndex % items.count]`, after sorting by a stable key (id or name).
- Dates: use an injected `Calendar` and "today" value in logic so tests are repeatable.

## Concurrency and safety
- UI and view models: `@MainActor`. Shared services: `actor` or `@MainActor` class. Value types crossing actors: `Sendable`.
- Wrap framework types that are not `Sendable` (e.g. HealthKit objects) behind an actor and pass plain value types out.
- No force-unwraps (`!`, `try!`, `as!`) unless provably safe, with a `// SAFETY:` comment explaining why.
- Handle denied permissions (HealthKit, notifications, camera) gracefully. The app must stay usable.
- Store data in metric/base units; convert only for display.

## Project configuration
- `project.yml` (XcodeGen) is the single source of truth for targets, settings, capabilities, entitlements and Info.plist keys.
- Run `xcodegen generate` after any change to `project.yml` or after adding/removing files.
- Never edit `.xcodeproj` / `.pbxproj` by hand. The `.xcodeproj` is generated and git-ignored.
- `GENERATE_INFOPLIST_FILE: YES`. Add Info.plist keys as `INFOPLIST_KEY_<Key>` build settings in `project.yml`. Do not add a separate `Info.plist` file unless the plan requires a key that cannot be set that way.
- Bundled resources (JSON, assets) live in `Sources/Resources/` and are picked up by the target's `sources` path.

## Code style
- Every Swift file starts with: `// Path/FileName.swift — purpose` (path relative to repo root).
- Complete code only: no `// TODO`, no stubs, no `fatalError("not implemented")`, no placeholder views.
- Small files (aim under ~300 lines). One main type per file.
- All user-facing strings ready for `Localizable.xcstrings` (use `String(localized:)` or `Text("...")` literals).
