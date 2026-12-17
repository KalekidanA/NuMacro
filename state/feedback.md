# Feedback from device testing

Write what you see on the iPhone here, one line per item. The AI works through unchecked items and ticks them off.

Tip: say the screen, what happened, and what you want instead.
Example: `- [ ] Today screen: protein ring label is cut off at large text. Wrap it to two lines.`
Add "build now" to an idea if you want it done now instead of saved for later.

## Open
- [ ] P26 is waiting for Kal's Milestone 4 phone test (2026-12-17). Check the unticked items in `state/phone-tests.md`, write anything wrong here, tick this line, then run `caffeinate -i ./scripts/autobuild.sh --go`. P26 has not been started. The autobuild skipped this stop by mistake: it cuts phase titles to 120 characters, which dropped the STOP mark at the end of P26 (P30 had the same problem). The mark now comes first in both titles.

## Done
- [x] Settings (build now): let me correct every onboarding answer later, not just name, goal, pace and goal weight. Bulk calories read 2,370 because daily activity was too low and couldn't be changed. (built in P13c; phone checks are in `state/phone-tests.md`)
- [x] Units (build now): choose imperial (lb, ft/in) or metric (kg, cm) during onboarding and change it any time in Settings, before Milestone 3. (built in P13b; phone checks are in `state/phone-tests.md`)
- [x] Today and Progress hero: the goal line under the title ("Add size and strength with a small food surplus.") was half hidden by the sheet that overlaps the hero. (fixed 2026-12-17: `HeroHeader` takes `overlap` and lifts its text by it; Today and Progress pass `Theme.Radius.sheet`. Not compiled in the cloud.)
- [x] Progress chart: the orange fill spilled out of the chart card down to the tab bar, because it filled from 0 kg. (fixed 2026-12-17: the fill starts at the bottom of the visible range and the plot is clipped; Your pace is drawn on top of Full plan so the orange line shows when they match, `ThreePathChart.swift`. Not compiled in the cloud.)
- [x] Onboarding Goal step: the Build muscle description showed only the top half of the line, cut off by the bottom of its card. (fixed 2026-12-17: choice cards now take the full width and report their full wrapped height, `OnboardingChoice` in `Sources/Features/Onboarding/OnboardingFlow.swift`. Not compiled in the cloud; the next Mac build checks it.)
- [x] Milestone 2 phone test (2026-12-17): Kal says the app looks and works great on the iPhone.
