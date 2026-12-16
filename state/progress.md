# Progress

## Mode
paused (cloud scheduled sessions make no changes; builds run on the Mac with ./scripts/autobuild.sh)

## How to run
On the Mac, in this folder: `caffeinate -i ./scripts/autobuild.sh`. It runs until a phone-test point, then `caffeinate -i ./scripts/autobuild.sh --go` after testing.

## Status
Milestone 1 (logic core) complete. P01 through P07 done.

## Next
P08 [Claude] HealthKit service and app architecture. Run: `claude`

## Last build
P07: `swift test --package-path NuMacroKit` passes 67 tests. No app code yet, so Steps 1 to 3 of the build loop were not run.

## Decisions
- 2026-12-16: Model split. [Claude] for planning, architecture, hard bugs, App Store and milestone reviews; [DeepSeek] (`cds`) for explicit build phases.
- 2026-12-16 P01: Event goals are `UserProfile.eventDate` on top of a normal goal (not a separate goal). Profile is stored as one encoded JSON blob in SwiftData so new fields don't need migrations. Current weight always comes from the weigh-in log, not the profile.
- 2026-12-16 P07 review: Formulas match plan 2.3. Changes from the original P02 to P06 steps:
  - Katch-McArdle only with a body-scan value; lean users lose at most 0.5% a week.
  - Observed rate uses daily averages, not the lagging trend.
  - Planned rate comes from the final calories (after floors and doctor limits), so nothing is overpromised. Macros fit inside a low doctor cap.
  - Weekly check ignores weight history from before the plan, doesn't wind up at a limit, and can now recover when someone at the calorie floor loses too fast.
  - `ThreePathProjection.make` added, also ignoring pre-plan history. Older saved profiles still decode.
  - The app calls only the Kit entry points listed in plan 2.7. P10 to P14 updated to match.

## Known issues
- The "no change" line is flat for now. Using the pre-app Health trend (plan 2.4) needs a sensible cap first, or a short trend gets stretched over a year.
- After a calorie change, the 14-day rate still includes a week of old data, so two changes in a row can overshoot slightly. Steps are small (100 to 150 kcal).
