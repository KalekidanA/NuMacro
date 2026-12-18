# Polish checklist (P37)

One line per screen and check. Ticked when checked in code and by tests; device checks are in `state/phone-tests.md`.

Checks: **States** = empty, loading and error states with calm words; **VO** = VoiceOver labels on controls, charts and tiles (decorative images hidden); **DT** = Dynamic Type up to the largest accessibility size without cut-off text; **RM** = Reduce Motion respected; **Tap** = 44 pt tap targets; **Color** = contrast in light and dark from `Theme`; **Copy** = voice rules in `context/05-coaching-voice.md`.

| Screen | States | VO | DT | RM | Tap | Color | Copy |
|---|---|---|---|---|---|---|---|
| Onboarding: Goal (incl. event row) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Onboarding: About you (incl. Import from a report row) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Onboarding: Health and scale | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Onboarding: Training | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Onboarding: Limits | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Onboarding: Food | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Onboarding: Before we start (Terms sheet) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Onboarding: Summary (mini chart has label and value) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Today (hero, cards, tiles, Learn row, Health card) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Log weight sheet | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Train (program, other days, swap sheet, exercise card) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Workout logger (sets, rest timer, exercise menu, skip) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Workout summary | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Eat: Log (bars, meals, undo row, empty state) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Add food (search, loading, no match, barcode states, one-tap) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Portion sheet and custom food sheet | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Quick add, Describe a meal, Shared food sheet | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Barcode scanner (checking and unavailable states) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Eat: Plan (loading card, planned meals, primary log, swaps, recipe sheet) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Grocery list (loading, empty, all ticked) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Cook ahead plan (loading, empty) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Progress (weight chart, strength chart, check-in card, body scans card) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Weekly check-in sheet | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Body scans list (empty, delete dialog) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Add scan (reading spinner, picker, errors) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Confirm scan (flags, clear buttons, save) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Learn list (unavailable copy, progress, coach offer) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Lesson and skill check | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Settings | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Your answers (EditAnswers, delete data flow) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Reminders (denied permission line, Open Settings) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Privacy (shared foods) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| About and How NuMacro calculates | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

## What changed in P37
- Dynamic Type: every `.font(.system(size:weight:))` now goes through `scaledFont(size:weight:)` in `Sources/DesignSystem/Fonts.swift`, which scales with `UIFontMetrics` and redraws on text size changes. Lesson number badge uses `@ScaledMetric`. Display font already scaled.
- Reduce Motion: `PrimaryButtonStyle`, `SecondaryButtonStyle`, onboarding step transitions, `WorkoutDayCard` and `ProgressBar` skip animation when Reduce Motion is on.
- VoiceOver: decorative SF Symbols hidden across Settings, About, Primary button, Agreement, About you, Health, planned meals and shared food actions; body fat scan chart now has a value summary; barcode scanner "Opening the camera..." loading is combined; scan reading view is combined; chart labels and values are present.
- Tap targets: meal chips, Add food quiet actions and card buttons brought up to 44 pt; Described food search rows to 44 pt; remaining 32 pt circle icons already sit in 44 pt buttons.
- Bugs fixed: Progress drew the weight chart twice; removed the duplicate.
- Copy: `Tests/CopyTests.swift` scans every `*Text.swift`, `ReminderText.swift` and `lessons.json` for em-dash, en-dash and banned words (error, invalid, failed, unsafe, warning, hurry). A lone em-dash is allowed only as the missing-number placeholder in `FoodText`. View string literals were reviewed by hand; no banned words or dashes found.
- Charts: `ThreePathChart` and `MiniThreePathChart` have labels and value summaries; body scan chart has a value summary.
- Settings, About, Health, About you and Terms rows hide decorative icons from VoiceOver.
