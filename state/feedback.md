# Feedback from device testing

Write what you see on the iPhone here, one line per item. The AI works through unchecked items and ticks them off.

Tip: say the screen, what happened, and what you want instead.
Example: `- [ ] Today screen: protein ring label is cut off at large text. Wrap it to two lines.`
Add "build now" to an idea if you want it done now instead of saved for later.

## Open
- [ ] Units (build now): choose imperial (lb, ft/in) or metric (kg, cm) during onboarding and change it any time in Settings, before Milestone 3. (planned as P13b in state/plan.md)

## Done
- [x] Onboarding Goal step: the Build muscle description showed only the top half of the line, cut off by the bottom of its card. (fixed 2026-12-17: choice cards now take the full width and report their full wrapped height, `OnboardingChoice` in `Sources/Features/Onboarding/OnboardingFlow.swift`. Not compiled in the cloud; the next Mac build checks it.)
- [x] Milestone 2 phone test (2026-12-17): Kal says the app looks and works great on the iPhone.
