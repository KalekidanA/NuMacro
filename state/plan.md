# Plan: NuMacro

## 1. The idea (Kal's vision)

**NuMacro is an all-round personal trainer and nutrition coach in your pocket.** It learns your body, goals and limits, then tells you how to train, what to eat and what to buy, and keeps adjusting as your body changes. It's built on known science and your own data, with as little friction as possible.

Who it's for: anyone who wants results (lose fat, build muscle, get stronger, get ready for an event, follow a doctor's guidance) without paying a trainer or doing spreadsheet math.

How it works in the user's life:
1. **Onboarding like a first session with a trainer.** Goals, body data, experience, schedule, equipment, injuries and restrictions, doctor guidance, food preferences and allergies. Pulls what it can from Apple Health. Recommends an inexpensive smart scale (e.g. RENPHO) if they don't have one. Ends with a personal summary: your targets, your program, your first week.
2. **Daily:** step on the scale (syncs via Apple Health), see today's workout and food targets, log food in seconds (search, barcode, quick add, or describe it in plain words).
3. **Training:** a program tailored to them from proven splits (Push/Pull/Legs, Upper/Lower, Full Body and more), with safe exercises for their injuries, pre-filled weights and automatic progressive overload.
4. **Nutrition:** calorie and macro targets from their BMR and activity, then recalculated from real data (weight trend, body-fat changes, logged intake). Simple meal ideas and a grocery list built from foods they like and can eat.
5. **Body scans and documents:** import a DEXA scan, InBody report, lab PDF or photo. NuMacro reads it, shows what it found for the user to confirm, and recalibrates targets and training.
6. **Event goals:** "Wedding in 45 days" or "Vacation in 8 weeks" builds a time-boxed plan with safe limits and a countdown.
7. **Learning to be independent:** every number has a short "why", weekly lessons build skills (reading labels, estimating portions, choosing weights), and the app gradually hands over more decisions to the user as they show they can do it.
8. **Progress that shows what consistency buys.** Every progress view shows three paths side by side (see 2.4): no change, your actual pace, and the full plan followed. Plus trend weight, body composition, strength gains, milestones, and a weekly check-in that explains what changed and why.

Principles:
- Science first: established formulas and training principles, conservative safety limits, every recommendation explainable.
- Low friction: the default answer is always ready; the user confirms or adjusts.
- Private: data stays on the phone unless a feature clearly needs the network (barcode lookup) and says so.
- Not professional advice, said once and calmly: a short onboarding agreement (like MacroFactor) and the full Terms of Use cover it. No scary banners or repeated warnings in the app. Doctor restrictions the user enters are respected as hard rules.
- Discipline over motivation: the app builds habits that work on good and bad days. Every day is a valid day to start or restart, with no guilt. Effort is acknowledged specifically and calmly, misses are just data plus a next step, and motivation is there when the user looks for it, never pushed. Reminders are rare and friendly. Voice rules in `context/05-coaching-voice.md`.
- Follows `context/04-design.md`: visible progress, one standout action per screen, few choices at a time.
- Look and feel: Kinetic Athlete (`context/06-visual-style.md`), photo-led and premium, light and dark themes.

Publisher: Upbeam Tech. Bundle ID: `com.upbeamtech.numacro`. iPhone first.

---

## 2. Technical approach (and why)

### 2.1 Structure
```
NuMacro/
  project.yml                XcodeGen: app, tests, local package
  NuMacroKit/                Swift package, Foundation only: all coaching science + tests
    Sources/NuMacroKit/
      Profile/     profile, goals, restrictions, injuries, preferences
      Body/        BMR (Mifflin-St Jeor, Katch-McArdle), TDEE, trend weight, body-comp model
      Energy/      targets, adaptive expenditure estimator, goal-rate engine, event planner
      Training/    exercise catalog, split library, program builder, progression, volume, deloads
      Nutrition/   food models, macro math, meal ideas, portion solver, grocery builder, tips
      Learning/    lessons, skill tracking, coaching hand-off levels
      Import/      parsers that turn recognized text into body-scan / lab values
      Resources/   exercises.json, foods (bundled database), lessons.json
    Tests/NuMacroKitTests/
  Sources/                   iOS app (SwiftUI)
    App/ Store/ Health/ Scanning/ FoodLookup/ Intelligence/ Reminders/ Features/ DesignSystem/ Resources/
  Tests/
```
**Why:** all the science lives in a Foundation-only package with full tests, so it runs and is checked on any machine, including cloud agents started from a phone. The app is a thin layer over Apple frameworks.

### 2.2 Stack choices
| Need | Choice | Why |
|---|---|---|
| UI | SwiftUI, `@Observable`, iOS 26+ | Modern, native, matches the design rules |
| Storage | SwiftData (user logs and choices only) | Plans and targets are recalculated, never stale |
| Health and scales | HealthKit with background delivery | RENPHO, Withings, Eufy and most smart scales already write weight and body-fat % to Apple Health. Direct Bluetooth scale protocols are proprietary and fragile, so Health is the reliable "direct" path |
| Workouts | HealthKit workout write; read steps and active energy | Credit for activity outside the gym |
| Food database | Bundled USDA FoodData Central subset (a few thousand common foods, public domain) in SQLite | Fast, offline search |
| Barcodes | VisionKit `DataScannerViewController` + Open Food Facts lookup (free, no key), cached locally | Only network call in the app; works offline after a scan is cached |
| Scans, PDFs, photos | PDFKit + Vision text recognition (document mode) | Reads DEXA/InBody/lab reports on-device |
| Understanding text | Apple Foundation Models (on-device, iOS 26) with structured output | Turns recognized report text into fields, and "two eggs and toast" into food entries. Free, private, no API key. Numbers are always checked by the Kit and confirmed by the user |
| Fallback | Manual forms | Phones without Apple Intelligence still get every feature, just with typing |
| Charts | Swift Charts | Native |
| Reminders | UserNotifications, rolling 7-day schedule | Stays under the 64 pending limit |
| Tests | Swift Testing | Exact expected values |

Photo-of-a-plate calorie estimates need a vision model that Apple doesn't provide on-device yet. That goes to "Later" (it needs a backend and has real cost per photo).

### 2.3 Coaching science (Kit)
**Energy**
- BMR: Mifflin-St Jeor by default; Katch-McArdle once a trusted body-fat value exists (DEXA beats scale estimates; scale body-fat is used only as a smoothed trend).
- Starting TDEE = BMR x lifestyle factor + training energy from the actual program, so the gym isn't double counted.
- **Adaptive expenditure:** once there are 14+ days of weigh-ins and logged intake, estimate true expenditure from energy balance (intake minus 7,700 kcal x trend weight change per kg), blended gradually with the previous estimate and limited to small weekly moves. Without logging, fall back to weight trend vs. goal rate.
- Trend weight: exponential smoothing that handles gaps; rate from a 14-day regression.

**Goals and rates**
- Lose fat: 0.5 to 1.0% body weight per week (slower for lean users). Build muscle: 0.25 to 0.5% per week by experience. Recomp, maintain and strength modes.
- Event goals: work back from the date, choose the fastest safe rate, and say plainly what is realistic in the time.
- Protein 1.6 to 2.2 g/kg (higher in a deficit), fat floor 0.6 g/kg, carbs fill the rest.
- Hard floors: calories never below BMR x 1.1 or a sex-based minimum; doctor-entered limits (calorie cap, sodium, sugar, foods to avoid, activity limits) override everything.

**Training**
- Split library: Full Body (2 to 3 days), Upper/Lower (4), Push/Pull/Legs (3 or 6), PPL + Upper/Lower hybrid (5), Body-part split (5), Strength-focused (3 to 4), Home dumbbell, Bodyweight, Beginner linear. The 70-day lean bulk is a program template, not the app.
- Program builder picks the split from goals, days, session length, experience and equipment, then fills slots from a catalog of 150+ exercises filtered by equipment, injuries and doctor restrictions (each exercise lists contraindications and safe alternatives).
- Volume by experience and goal (about 8 to 20 hard sets per muscle per week), rep ranges by goal.
- **Progressive overload:** double progression with reps-in-reserve check-ins; load jumps sized to the lift; stalls trigger a variation or a small reset; planned deload every 4 to 6 weeks or when performance drops.
- Intensity adapts to data: in a steep deficit or after a missed week, volume eases off; with good progress and recovery, it builds.

**Nutrition planning**
- Meal ideas from foods the user likes, filtered by allergies, diet and doctor rules. Simple recipes (5 ingredients or fewer), portions solved to hit macros, one-tap swaps that keep macros equal.
- Weekly grocery list grouped by store aisle with buyable amounts; optional batch-prep plan.
- Tips engine: short, specific tips tied to the user's current situation (e.g. "You're 30 g short on protein most days. Greek yogurt at breakfast fixes it.").

**Learning and independence**
- Lessons (2-minute reads) unlocked by situation, not a long course.
- Skill checks inside normal use (e.g. guess the protein before the label is shown). As skills grow, the app shows fewer prompts and more "you choose" moments. A "Coach mode" setting lets the user choose more guidance or more independence.

### 2.4 Three-path progress projection (Kit: `Projection/`)
Every main progress chart (weight or body composition toward the goal, and key strength lifts) shows three lines from the start date to the goal date:
1. **No change:** where the user would be with no training and their old eating habits (maintenance calories; pre-app weight trend if Health has one; strength flat).
2. **Your pace:** projected from the user's actual adherence so far (share of planned workouts done and days near targets) and their observed rate of change. Updates as they log. Even one workout or one on-target day moves this line.
3. **Full plan:** following every workout and hitting targets, using the goal rate and expected strength progression for their experience level.
- The actual measured data (trend weight, logged lifts) is drawn on top.
- Shown as estimates with soft bands, never as promises. Tapping a line explains it in one sentence.
- The gap between "your pace" and "full plan" is framed as available progress ("2 more sessions a week moves you to the top line"), never as failure.
- Kit tests: projections are deterministic, the three lines are ordered correctly, and "your pace" moves the right amount for a given adherence.

### 2.5 Terms of Use (user agreement)
- Source text: `legal/terms-of-use.md` (draft; Kal fills the bracketed fields and has it reviewed before public release).
- Onboarding has one short "Before we start" step: a two-sentence summary, a link to the full Terms (bundled in the app), "I'm 18 or older" and an "I agree" button. The app cannot be used until it's accepted.
- Store `acceptedTermsVersion` and acceptance date. If the bundled Terms version is newer, show the review-and-accept screen on next launch.
- Always available in Settings > About, next to the Privacy Policy.
- Also used as the custom EULA in App Store Connect and published at getupbeam.com/numacro/terms. A Privacy Policy is required by Apple before public release (Later list).

### 2.6 Coaching and re-engagement
- Coach notes, check-ins and celebrations follow `context/05-coaching-voice.md`.
- Milestones and personal records are detected in the Kit (e.g. first 10 workouts, new estimated 1-rep max, 2 kg toward goal, 4 weeks on protein target) and shown with a calm haptic moment.
- "Pick up where I left off" after any gap: recalculated targets, a lighter first session after 7+ days, no backlog of missed tasks.
- Re-engagement nudges only at 3, 10 and 30 days of inactivity, then stop.

---

## 3. Screens
- **Onboarding** (short steps with progress bar): Goal, About you, Health data and scale, Training, Limits (injuries, doctor guidance), Food, Before we start (short agreement, 18+), Summary with the three-path preview.
- **Today:** one primary action at a time (weigh in, log food, start workout), calories and protein left, today's workout, trend weight, coach note.
- **Train:** current program, session logger with pre-filled weights, rest timer, exercise swap, program library.
- **Eat:** food log (search, barcode, quick add, describe it), meal ideas, grocery list, prep plan.
- **Progress:** three-path charts for weight/body comp and main lifts, milestones and records, consistency, weekly check-in history, imported scans.
- **Learn:** lessons, skills, coach-mode level.
- **Settings:** profile, goals, limits, preferences, units, Health, reminders, data export and delete, About (Terms of Use, Privacy Policy, "How NuMacro calculates" with formulas and sources).

Tabs: Today, Train, Eat, Progress. Learn and Settings open from Today.

---

## 4. Phases (each one runs on the iPhone; the AI stops after each)

### Phase 1: Foundation, onboarding and targets
- [ ] NuMacroKit: Profile, Body, Energy (BMR, TDEE, goals, rates, safety floors, trend weight) + tests
- [ ] App shell, design system per `context/06-visual-style.md` (Kinetic Athlete: light + dark tokens, Anton + SF Pro, Appearance setting System/Light/Dark, hero photo component with fallback), tabs, SwiftData models
- [ ] HealthService: weight, body-fat %, height, age, sex, steps, active energy; background delivery
- [ ] Projection module (three paths for weight) + tests
- [ ] Full onboarding with safety acknowledgment, summary, three-path preview and scale recommendation
- [ ] Today with targets, trend weight, log weight
- [ ] Terms of Use acceptance (versioned) in onboarding; Settings > About (Terms, how it calculates)

### Phase 2: Training
- [ ] Exercise catalog, split library, program builder, progression, deloads, injury and restriction filters + tests
- [ ] Train tab, session logger, rest timer, swaps, Health workout write
- [ ] Strength three-path projection, personal records, "pick up where I left off" after gaps

### Phase 3: Food logging and adaptive targets
- [ ] Bundled food database, search, quick add, recents and favorites
- [ ] Barcode scanning with Open Food Facts lookup and cache
- [ ] "Describe your meal" logging with Foundation Models (manual fallback)
- [ ] Adaptive expenditure estimator + weekly check-in + tests

### Phase 4: Meal ideas, groceries and tips
- [ ] Preference and allergy filters, meal ideas, portion solver, swaps, grocery list, prep plan + tests
- [ ] Tips engine

### Phase 5: Scans, documents and doctor guidance
- [ ] Import DEXA / InBody / lab results from PDF, photo or document camera; confirm screen; recalibration
- [ ] Doctor-guidance rules wired into targets, foods and exercises

### Phase 6: Events, learning, progress and launch prep
- [ ] Event goals with countdown
- [ ] Learn tab, skill checks, coach-mode hand-off
- [ ] Progress tab with three-path charts and milestones; weekly check-in
- [ ] Reminders and the 3 / 10 / 30-day re-engagement nudges
- [ ] Copy review of every screen against `context/05-coaching-voice.md`; empty/loading/error states; accessibility pass
- [ ] TestFlight-ready

---

## 5. Later (do not build yet)
- Plate photo calorie estimates (needs a cloud vision model and backend)
- Pricing (Free / Pro, similar to Novadia's model), StoreKit 2
- Novadia sleep and wake data; recovery score from sleep, HRV and resting heart rate
- Apple Watch workout logging, widgets, Live Activities for rest timers
- iCloud sync across devices
- Affiliate link for the recommended scale
- Privacy Policy (required for App Store release), hosted at getupbeam.com/numacro/privacy; lawyer review of Terms and Privacy Policy before public launch
