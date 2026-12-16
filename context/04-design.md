# 04 Design philosophy: psychology-driven UX

Read this before designing or changing any screen. It applies to every screen, not just the home screen. The result should feel intuitive, polished, purposeful and effortless to use.

## Before building each screen, answer these five questions
Write the answers as a short comment at the top of the screen's main view file.
1. What is the user's primary objective here?
2. What information matters most?
3. What is the one primary action?
4. What can be removed or simplified?
5. How does the screen show progress and give feedback?

## Principle 1: Goal Gradient Effect (design for progress)
People push harder as they see themselves getting closer to a goal.
- Make progress visible: rings, bars, step counters ("Step 2 of 4"), day X of N, checkmarks.
- Break multi-step processes into small, clearly numbered steps so they feel manageable.
- Acknowledge every completed action: a checkmark animation, a haptic, a short message ("Meal logged").
- Show completion states (a full ring, a "Done for today" state) so finishing feels rewarding.

## Principle 2: Von Restorff Effect (clear visual hierarchy)
The thing that stands out is the thing people notice and remember.
- One visually distinct primary action per screen (filled accent button). Secondary actions are quieter (plain or bordered).
- Direct attention with contrast, spacing, type size and weight, icons, and selective color. Use the accent color sparingly so it keeps its meaning.
- Highlight the single most important number or message on each screen.
- Never give every element equal visual weight.

## Principle 3: Choice Overload (simplify decisions)
Too many options slow people down and make them choose nothing.
- Remove anything that doesn't serve the screen's primary objective.
- Group related features into clear categories (tabs, sections, segmented controls).
- Use search and filters when a list grows past what fits comfortably on one screen.
- Use progressive disclosure: advanced options live behind "More" or in Settings, not on the main screen.
- Offer good defaults so most users never need to change anything.

## Overall requirements
- Usability before decoration. Every element earns its place.
- Clean, intentional, visually balanced layouts with generous whitespace.
- Consistent spacing, typography, colors and components. Define them once (a `Theme` file: spacing scale, corner radius, colors, text styles) and reuse them everywhere.
- Responsive interactions with immediate, clear feedback (pressed states, haptics, animations under ~0.3 s).
- Design all four states for every screen that loads or lists data:
  - **Loading:** skeleton or short progress, never a blank screen.
  - **Empty:** friendly line explaining what goes here plus one action to fill it.
  - **Success:** clear confirmation of what just happened.
  - **Error:** plain explanation and a way to fix or retry.
- Avoid generic AI-made dashboard looks: no grids of identical cards, random gradients, decorative charts, emoji clutter, or stat tiles that don't drive a decision.
- Never add visual elements just to make a screen look busy.

## Review checklist (run before calling a screen done)
- [ ] The five questions are answered at the top of the file.
- [ ] Exactly one primary action stands out.
- [ ] Progress and completion are visible where the user is working toward something.
- [ ] Nothing on screen could be removed without losing value.
- [ ] Loading, empty, success and error states exist where relevant.
- [ ] Spacing, colors and type come from `Theme`, not one-off values.
- [ ] Works in Dark Mode and at the largest Dynamic Type size.
