# 06 Visual style: Kinetic Athlete (Kal's choice)

Read this with `context/04-design.md` before building or changing any screen. Reference mockups (dark and light Today screen): https://claude.ai/artifact/LTy6xsDLTdawG1TmcedJxq, artboards "3. Kinetic Athlete (dark)" and "(light)".

## The feel
Photo-led, energetic and premium, like a top sports brand (Nike Training Club, Whoop). Big confident type, real athletic photography, one bold orange accent, calm surfaces around it. Never cartoonish, never a generic dashboard.

## Themes
- Follow the phone's Light/Dark setting by default. Settings > Appearance offers System, Light, Dark (stored as a user choice).
- Every color comes from `Theme` (DesignSystem) as a semantic token with light and dark values. No hard-coded colors in views.
- **Photo heroes stay dark in both themes** (dark overlay) so white headline type always reads. In light theme, content sits on a warm light sheet with a 28 pt top radius that overlaps the bottom of the hero.

## Color tokens
| Token | Dark | Light | Use |
|---|---|---|---|
| background | #0D0E10 | #F4F2EF | screen |
| surface | #17191C | #FFFFFF | cards |
| surfaceBorder | #24272B | none (soft shadow instead) | card edge |
| track | #2A2E33 | #ECE8E3 | progress bar/ring track |
| textPrimary | #FFFFFF | #111214 | |
| textSecondary | #A2A8AF | #5F6368 | labels |
| accent | #FF5A1F | #FF5A1F | filled buttons, bars, chart lines, badges |
| accentText | #FF8A57 | #C2410C | orange text on surfaces (meets 4.5:1) |
| positive | #7BE08C | #1E7A34 | gains toward goal |
| heroOverlay | black gradient 50% top, 0% at 30%, 85 to 100% bottom | same | over every photo |
Light-theme cards use a soft two-layer shadow (0 1 2 at 6% + 0 8 20 at 6%) instead of borders.

## Typography
- **Display:** Anton (SIL Open Font License, bundle the TTF in `Sources/Resources/Fonts`, register in `project.yml` with `INFOPLIST_KEY_UIAppFonts`). Use for hero titles (workout names, uppercase), big numbers (kcal, protein, weight) and record moments. Scales with Dynamic Type via `relativeTo:`.
- **Everything else:** SF Pro (system font) for labels, body, buttons. Section labels are small caps style: 11 to 13 pt, semibold to bold, +0.06 to 0.14 em tracking, uppercase.
- Buttons: uppercase, heavy weight, with an arrow or play glyph.

## Shape and depth
- Corner radius: 16 pt cards and buttons, 18 pt large cards, 28 pt sheets, capsules for chips/badges.
- Primary button: full width, 56 pt tall, accent fill, white text, soft orange glow shadow.
- Glass chips over photos: white 14 to 18% with blur (`.ultraThinMaterial`) and a hairline border.
- Charts: accent line 3 pt with a soft accent gradient fill below, a highlighted last point.

## Photography
- Every main screen has a purpose-led hero image: Today (today's workout type), Train (the session), Eat (food), Progress (a strength or physique moment).
- Bundle a curated set of licensed photos (Unsplash/Pexels license or Kal's own shoots), one per workout type (push, pull, legs, upper, lower, full body, cardio, rest day) plus food and progress images. Diverse people, real gyms, natural light. Store attribution in `Resources/Photos/CREDITS.md`.
- Until real photos are added, use the hero fallback: radial gradient #5A3A2A to #23201F to #121314 (dark) so screens never look broken.
- Never show a face cropped awkwardly behind text; keep the subject in the top 60% of the hero.

## Motion and feedback
- Subtle and quick: 0.2 to 0.35 s springs. Rings and bars fill on appear. A haptic plus a short orange flash for completed sets and personal records.
- Respect Reduce Motion (no fill animations, no parallax).

## Don'ts
- No extra accent colors beyond orange (positive green is only for progress toward goal).
- No emoji, no stock "fitness icons" clip art, no gradients except the hero overlay, chart fills and the fallback.
- No light-on-light text; check contrast in both themes.
