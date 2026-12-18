# Feedback from device testing

Write what you see on the iPhone here, one line per item. The AI works through unchecked items and ticks them off.

Tip: say the screen, what happened, and what you want instead.
Example: `- [ ] Today screen: protein ring label is cut off at large text. Wrap it to two lines.`
Add "build now" to an idea if you want it done now instead of saved for later.

## Open
- [x] Art batch 0 review (Claude with Kal, 2026-12-18): the equipment rendered white (barbell plates, dumbbell, bench) because the figure shading step cleared the prop materials. Fixed in `shading.py`. Before P41: delete `tools/exercise-figure/build/renders/male/*`, re-render batch 0 for the male figure (`fig.sh render --sex male --batch 0 --skip-done`, repeated until done), remake `review/batch-00.jpg`, and check that plates, dumbbells and the bench are black. The 3 poses themselves look right; no pose changes. (Done 2026-12-18 in P41: batch 0 re-rendered, plates, bench and dumbbell are black on the sheet.)

- [ ] Terms (P31f): the Shared foods section is in both Terms of Use copies, but the version stays 1.0. The existing agreement flow doesn't ask existing users to agree again when the bundled version changes (RootView only checks for a profile), so the bump to 1.1 was left out. Bump the version once that re-agree flow exists.
- [x] 2026-12-18: Kal tested Milestone 5 on the iPhone (meal plan, recipes, swaps, grocery list, cook ahead, data kept): all worked. Go ahead with P30.
Nothing blocks P26b to P29.

## Choices for Kal
Write your answer after the line and tick it. Only P31b (after Milestone 6) waits for 1 to 3. AI sessions: leave these alone until then.
- [x] 1. Branded foods: a trimmed part on the phone (works offline, no key, a bigger app), or online search of all 400,000 (needs a small server to keep the key safe)? Recommended: the trimmed part.
  Answer (Kal, 2026-12-18): trimmed part on the phone.
- [x] 2. Shared foods use CloudKit, which needs a paid Apple Developer membership. Do you have one for Upbeam Tech?
  Answer (Kal, 2026-12-18): yes, I have a paid Apple Developer membership.
- [x] 3. Reported shared foods: hide one by itself after 3 people report it, and you look at it later? Recommended: yes.
  Answer (Kal, 2026-12-18): yes, hide after 3 reports; I review later.
- [x] 4. Exercise pictures: is it fine to launch with the neutral placeholder if they aren't ready? If not, they must be in before P38.
  Answer (Kal, 2026-12-18): yes, launching with the placeholder is fine.
- [x] 5. Open Food Facts asks apps for a public contact address. Which one may NuMacro send (for example a support address)? Until then none is sent.
  Answer (Kal, 2026-12-18): none for now; I'll pick one before launch.

## Done
- [x] P26 was waiting for the Milestone 4 phone test. Autobuild was started with `--go` on 2026-12-17, so P26 ran. No phone results were written down, so the Milestone 4 items in `state/phone-tests.md` are still open.
- [x] Settings (build now): let me correct every onboarding answer later, not just name, goal, pace and goal weight. Bulk calories read 2,370 because daily activity was too low and couldn't be changed. (built in P13c; phone checks are in `state/phone-tests.md`)
- [x] Units (build now): choose imperial (lb, ft/in) or metric (kg, cm) during onboarding and change it any time in Settings, before Milestone 3. (built in P13b; phone checks are in `state/phone-tests.md`)
- [x] Today and Progress hero: the goal line under the title ("Add size and strength with a small food surplus.") was half hidden by the sheet that overlaps the hero. (fixed 2026-12-17: `HeroHeader` takes `overlap` and lifts its text by it; Today and Progress pass `Theme.Radius.sheet`. Not compiled in the cloud.)
- [x] Progress chart: the orange fill spilled out of the chart card down to the tab bar, because it filled from 0 kg. (fixed 2026-12-17: the fill starts at the bottom of the visible range and the plot is clipped; Your pace is drawn on top of Full plan so the orange line shows when they match, `ThreePathChart.swift`. Not compiled in the cloud.)
- [x] Onboarding Goal step: the Build muscle description showed only the top half of the line, cut off by the bottom of its card. (fixed 2026-12-17: choice cards now take the full width and report their full wrapped height, `OnboardingChoice` in `Sources/Features/Onboarding/OnboardingFlow.swift`. Not compiled in the cloud; the next Mac build checks it.)
- [x] Milestone 2 phone test (2026-12-17): Kal says the app looks and works great on the iPhone.
