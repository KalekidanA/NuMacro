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
- [ ] P10: Fresh install (or after Delete all data) opens onboarding with "Step 1 of 8" and a progress bar.
- [ ] P10: Pick a goal, set a goal weight, then go forward and back. Your goal, pace and goal weight stay filled in.
- [ ] P10: Enter height 175 cm: the caption shows about 5 ft 9 in. Enter a height and weight near BMI 18.5 with Lose fat: it offers Choose Maintain and stops Continue.
- [ ] P10: On Health, tap Connect Apple Health and allow access. Empty About you fields fill from Health, filled body fat says "From Apple Health", and the scale tip shows.
- [ ] P10: Type a body fat number on About you, then connect Health: your typed number is kept and says "Your own estimate".
- [ ] P10: On Training, change experience, days, session length, equipment and daily activity, go back and forward: answers stay.
- [ ] P11: On Limits, pick a couple of injuries and set a doctor calorie cap, go back and forward: answers stay. Enter a calorie minimum above the maximum: Continue shows the plain error.
- [ ] P11: On Food, pick diet tags and allergens, add two liked foods and remove one, go back and forward: they stay.
- [ ] P11: On Agreement, the I agree button is off until "I'm 18 or older" is on. Tap Read the Terms of Use: the full terms open in a sheet and Done closes it.
- [ ] P11: On Summary, daily targets and a three-line weight chart show, and a low doctor calorie cap is respected in the targets.
- [ ] P11: Tap Start my plan: you land on Today. Close and reopen the app: onboarding is skipped and Today shows.
- [ ] P12: Today shows the hero with your goal and "Day X", the orange Log weight button, Calories and Protein tiles matching your onboarding Summary, Trend weight and a Coach note.
- [ ] P12: Tap Log weight: the sheet opens with your trend weight pre-filled. Change it to today's reading and save: the sheet closes, Trend weight updates immediately and "Weighed in today" replaces the button.
- [ ] P12: In the Log weight sheet, clear the field and tap Log weight: a plain error shows and the sheet stays open. Tap Cancel to close.
- [ ] P12: With Apple Health disconnected (fresh install, skip it in onboarding), Today shows the Apple Health card. Tap Connect Apple Health and allow access: the card disappears.
