# Progress

## Mode
paused (cloud scheduled sessions make no changes; builds run on the Mac with ./scripts/autobuild.sh)

## How to run
On the Mac, in this folder: `./scripts/autobuild.sh`. It picks `cds` or `claude` per phase and stops at phone-test points.

## Status
Milestone 1 in progress. P01, P02, P03 done.

## Next
P04 [DeepSeek] Trend weight and rate of change. Run: `./scripts/autobuild.sh` (or `cds`)

## Last build
P03: `swift test --package-path NuMacroKit` passes 20 tests (age, BMR, units, rounding, TDEE, goal rate, targets, macros).

## Decisions
- 2026-12-16: Model split. [Claude] for planning, architecture, hard bugs, App Store and milestone reviews; [DeepSeek] (`cds`) for explicit build phases.
- 2026-12-16 P01: Event goals are `UserProfile.eventDate` on top of a normal goal (not a separate goal). Profile is stored as one encoded JSON blob in SwiftData so new fields don't need migrations. Current weight always comes from the weigh-in log, not the profile.

## Known issues
None
