# Progress

## Mode
paused (cloud scheduled sessions make no changes; builds run on the Mac with ./scripts/autobuild.sh)

## How to run
On the Mac, in this folder: `caffeinate -i ./scripts/autobuild.sh`. It runs until a phone-test point, then `caffeinate -i ./scripts/autobuild.sh --go` after testing.

## Status
Milestone 1 in progress. P01 through P06 done.

## Next
P07 [Claude] Milestone 1 review. Run: `claude`

## Last build
P06: `swift test --package-path NuMacroKit` passes 46 tests (adds three-path projection with baseline, adherence clamping, 50/50 observed-rate blend after 14 days).

## Decisions
- 2026-12-16: Model split. [Claude] for planning, architecture, hard bugs, App Store and milestone reviews; [DeepSeek] (`cds`) for explicit build phases.
- 2026-12-16 P01: Event goals are `UserProfile.eventDate` on top of a normal goal (not a separate goal). Profile is stored as one encoded JSON blob in SwiftData so new fields don't need migrations. Current weight always comes from the weigh-in log, not the profile.

## Known issues
None
