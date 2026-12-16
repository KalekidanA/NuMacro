# Phone tests for Kal

Things to check on the iPhone. The AI adds items here when it can't check them itself. Tick what works; anything wrong goes in `state/feedback.md`.

## To check
Setup once: `xcodegen generate`, open `NuMacro.xcodeproj`, pick your Team under Signing & Capabilities, run on the iPhone. To keep the Team after the project is regenerated, put your Team ID in `DEVELOPMENT_TEAM` in `project.yml`.

- [ ] P08: The app opens to a Today tab with a "Connect Apple Health" button.
- [ ] P08: Tap it, allow everything. Your latest weight from Health shows on Today.
- [ ] P08: Add a weight in the Health app, go back to NuMacro. The new weight shows.
- [ ] P08: With NuMacro in the background, step on the smart scale. Open NuMacro: the weigh-in is already there.
- [ ] P09: Today shows the hero with the fallback gradient and "TODAY" in Anton, one full-width orange button, and three stat tiles (Trend weight, Weigh-ins, Apple Health).
- [ ] P09: Switch the iPhone between Light and Dark in Settings > Display & Brightness. Today's background, tiles and text change to match.
