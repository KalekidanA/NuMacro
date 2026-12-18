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
| Food database | Bundled USDA FoodData Central subset (about 5,300 foods, public domain) as JSON, searched in memory (2.9) | Fast, offline search with no database code |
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
- Trend weight: exponential smoothing that handles gaps. The weekly rate is a 14-day regression on daily average weights (not the smoothed trend, which lags for new users) and needs 7+ weigh-in days covering 10+ days.

**Goals and rates**
- Lose fat: 0.5 to 1.0% body weight per week (at most 0.5% at or under 12% body fat for men, 20% for women). Build muscle: 0.25 to 0.5% per week by experience. Recomp, maintain and strength modes.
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

### 2.7 Data model (locked in P01)
**Kit value types** (`NuMacroKit/Sources/NuMacroKit`): `Profile/Enums.swift` (Sex, Lifestyle, Experience, Goal with `direction`, Pace, Equipment, Injury, DietTag, Allergen, UnitSystem, BodyFatSource, WeightSource), `Profile/UserProfile.swift` (UserProfile, DoctorLimits), `Body/WeightSample.swift`. A dated event is `UserProfile.eventDate` on top of a normal goal.

**Kit entry points (the app calls only these; never redo this math in views):**
| Need | Call |
|---|---|
| Current weight | `TrendWeight.latest(from:calendar:)?.kg`, else `profile.startWeightKg` |
| Daily targets | `Targets.make(profile:weightKg:offsetKcal:on:calendar:)`, offset = newest AdjustmentRecord's `offsetKcal`, else 0 |
| Weekly check | `WeeklyCheck.run(profile:samples:currentOffsetKcal:lastAdjustedWeekIndex:intake:today:calendar:)`. Save an AdjustmentRecord (week from `WeeklyCheck.weekIndex`) only when `reason.completesWeek` is true, and always save the returned offset |
| Weight chart | `ThreePathProjection.make(profile:samples:targets:adherence:today:calendar:)`, adherence from `AppModel.planAdherence(on:)` (food and workouts) |
| Strength chart | `StrengthProjection.make(...)`, through `AppModel.strengthLifts(on:)` |
| Goal weight reached | `GoalReached.check(profile:samples:today:calendar:)` |
| Height in feet | `UnitConverter.cmToFeetAndWholeInches(_:)` |

Changing the goal restarts the plan: `startDate` = today, `startWeightKg` = current weight, delete all AdjustmentRecords (their week numbers belong to the old start date).

**SwiftData models** (`Sources/Store/`, built in P08). Each maps to and from a Kit type with `init(_ kit:)` and `var kit`.
| Model | Fields |
|---|---|
| ProfileRecord | `profileJSON: Data` (encoded UserProfile), `termsVersion: String`, `termsAcceptedAt: Date`, `createdAt: Date`, `updatedAt: Date` |
| WeightRecord | `date: Date`, `kg: Double`, `source: String` (WeightSource raw), `healthKitUUID: String?` (unique when set) |
| AdjustmentRecord | `weekIndex: Int` (unique), `offsetKcal: Int`, `reason: String`, `createdAt: Date` |
Later milestones add their own models in their planning phase (workouts and swaps in P19, food entries in P21c, meal plans in P27b, scans in P30). Settings that are not health data use `@AppStorage`: `appearance` (system/light/dark), `unitSystem` mirror.

**App layer (built in P08).** `AppModel` (`Sources/App/AppModel.swift`) is the only place that reads or writes SwiftData, Apple Health and the weekly check. Screens get it with `@Environment(AppModel.self)` and never use `@Query`, `ModelContext` or HealthKit.
| Need | Use on `AppModel` |
|---|---|
| Is onboarding done | `profile != nil` |
| Weigh-ins, current weight | `samples` (oldest first), `currentWeightKg` |
| Daily targets | `targets(on:)` |
| Newest weekly check | `latestAdjustment` (`offsetKcal`, `reason`) |
| Finish onboarding | `completeOnboarding(_:termsVersion:)` |
| Edit profile (a new goal restarts the plan by itself) | `updateProfile(_:)` |
| Log a weigh-in (app + Apple Health) | `logWeight(kg:date:)` |
| Weekly check (saves by itself) | `runWeeklyCheck()` |
| Connect Apple Health, status | `connectHealth()`, `healthStatus` |
| Pre-fill from Health | `health.snapshot()` (any field can be nil), `health.dailyActivity(days:today:calendar:)` |
| Goal weight reached (nil until then) | `goalReached(on:)`, then `switchToMaintain()`, the goal editor, or `keepGoingPastGoal()` |
| Delete everything | `deleteAllData()` |

Previews use `PreviewData.model()`. Tests use `Tests/FakeHealth.swift`.

**Theme tokens** (`Sources/DesignSystem/Theme.swift`, built in P09), names exactly: colors `background, surface, surfaceBorder, track, textPrimary, textSecondary, accent, accentText, positive, heroOverlay`; spacing `xs 4, s 8, m 12, l 16, xl 20, xxl 28`; radius `card 16, cardLarge 18, sheet 28, capsule`.

### 2.8 Training design (set in P14, implemented in P15 to P20)
**Types** (`NuMacroKit/Sources/NuMacroKit/Training/`)
- `MuscleGroup`: chest, back, shoulders, biceps, triceps, quads, hamstrings, glutes, calves, core.
- `MovementPattern`, in this order: squat, hinge, lunge, horizontalPush, inclinePush, verticalPush, horizontalPull, verticalPull, hipThrust, kneeExtension, kneeFlexion, chestFly, lateralRaise, rearDelt, elbowFlexion, elbowExtension, calfRaise, coreBrace, coreFlexion.
- `LoadType`: barbell, dumbbell, machine, cable, band, bodyweight. Load step in kg: barbell 2.5, dumbbell 2, machine 5, cable 2.5, band and bodyweight 0 (reps only), read from `LoadType.stepKg`. A dumbbell load is the weight of one dumbbell.
- `Exercise`: `id` (kebab-case), `name`, `pattern`, `primary: MuscleGroup`, `secondary: [MuscleGroup]`, `loadType`, `equipment: [Equipment]` (every setting where it can be done; home dumbbells includes bands), `minExperience: Experience`, `isCompound`, `isHeavy` (big barbell or spine-loaded lift), `isHighImpact`, `isTimed` (reps are seconds), `avoidFor: [Injury]`, `startLoadFactor: Double` (beginner start load / body weight, 0 for bodyweight and band), `priority: Int` (1 best default, 3 least common), `cue`.
- `Prescription`: `sets`, `minReps`, `maxReps`, `targetRIR`, `restSeconds`. `PlannedExercise`: `exerciseID`, `prescription`. `ProgramDay`: `index`, `kind: DayKind`, `exercises`. `Program`: `split: Split`, `days`. `Split`: fullBody, upperLower, pushPullLegs, pushPullLegsUpperLower, fullBodyUpperLower. `SplitTemplate.choose(goal:experience:days:)` returns the `split` and its `days: [DayKind]`; `DayKind.slots` holds the day templates below.
- `SetTarget`: `loadKg: Double?` (nil = no load), `reps`, `sets`. `LoggedSet`: `loadKg: Double?`, `reps`. `LoggedExercise`: `exerciseID`, `date`, `minReps`, `maxReps`, `sets: [LoggedSet]`, `rir: Int?`, `isDeload`. `PersonalRecord`: `exerciseID`, `kind` (estimatedMax, reps), `value`, `previous`.

**Split by days** (more than 6 training days still gives 6 workouts)
| Days | Split |
|---|---|
| 1 | Full Body A |
| 2 | Full Body A, B |
| 3 | Full Body A, B, C. Experienced with Build muscle: Push, Pull, Legs |
| 4 | Upper A, Lower A, Upper B, Lower B |
| 5 | Push, Pull, Legs, Upper A, Lower A. Beginners: Full Body A, Upper A, Lower A, Upper B, Lower B |
| 6, 7 | Push, Pull, Legs, twice |

Strength uses the same splits with the strength prescription. The 5-day body-part split, Beginner linear and the 70-day lean bulk stay in "Later".

**Day templates** (slots in priority order; short sessions drop slots from the end)
| Day | Slots |
|---|---|
| Full Body A | squat, horizontalPush, horizontalPull, hinge, lateralRaise, coreBrace, elbowFlexion, calfRaise |
| Full Body B | hinge, verticalPush, verticalPull, lunge, chestFly, coreFlexion, elbowExtension, rearDelt |
| Full Body C | lunge, inclinePush, horizontalPull, hipThrust, lateralRaise, coreBrace, elbowFlexion, elbowExtension |
| Upper A | horizontalPush, horizontalPull, verticalPush, verticalPull, elbowFlexion, elbowExtension, lateralRaise, rearDelt |
| Upper B | verticalPull, inclinePush, horizontalPull, lateralRaise, elbowExtension, elbowFlexion, chestFly, rearDelt |
| Lower A | squat, hinge, lunge, kneeFlexion, calfRaise, coreBrace, kneeExtension, hipThrust |
| Lower B | hinge, squat, hipThrust, kneeExtension, calfRaise, coreFlexion, kneeFlexion, lunge |
| Push | horizontalPush, verticalPush, inclinePush, lateralRaise, elbowExtension, chestFly, coreBrace, lateralRaise |
| Pull | verticalPull, horizontalPull, rearDelt, elbowFlexion, horizontalPull, elbowFlexion, coreFlexion, verticalPull |
| Legs | squat, hinge, lunge, kneeFlexion, calfRaise, kneeExtension, hipThrust, coreBrace |

**Filter**, in order: equipment includes the user's; `minExperience` is at or below theirs (beginner < returning < experienced); no shared injury in `avoidFor`; `avoidHeavyLifting` removes `isHeavy`; `avoidHighImpact` removes `isHighImpact`.

**Injury table** (least that `avoidFor` must contain)
| Injury | Patterns or exercises |
|---|---|
| shoulder | barbell overhead press, dips, upright row, behind-the-neck moves, flat barbell bench |
| elbow | skull crushers, dips, close-grip bench, heavy barbell curls |
| wrist | barbell curls, floor push-ups, front squats, hand planks |
| neck | barbell back squat, shrugs, barbell overhead press, sit-ups |
| lowerBack | barbell deadlifts and rows, good mornings, barbell back squat, sit-ups |
| hip | deep barbell squats, sumo deadlift, jumping lunges |
| knee | jumps, deep squats, lunges, leg extensions |
| ankle | jumps, standing calf raises, walking lunges |

**Ranking** within a pattern: `priority`, then `id`. **Building a day:** slots = session minutes / 10 rounded down, 3 to 8 (the doctor's session limit wins). For each slot take the best allowed exercise not already used that day; when the same pattern comes up again later in the week, take the next best one, and go back to the best when they run out. If a pattern has nothing left, take the best unused allowed exercise with the same primary muscle (push patterns: chest, then shoulders; pull: back; squat, lunge, kneeExtension: quads; hinge, kneeFlexion: hamstrings, then glutes; hipThrust: glutes; chestFly: chest; lateralRaise, rearDelt: shoulders; elbowFlexion: biceps; elbowExtension: triceps; calfRaise: calves; core patterns: core), else skip the slot. This list is `MovementPattern.fallbackMuscles`: use up the first muscle before trying the next.

**Prescription**
| | Sets | Reps | RIR | Rest |
|---|---|---|---|---|
| Compound, Build muscle / Recomp / Maintain / Lose fat | 3 | 6 to 10 | 2 | 120 s |
| Compound, Get stronger | 4 | 3 to 6 | 2 | 180 s |
| Not compound | 3 | 10 to 15 | 2 | 75 s |
| Bodyweight and band, not timed | 3 | 8 to 20 | 2 | 90 s |
| Timed | 3 | 20 to 60 s | none | 60 s |

The first matching row from the bottom wins. Beginners do 1 set less of every row in their first 14 days of training, counted from the first finished workout (applied by `AppModel.program(on:)`). Lose fat with the Faster pace, or an experienced lifter losing fat, does 1 set less of non-compound exercises. Never under 2 sets.

**Progression** (the first matching line wins)
1. No history: load = body weight x `startLoadFactor` (x 1.0 beginner, 1.25 returning, 1.5 experienced), `minReps`.
2. Deload: last normal load x 0.9, `minReps`, 1 set less.
3. Last session 7 or more days ago: last load x 0.9, `minReps`. After 28 or more days: x 0.8.
4. Every set at or over `maxReps`, and RIR is nil or 1 or more: load + one step, `minReps`.
5. Any set under `minReps` in each of the last two normal sessions: load x 0.9, `minReps`.
6. Any set under `minReps` in the last session: same load, `minReps`.
7. Otherwise: same load, lowest reps of the last session + 1, at most `maxReps`.

Start, deload and reduced loads (lines 1, 2, 3 and 5) round to the nearest load step, halves up, and never go under one step. Repeated and raised loads (lines 4, 6 and 7) use exactly what was logged, so lb users keep their plates. Without a load, lines 2, 3 and 5 only reset the reps and line 4 stays at `maxReps`. Timed exercises add 5 seconds instead of 1 rep. Deload sessions don't count as history for lines 3 to 7, except that their date counts for line 3.

**Deload:** one deload week after every 5 training weeks. Training weeks are calendar weeks with at least one finished workout since the last deload week, or since the last gap of 7 or more days without one, which already was a rest.

**Records:** estimated max = load x (1 + reps / 30), only for 1 to 12 reps with a load. Bodyweight exercises compare the most reps in one set. Only a value above every earlier session counts, and the first session of an exercise (or the first one that can be compared) never does.

**Catalog rules** (`problems`): unique kebab-case ids; `cue` and `name` not empty, no em-dash; `equipment` not empty; `startLoadFactor` from 0 to 1.5, and 0 exactly when the load step is 0; `bodyweight` in `equipment` only when the load type is bodyweight; an exercise that lists `bodyweight` also lists `homeDumbbells`, and one that lists `homeDumbbells` also lists `fullGym`; `primary` not in `secondary`; `priority` 1 to 3. **Coverage** (`coverageProblems`): at least 4 exercises per pattern for a full gym and 2 for home dumbbells; for bodyweight only, at least 2 in every pattern except kneeExtension, chestFly, lateralRaise, elbowFlexion and verticalPull, which may use the fallback or skip the slot; at least 1 beginner exercise per pattern in a full gym for each single injury, or an allowed fallback.

**Strength paths** (built in P20, `Projection/StrengthProjection.swift`). One lift for each of squat, hinge, horizontalPush, verticalPush, horizontalPull and verticalPull: in the current program first, then the most sessions, then the earliest start. Only loaded sets of 1 to 12 reps since the plan started, no deloads. Full plan per week, as a share of the first estimated max: beginner 1.5%, returning 1.25%, experienced 0.5%; half while losing fat; half again after 12 weeks. Adherence = finished / planned workouts from the first workout since the plan started, nil for 7 days. Your pace = adherence x full plan, averaged with the observed slope after 3 sessions over 14 days, kept between -1 and 2 times the full plan.

**App layer** (built in P19, `Sources/App/AppModel+Training.swift`). `WorkoutRecord`: `id: UUID` (unique), `startedAt`, `finishedAt: Date?`, `dayIndex: Int`, `payload: Data` (encoded `Workout.Payload`), `healthKitUUID: String?`. `SwapRecord`: `exerciseID: String` (unique), `replacementID: String`. Screens see a workout as the value type `Workout`: `startedAt`, `finishedAt`, `dayIndex`, `kind`, `isDeload`, `planned: [PlannedExercise]`, `logged: [LoggedExercise]` (only exercises with a set), `log(for: exerciseID)`.
| Need | Use on `AppModel` |
|---|---|
| Program (rebuilt from the profile and swaps, never stored) | `program(on:)` |
| Name, cue, load type of an exercise | `exercise(_ id:)` |
| Next workout and its targets | `nextWorkoutDay(on:)`, `setTarget(for: PlannedExercise, on:)` |
| Deload week | `isDeloadWeek(on:)` |
| Unfinished and finished workouts | `activeWorkout`, `workouts` (finished only, oldest first) |
| Start, save a set, discard | `startWorkout(now:)`, `logSet(_:exerciseID:now:)`, `setRIR(_:exerciseID:)` (after the last set), `discardWorkout()` |
| Finish (returns new records; with no logged set it discards instead) | `finishWorkout(now:) -> [PersonalRecord]` |
| Swap for good, or in the running workout only | `swapExercise(_:with:)`, `swapToday(_:with:)`, both with exercise ids |
| Choices for a swap (leaves out exercises already on the same day) | `trainingAlternatives(to:)`, with an exercise id |
| Leave an exercise out of the running workout | `skipToday(_:)` |
| Save finished workouts to Apple Health (call after finishing; never throws) | `saveWorkoutsToHealth()` |
| Share of planned workouts done (nil until it can be judged) | `trainingAdherence(on:)` |
| Main lifts with their three paths | `strengthLifts(on:)` |

All dates default to now. Calls that save can throw: show a short error and let the user try again. Unsafe swaps are ignored.

The next workout is the day after the last finished one, whatever the date, so a missed day never creates a backlog. If the number of days changes, use the index modulo the new count.

### 2.9 Food design (set in P21, implemented in P21b to P25)
**Where food data comes from**
| Source | Used for | Notes |
|---|---|---|
| USDA FNDDS 2021-2023 (`FoodData_Central_survey_food_json_2024-10-31.zip`, 4 MB) | About 5,200 foods as eaten, with household portions | Public domain (CC0). Every food has calories, protein, carbs, fat, fiber, sugar, saturated fat and sodium |
| USDA SR Legacy (`FoodData_Central_sr_legacy_food_json_2018-04.zip`, 13 MB) | Only a hand-picked list of raw and dry ingredients people weigh before cooking (raw chicken breast, dry rice, dry pasta, flour, dry lentils) | Same license. FNDDS mostly lacks these. Some values can be missing |
| Open Food Facts | Packaged foods by barcode, one lookup per scan | Open Database License: credit it in About, never merge it into the bundled file |

Both USDA files are under `https://fdc.nal.usda.gov/fdc-datasets/`. The app never downloads them.

**Bundled file, not SQLite.** `NuMacroKit/Sources/NuMacroKit/Resources/foods.json`, built by hand with `scripts/foods/build_foods.py` (Python standard library only, not part of the app build) and committed. Tested in P21 on the Mac with 5,200 foods: 1.5 MB, about 0.1 s to load, 0.5 ms per search in memory. So SQLite adds nothing, and the Kit stays Foundation only. Load it off the main thread.

**Build rules** (`build_foods.py`)
1. Leave out FNDDS categories starting with `Baby`, `Formula` or `Human milk`, names starting with `Infant`, `Toddler` or `Baby Toddler`, names with `as ingredient`, `for use with`, `for use on` or `school`, and foods missing any of the four main values.
2. Nutrient numbers, per 100 g: 208 kcal, 203 protein, 205 carbs, 204 fat, 291 fiber, 269 sugar, 606 saturated fat, 307 sodium (mg). Missing optional values stay `null`, never 0.
3. Name: remove `, NFS` and `, NS as to ...` (up to the next comma), and collapse double spaces. When two foods end up with the same name, keep the first by fdcId. Search words: the food's "Additional Description" attributes, without filler words or words already in the name. Picked foods go first, so a survey food with the same name as one of them is dropped.
4. Portions: drop labels with `Quantity not specified`, `Guideline`, `yields`, `cubic inch`, `surface inch` or `NFS`. Remove a leading `1 ` from labels. The `Quantity not specified` grams are the usual serving: move the portion within 0.6 g of it to the front, or add `serving` with those grams in front. A food never has an empty portion list (last resort: `100 g`).
5. `scripts/foods/common_foods.csv` (`fdcId,name,words`): 470 everyday foods with a friendly name and extra search words ("Egg, boiled"; "Cola" with `coke pepsi soda`; "Tofu"; "Oatmeal" with `oats porridge`). These get `isCommon`. Without this list, "egg" finds "Egg burrito" first and plain tofu isn't found under its own name.
6. `scripts/foods/raw_foods.csv` (same columns): 134 SR Legacy ingredients, not marked common. Names say `raw` or `dry` where raw and cooked weights differ a lot. Raw and dry foods start with `100 g`; cooked-yield, `oz` and `lb` portions are dropped.
7. Sorted by id, so the same input always gives the same file.

**Types** (`NuMacroKit/Sources/NuMacroKit/Nutrition/`, all `public`, `Codable`, `Sendable`, `Equatable`)
- `Nutrients`: `kcal`, `protein`, `carbs`, `fat` (Double, g), `fiber`, `sugar`, `saturatedFat`, `sodiumMg` (`Double?`, nil = unknown). `scaled(by:)`, `+` (unknown counts as 0 in a sum) and `.zero`. Round only when showing.
- `FoodPortion`: `label`, `grams`. `FoodAmount`: `quantity: Double`, `portion: FoodPortion`, `grams` = quantity x portion grams.
- `Food`: `id: String` (`usda:<fdcId>`, `barcode:<13 digits>`, `custom:<uuid>`), `name`, `brand: String?`, `per100g: Nutrients`, `portions: [FoodPortion]`, `searchWords`, `isCommon`, `isLiquid`, `allergens: [Allergen]?` (nil = not known). `defaultAmount` = 1 x the first portion. `amountChoices` = its portions, then `g` (1) and `oz` (28.35), or `ml` (1) and `fl oz` (29.57) when `isLiquid`. Only barcode foods measured in ml are liquid, and 1 ml counts as 1 g. `nutrients(for: FoodAmount)`.
- `Meal`: breakfast, lunch, dinner, snack. `Meal.suggested(at:calendar:)`: 4:00 to 10:59 breakfast, 11:00 to 15:59 lunch, 17:00 to 21:59 dinner, anything else snack.
- `FoodEntry`: `id: UUID`, `loggedAt: Date`, `meal`, `name`, `food: Food?` (its own copy, nil for quick add), `amount: FoodAmount?`, `nutrients` (saved, so history never changes), `target: DayTarget`. `DayTarget`: `calories`, `proteinGrams` on that day.
- `DayIntake`: `day: Date`, `kcal`, `proteinGrams`, `target: DayTarget` (from that day's last entry).

**Search** (`FoodSearch(foods:)`, then `results(for:limit:) -> [Food]`; the index is built once)
- Words: lowercased, no accents, split on anything that isn't a letter or number. Simple plurals on both sides: over 4 letters `ies` becomes `y` and `oes` becomes `o`; over 3 letters a last `s` goes, except `ss` and `us`. Over 4 letters a last `ie` also becomes `y`, so `cookie` finds `cookies`. Apostrophes vanish (`McDonald's` is `mcdonalds`). Brands count as search words. Ignore with, and, or, of, in, a, the.
- A food matches when every query word is a word in its name, a search word, or the start of a name word. For common foods, search words count as name words.
- Order: fewest query words matched only by a search word or a word start; common first; first name word starts with a query word; fewest words before the first comma ("Egg, boiled" before "Egg Benedict"); fewest name words; name; id.

**Barcode rules** (`Barcode.normalized(_:)`, `OpenFoodFactsParser`, both in the Kit)
- Codes are digits only, with a valid check digit. 12 digits get a leading 0. UPC-E (8 digits, from the UPC-E scanner type) expands to UPC-A first: `04252614` is `042100005264`. EAN-8 stays 8 digits, so food ids are `barcode:` plus 8 or 13 digits.
- `GET https://world.openfoodfacts.org/api/v2/product/<code>?fields=code,product_name,brands,quantity,product_quantity_unit,serving_size,serving_quantity,serving_quantity_unit,nutriments,allergens_tags`. Header `User-Agent: NuMacro/<app version>`, with no personal details. 10 second timeout. One request per scan, never while typing, never repeated by itself.
- `status` 0 means not found, and it can come with HTTP 200 or 404. Numbers can arrive as numbers or text.
- Use the `_100g` values: `energy-kcal_100g`, else `energy-kj_100g` / 4.184, `proteins_100g`, `carbohydrates_100g`, `fat_100g`, `fiber_100g`, `sugars_100g`, `saturated-fat_100g`, `sodium_100g` (in grams, so x 1000 for mg). Ignore `nutriments_estimated`. Calories over 900, a main value over 100 g, or a main value missing means incomplete: open the custom food form with what is known. Zero is a real value (diet cola).
- Portions: `serving` with `serving_quantity` when it is over 0, then `100 g` or `100 ml`. Liquid when `serving_quantity_unit` or `product_quantity_unit` is `ml`.
- Allergens: milk = dairy, nuts = treeNut, peanuts = peanut, eggs = egg, soybeans = soy, gluten, fish, crustaceans and molluscs = shellfish, sesame-seeds = sesame (all with the `en:` prefix). Missing or empty means not known. Never say a food is free from something.

**Days and adherence** (`Intake`, in the Kit)
- A day is **logged** when its calories are at least 60% of its target. Less is probably an unfinished log, so it counts neither for nor against anyone. Today never counts until it's over.
- A logged day is **near target** when calories are within 10% or 150 kcal of the target, whichever is more. **Protein met** is at least 90% of the target.
- `Intake.nearDaysLast7`: over the 7 full days before today. Nil with fewer than 5 logged days, else near / logged x 7, rounded.
- `Intake.adherence`: near / logged over the last 28 full days since the plan started, nil with fewer than 7 logged days. The weight chart uses the average of food and workout adherence, or whichever exists. Strength keeps workouts only.

**Adaptive expenditure** (`ExpenditureEstimator`, runs inside `WeeklyCheck.run`)
- Needs 10 logged days in the last 14 full days since the plan started, the observed 14-day rate, and the same 4 weigh-ins a week as today's check. Otherwise the weight-only check from 2.3 runs as before, now with `nearDaysLast7`.
- Observed expenditure = average calories of the logged days - observed kg per week x 1,100.
- Gap = observed - (formula TDEE + current offset). Under 50 kcal: no change, `onTrack`. Otherwise the offset moves half the gap, rounded to 10, at most 150 a week, and stays within -600 to 600. Reasons: new `expenditureHigher` and `expenditureLower`. If a floor or doctor limit keeps calories the same, save the offset and say `atSafeLimit`.
- The offset already means "correction to the expenditure estimate" in `Targets`, so floors, doctor limits and projections need no change. The "eat the plan first" gate isn't needed here, because real intake is already in the math.
- The weight-only check has narrower offset ranges (2.3). When the estimator already went past one, the offset stays where it is instead of jumping back.
- Exact: TDEE 2,400, offset 0, intake 2,200, -0.35 kg a week gives observed 2,585 and offset 90. Intake 2,000 and no weight change gives -150 (capped). Intake 2,360 and no change stays 0.

**Describe a meal** (built in P24b, `DescribedMeal` and `DescribedAmount` in the Kit, `MealDescriber` in the app)
- The on-device model copies words only: an amount text ("half a cup") and a food text per item. `DescribedItem(amountText:food:)` reads the number and unit. Asked for numbers itself, the model read "200 g" as 2.
- `DescribedMeal.written(_:in:)` drops items and units whose words aren't in the user's text. For "salad" the model otherwise lists 15 foods.
- Food: the user's own food when its full name was said, then the first common food whose name before the comma has no other words ("eggs" is "Egg, boiled", not "Egg Benedict"), then the first search result, then any own food. "small", "medium", "large" and "big" count as the unit when the name isn't found with them.
- Amount, always one of `amountChoices`: g, kg, lb, oz, ml, l and fl oz directly (ml uses the food's own fl oz weight); else a portion label with the unit, medium first; spoons and cups convert into each other; else quantity x `defaultAmount`. Without a unit, "5 strawberries" are 5 fruits, not 5 servings. A single tiny item ("grapes") means a serving. Over 5,000 g falls back to `defaultAmount`.

**Storage** (built in P21c)
| Model | Fields |
|---|---|
| FoodEntryRecord | `id: UUID` (unique), `dayKey: Int` (like 20261216, from the user's calendar when logged, so travel never moves a meal to another day), `loggedAt: Date`, `payload: Data` (encoded FoodEntry) |
| SavedFoodRecord | `foodID: String` (unique), `isFavorite: Bool`, `savedAt: Date`, `payload: Data` (encoded Food). Holds favorites, scanned foods and custom foods |

Only the last 60 days of entries stay in memory; older days are read when opened. Saving food reloads food only, and saving anything else doesn't reload food.

**App layer** (`Sources/App/AppModel+Food.swift`, built in P21c unless noted)
| Need | Use on `AppModel` |
|---|---|
| Load the bundled foods (off the main thread, safe to call often), ready yet | `loadFoods() async`, `foodsAreReady` |
| Search bundled, scanned and custom foods | `searchFoods(_:)`, up to 50, the user's own scanned and custom foods first |
| A day's entries and sum | `foodEntries(on:)` (oldest first), `foodTotals(on:) -> Nutrients` |
| Calories and protein left, negative when over | `caloriesLeft(on:)`, `proteinLeft(on:)`, `dayTarget(on:)` (`calories`, `proteinGrams`). Past days keep the target they were logged with |
| Log, quick add | `logFood(_:amount:meal:on:)`, `quickAdd(name:nutrients:meal:on:)`. `on` is the time eaten: now, or any time on the past day shown |
| Change amount or meal, delete, undo a delete | `updateEntry(_:amount:meal:)`, `deleteEntry(_:)`, `restoreEntry(_:)`. Quick adds have no amount (pass nil): change their numbers with `updateQuickAdd(_:name:nutrients:meal:)` |
| Recents (last 60 days, newest first, once each, with the last amount) | `recentFoods() -> [RecentFood]` (`food`, `amount`), up to 30 |
| Favorites | `favoriteFoods`, `isFavorite(_:)`, `setFavorite(_:_:)` |
| Save a custom food | `saveFood(_:)` |
| Food for a barcode: saved first, then online (P23) | `food(barcode:) async throws -> BarcodeResult` (`found(Food)`, `incomplete(FoodDraft)`, `notFound`) |
| Days for the weekly check and charts (P24) | `intakeDays(on:)`, `planAdherence(on:)` |
| Weekly check-in, and closing it (P24) | `weeklyCheckIn(on:) -> WeeklyCheckIn?`, `markCheckInSeen()` |
| Describe a meal (P24b) | `canDescribeMeals`, `describeMeal(_:) async throws -> [DescribedMatch]` |

Previews with food use `PreviewData.modelWithFood()`. Food data isn't written to Apple Health in this milestone.

**Tone on food screens:** going over is a number, not a failure. "120 over", in the secondary text color, never red. No good or bad foods.

### 2.10 Meal plan design (set in P26, implemented in P26 to P29)
**Built in P26** (`NuMacroKit/Sources/NuMacroKit/Nutrition/`): `Ingredient`, `Recipe`, `PlannedMeal`, `RecipeCatalog`, `PortionSolver`, `MealPlanner`, and 16 sample recipes in `Resources/recipes.json`. Screens never do this math.

**Data** (`recipes.json`, one object per line, sorted by id)
- `ingredients`: `id`, `name` (as bought), `foodID` (a food in `foods.json`, weighed as bought: raw meat, dry rice), `aisle`, `kind` (plant, dairy, egg, honey, fish, shellfish, poultry, redMeat, pork), `allergens`, `stepGrams`, and optional `unit` (how people count it: egg 50 g), `pack` (how it's sold: can 250 g), `isStaple` (lasts for weeks, like oil).
- `recipes`: `id`, `name`, `meals`, `items` (`ingredient`, `grams`, `isFixed`), `steps`, `minutes`, `keepsDays` (days in the fridge once cooked, 0 = eat fresh).
- Diets and allergies come only from the ingredients (`DietTag.allows`), never from a tag on the recipe. `allergens` lists everything a normal supermarket version often contains: oats and soy sauce have gluten, bread has gluten and soy, whey has dairy and soy, canned tuna has fish and soy.
- `problems(foods:)`: unique kebab-case ids; unique names; no em-dash; the food exists; every ingredient is used; kinds dairy, egg, fish and shellfish have their allergen; 2 to 5 ingredients, each once, in whole steps, at least one not fixed; 1 to 4 steps; 1 to 60 minutes; `keepsDays` 0 to 4; 400 to 800 kcal for a meal and 200 to 450 for a snack (a recipe for both fits both).
- `coverageProblems()`: for every single diet tag and every single allergen, at least 4 recipes for breakfast, 6 for lunch, 6 for dinner and 4 for snack.

**Portions** (`PortionSolver`): each ingredient that isn't fixed may be 0.5 to 2.5 times the recipe, in whole steps. Starts from the recipe scaled to the calories, then changes one or two ingredients by a step while that gets closer. Cost = 4 x calorie miss² + protein miss² (x 2 when short, x 0.3 when over) + 0.3 x carb miss² + 0.3 x fat miss² (both as a share of the calories) + 0.01 x how far the recipe's proportions move.

**A week** (`MealPlanner`)
- Shares of the day: breakfast 25%, lunch 30%, dinner 30%, snack 15%. After fitting, each meal in turn makes up for what the day still misses, twice. Days land within 5% of the calories and at 90% or more of the protein.
- Good fit: within 10% of the meal's calories and at least 85% of its protein. Order: good fits, then most liked foods, then id.
- A week uses 2 breakfasts, 2 lunches, 3 dinners and 2 snacks, so shopping and cooking stay simple. The next `weekIndex` takes the next ones. Liked recipes rotate alone once there are enough for 2 weeks.
- `swaps(for:on:profile:)`: up to 5 other recipes fitted to the planned meal's own calories and macros.
- `updated(_:keeping:profile:targets:)`: same recipes, new portions. Meals in `keeping` (already logged) stay, and the others fill what is left of the day. Only recipes that no longer fit the diet or allergies are replaced.
- `food(for:)`: the meal as one food with one `serving`, to log with `logFood`. Its id holds the amounts, so a saved favorite never changes.

**Storage** (P27b). `MealPlanRecord`: `weekKey: Int` (unique, the day key of the first day of the calendar week), `payload: Data` (encoded `MealWeek`: `days: [[PlannedMeal]]`, and what it was made for: `calories`, `proteinGrams`, `dietTags`, `allergens`). The plan is saved, unlike the training program, so the grocery list doesn't change while shopping. Rotation index = whole weeks between Sunday 2026-01-04 and the week's first day, never under 0. `GroceryCheckRecord`: `key: String` (unique, `<weekKey>:<ingredient id>`). Both are cleared by delete all data, and weeks older than the last one are deleted.

**App layer** (P27b, `Sources/App/AppModel+MealPlan.swift`)
| Need | Use on `AppModel` |
|---|---|
| Load foods and recipes (off the main thread, safe to call often), ready yet | `loadMealPlanner() async`, `mealPlannerIsReady` |
| A day's planned meals, empty until ready | `plannedMeals(on:)` |
| Name, steps, minutes; ingredient name and unit | `recipe(_ id:)`, `ingredient(_ id:)` |
| Swaps for a planned meal, and choosing one | `mealSwaps(for:on:)`, `swapMeal(_:with:on:)` |
| Log a planned meal, and whether it is logged | `logPlannedMeal(_:on:)`, `isLogged(_:on:)` (an entry that day in that meal whose food id starts with `recipe:<recipe id>:`) |
| Grocery list from a day to the end of its week, ticks (P28) | `groceryList(from:)`, `setBought(_:ingredient:from:)` |
| Batches to cook (P28) | `prepPlan(from:)` |

When calories moved 50 or more, protein 10 g or more, or the diet or allergies changed, today and the later days go through `updated`. Past days and everything already logged stay. This happens inside `plannedMeals(on:)`, so screens only read it. `plannedMeals`, `mealSwaps` and `swapMeal` also take `now:` for tests.

**Grocery list** (P28, `GroceryList` in the Kit). Add up each ingredient over the days, leaving out meals already logged. Grouped by `Aisle` in its own order, then by name. Amount to buy:
1. `isStaple`: no amount. Goes in a last group, "Check you have".
2. `pack`: packs needed, rounded up ("2 cans").
3. `unit`: units needed, rounded up ("9 eggs").
4. Else weight, rounded up to 50 g, and from 1,000 g up to 100 g and shown in kg ("1.3 kg"). In lb units, rounded up to a quarter pound (113.4 g).

**Prep plan** (P28, `PrepPlan` in the Kit). A batch is a recipe with `keepsDays` 1 or more that comes back within `keepsDays` days after its first day. One batch: recipe, cook day, days it covers, and the total of each ingredient. A day past `keepsDays` starts a new batch. Single servings aren't listed.

**Tips** (P29, `Tips` in the Kit). `Tips.today(_ facts: TipFacts) -> Tip?`, at most one, chosen by the first rule that fits in the order below. `TipFacts`: `logged: [DayIntake]` (logged days of the last 7 full days, `Intake.loggedDays`), `weighInsLast7`, `goal`, `targets: Targets`, `fiberPerDay: Double?` (average over the logged days, nil when under 80% of the calories came from foods with known fiber), `sodiumPerDay: Double?` (same rule), `sodiumLimitMg: Int?`, `allowedProteinIngredient: String?`, `recentTips: [TipKind: Date]`, `today: Date`.
| Order | `TipKind` | When | Says |
|---|---|---|---|
| 1 | `sodium` | a doctor limit is set and the average is above it | how far over, and that sauces, bread and deli meat add the most |
| 2 | `protein` | 5+ logged days and the average is 15 g or more under the target | the gap, and one food that closes it: `allowedProteinIngredient` |
| 3 | `weekend` | 1 or more logged weekend days average 400+ kcal above the logged weekdays (3 or more) | the difference, and planning one weekend meal ahead |
| 4 | `fiber` | 5+ logged days and the average is under 12 g per 1,000 kcal | the number, and beans, oats, fruit or vegetables |
| 5 | `weighIns` | under 4 weigh-ins in 7 days | 4 a week lets the plan adapt |
| 6 | `logging` | 1 to 4 logged days | 5 logged days let calories follow real intake |

A kind isn't shown again within 7 days of the day it was first shown; on that day it stays. The Kit returns the kind and numbers. `TipText` in the app writes the words, following `context/05-coaching-voice.md`. `allowedProteinIngredient` is the first of greek-yogurt, chicken-breast, egg, tuna, tofu, lentils that fits the diet and allergies.

### 2.11 More foods (Kal's decisions of 2026-12-17 and 2026-12-18, designed in P31b)
**Kal's choices:** branded foods are a trimmed file on the phone (no key, no server, works offline). Shared foods use CloudKit; he has the paid membership. A shared food is hidden after 3 reports and Kal reviews it later. Open Food Facts gets no contact address for now.

**Checked in P31b** (real download, `FoodData_Central_branded_food_csv_2024-10-31.zip`, 440 MB, public domain, found at `https://fdc.nal.usda.gov/fdc-datasets/`; the JSON version is bigger, so use the CSV):
- 1,981,655 rows, but only 432,000 different barcodes: the file keeps old versions of the same product. Keep only the newest row per barcode (leading zeros removed).
- After keeping US products that aren't discontinued, have calories 0 to 900, protein, carbs, fat, and a serving in g or ml: 393,000 products. Sodium exists on almost all of them.
- Modified dates are old: 2017 to 2022 (5,800 in 2023). So "recent" is a weak signal, but old rows are more likely to be gone from shelves. Rows from 2021 on: 121,000.
- Full list as compact rows would be about 50 MB. Too big for a phone app. Rows from 2021 on are about 15 MB before dedupe.
- 36,000 brand owners; store brands (Walmart, Target, Meijer, Safeway, Kroger) are the biggest. Many products repeat under the same brand and name. 339,000 differ by brand and name.
- 40% of rows have a household serving text ("1 cup (240 ml)"), which the app can show next to the serving grams.

**Branded file rules** (`scripts/foods/build_branded.py`, Python standard library only, run by hand, output committed)
1. Input: the `branded_food.csv`, `food.csv` and `food_nutrient.csv` files from an unzipped download in a folder given as the first argument. The script never downloads anything and never reads the folder it runs in.
2. Keep a row when `market_country` is `United States`, `discontinued_date` is empty, `gtin_upc` is not empty, `serving_size_unit` is `g` or `ml` (also `GRM`, `MLT`) and `serving_size` is over 0 and at most 1,000, and the nutrients exist: 1008 kcal, 1003 protein, 1005 carbs, 1004 fat. Optional: 1079 fiber, 2000 sugar, 1258 saturated fat, 1093 sodium. Missing optional values stay absent, never 0.
3. Per 100 g (the USDA branded values are per 100 g or 100 ml). Drop a row when kcal is over 900, any macro is over 100, protein + carbs + fat is over 105 g, or 4 x protein + 4 x carbs + 9 x fat is more than 35% away from kcal and also more than 40 kcal away (label rounding and alcohol allow some gap).
4. One row per barcode: the newest `modified_date`, then the highest `fdc_id`. Then keep only rows modified in 2021 or later. Then one row per (brand, name, kcal rounded to the nearest 5): the newest.
5. Name: `description` in sentence case when it is all capitals (`WESSON VEGETABLE OIL 1 GAL` becomes `Wesson vegetable oil 1 gal`; keep words of 3 letters or less and known brand words as they are, simple rule: capitalise the first letter of each word of 4 or more letters only when the whole name is upper case), trimmed, at most 80 characters. Brand: `brand_name` when it isn't empty, else `brand_owner`, same casing rule, at most 40 characters.
6. Serving: grams = `serving_size` (ml counts as g and marks the food as liquid). Label: `household_serving_fulltext` when it is 3 to 40 characters, else `serving`. The first portion is the serving; `amountChoices` still adds g and oz or ml and fl oz.
7. Size limit: at most 100,000 foods and 12 MB. If over, drop the oldest `modified_date` first (then the lowest `fdc_id`). The script prints the counts at each step and the final size, and exits with an error over 12 MB.
8. Sorted by barcode so the same input always gives the same file. Output: `NuMacroKit/Sources/NuMacroKit/Resources/branded.json`, a JSON object `{"v":1,"rows":[...]}` where each row is an array: `[gtin13, name, brand, kcal, protein, carbs, fat, fiber, sugar, satFat, sodiumMg, servingGrams, servingLabel, liquid]`. Missing optional numbers are `null`, liquid is 0 or 1, numbers have at most 2 decimals. Arrays keep the file about 40% smaller than objects.

**Branded types** (Kit, `Nutrition/BrandedCatalog.swift`, `BrandedSearch.swift`)
- `BrandedRow` is a small struct of the row above. `BrandedCatalog.load()` reads `branded.json` and returns `[BrandedRow]` (a row that fails the same checks as rule 3 is skipped, never a crash). It does not make 100,000 `Food` values.
- `BrandedSearch(rows:)` builds a word index once (same word rules as `FoodSearch.words`, name and brand words, prefix match on the last query word only) and `results(for:limit:) -> [Food]` makes `Food` values only for the results. Order: every query word matched by name before matched by brand only, then fewest name words, then name, then barcode. A one-word query of 2 letters or less returns nothing.
- Food ids are `barcode:<13 digits>`, the same id Open Food Facts uses, so one product never shows twice and a saved scanned food wins over a branded one with the same barcode.
- `BrandedSearch.food(barcode:) -> Food?` answers a barcode with no network.
- Targets, measured by tests on the Mac: load and index under 1.5 s, one search under 25 ms, extra memory under 80 MB, file at most 12 MB.

**Where a food comes from** (`FoodSource`, `public enum`, `Codable`, `Sendable`, `Equatable`): `verified`, `community(confirmations: Int)`, `yours`. `Food.source: FoodSource?` (nil in old saved foods, decoded as nil, read through `Food.displaySource`).
| Food | Source |
|---|---|
| Bundled `usda:` foods and branded foods | Verified. Shown as "USDA" |
| Open Food Facts (a scanned `barcode:` food saved from online) | Community, 1 confirmation. Shown as "Open Food Facts", because people there write the numbers |
| A shared food from other NuMacro users | Community, with its count: "Community, 4 people confirmed" |
| `custom:` foods, and foods the user fixed | Yours |
Every row in search, recents and favorites shows the source as a small second-line word next to the brand, and the portion sheet shows it with one plain line: Verified "From the USDA FoodData Central database", Open Food Facts "From Open Food Facts, written by its users. Check the label", Community "Added by NuMacro users, N confirmed. Check the label", Yours "Your food". Never red, never a warning icon. Never say a food is safe or free from an allergen.

**Order in search:** own foods, then bundled, then branded, then community. Total limit stays 50: at most 50 own, then bundled fills the rest up to 30, branded up to 15 of what is left, community up to the remaining slots. A common bundled match always beats a branded one with the same words.

**Shared foods with CloudKit** (public database, opt-in, no server of our own)
- Container: `iCloud.com.upbeamtech.numacro` (confirm the exact bundle id in `context/01-identity.md` and use `iCloud.<bundle id>`). Record type `SharedFood`. Fields: `barcode` (String, queryable), `name`, `brand`, the nutrients per 100 g (kcal, protein, carbs, fat, fiber, sugar, saturatedFat, sodiumMg; optional ones may be absent), `servingGrams`, `servingLabel`, `isLiquid`, `confirmations` (Int), `reports` (Int), `hidden` (Int, 0 or 1), `contentHash` (String). Nothing else. Never the person, the log, the time eaten, the device or the iCloud user id. Record names are `barcode-<13 digits>-<contentHash>`, where `contentHash` is the first 16 hex characters of SHA-256 over the barcode and the nutrients rounded to 1 decimal. Custom foods with no barcode are never shared.
- Opt-in: a switch in Settings > Privacy, off by default and asked once, in plain words, the first time the user saves a food with a barcode. Turning it off stops sharing and community lookups. Past shared foods stay in the public database, because no one account owns them, and the screen says so.
- Share: only when the user saves a custom or incomplete scanned food with a valid barcode, with the opt-in on, and asks to share it (a separate switch on that screen, on by default only when the opt-in is on).
- Lookup: a barcode scan looks in this order: the user's saved foods, branded (offline), Open Food Facts, then the community. A community food opens a confirm screen: "These numbers were added by NuMacro users. Check the label before you log." with Log, Fix numbers (opens the custom food form) and Report. Logging a community food that the label agrees with is Confirm: a separate "This matches the label" button adds 1 to `confirmations`, once per barcode and hash per phone (remembered on the phone).
- Several versions of one barcode: show the one with the most confirmations, then the newest.
- Report: "Report these numbers" with the reasons Wrong numbers, Wrong food, Other. Adds 1 to `reports` once per record per phone. At 3 reports the food is `hidden` and no phone shows it. Hidden foods wait for Kal in the CloudKit dashboard. Reports contain no text from the user.
- Errors and offline: every CloudKit call has a 10 second timeout, never blocks logging, and a failure only shows a quiet line. Nothing retries by itself. The app works fully with no iCloud account.
- Terms: add a section on shared foods (what is sent, that it is public, that Kal may remove entries, that numbers aren't verified). The privacy draft gets the same facts. The privacy label says "Other data: product nutrition, not linked to you".
- Needs in `project.yml`: the iCloud entitlement with CloudKit and the container, and Kal turning the container's schema on in the CloudKit dashboard (a phone test and a Kal task: record type `SharedFood`, `barcode` queryable, `reports` and `confirmations` and `hidden` readable; writes of `confirmations` and `reports` are made as new records `SharedFoodVote` instead of edits, see below).
- Counts without edits: anyone can only create records in a public database, not edit another person's. So a vote is a new `SharedFoodVote` record (`foodRecordName`, `kind` confirm or report, `deviceDay` as a day number, nothing else) and the app counts votes it can query for a food with a query on `foodRecordName`. The app shows `confirmations` = the confirm votes and hides a food at 3 report votes. Kal removes bad ones by deleting records in the dashboard.

### 2.12 Document import design (set in P30, implemented in P30b to P30d)
**Scope.** v1 reads **body composition reports** (DEXA, InBody, other body-scan printouts, PDF or photo). Lab reports are not read: nothing in the targets uses them, and they are more sensitive. This is said in the Terms-friendly line on the import screen: "Body scan reports only for now."

**Pipeline** (all on the phone, nothing is uploaded)
1. `DocumentTextReader` (app, `Sources/Scanning/`): PDF gets `PDFDocument` text per page; a page with under 40 characters of text, and every photo, goes through Vision `RecognizeDocumentsRequest`/`VNRecognizeTextRequest` (accurate, language correction on). Output: `[String]` lines in reading order, at most 20 pages, at most 20,000 characters.
2. `ScanExtracting` (app, `Sources/Intelligence/ScanExtractor.swift`, same shape as `MealDescribing`): Foundation Models with `@Generable`, greedy sampling, a new session each time. Like meal description it **copies text, never converts**: fields are strings copied from the report (`"18.4 %"`, `"73.2 kg"`), because asked for numbers the model misreads units. Fields: `reportDate`, `weight`, `bodyFatPercent`, `leanMass`, `fatMass`, `boneMass`, `visceralFat`, `skeletalMuscleMass`, `restingEnergy` (the report's own BMR), each optional (empty string when absent), plus `kind` copied from the title.
3. `ScanParser` (Kit, `Import/`): works with or **without** the model. It first runs plain label matching on the lines (`body fat`, `PBF`, `% fat`, `lean`, `LBM`, `FFM`, `fat mass`, `weight`, `SMM`, `visceral`, `BMR`, and the date), then fills only the fields still empty from the model's strings. Anything the model returned that doesn't appear in the recognized text (after removing spaces) is dropped, so it can't invent numbers. Units are read by the Kit: kg, lb, g, %.
4. `ScanValidator` (Kit): accepted ranges: weight 20 to 400 kg; body fat 3 to 60 %; lean mass 10 to 150 kg; fat mass 1 to 200 kg; skeletal muscle 5 to 100 kg; visceral fat 1 to 30 (a level, not a unit); BMR 800 to 4,500 kcal. A value outside its range is dropped and shown as "Couldn't read this". When weight, body fat, lean and fat mass are all present they must agree: lean + fat within 5% of weight, fat mass within 1.5 points of weight x body fat %. If they don't, the whole report is flagged "These numbers don't add up. Check them against your report", and nothing is saved until the user has edited or confirmed each field. A missing body fat % is worked out as fat mass / weight when both exist, marked as worked out.
5. **Confirm screen.** Nothing is saved without it. Every field is an editable row (the user's units for weights), shows "From your report" or "Worked out", and can be cleared. The date defaults to the report date, else today. Primary button "Save scan" is off until at least one of body fat %, lean mass or weight is present and valid. No model and no readable text: the same screen opens empty, with "Type the numbers from your report".

**What a saved scan changes (recalibration).**
- A scan with body fat % (or lean mass and weight) updates `UserProfile.bodyFatPercent` and sets `bodyFatSource = .bodyScan`, **only if** it is the newest scan by report date and its date isn't in the future. This already switches BMR to Katch-McArdle and the lean-user rate cap, because those read the source. It goes through `updateProfile` with the same goal, so the plan does **not** restart. The weekly check then sees new targets as an ordinary change.
- Weight in a scan is **not** added to the weigh-in log by itself (weight comes only from weigh-ins). The confirm screen has a toggle "Also log this weight" , off by default, which calls `logWeight(kg:date:)`.
- A scan's own BMR is stored and shown but **never** used for targets: the app's estimate and the weekly check stay the only source.
- Deleting a scan: if it was the one that set the profile's body fat, the profile goes back to the next newest scan, else keeps the value and sets `bodyFatSource = .selfEstimate` (the number stays, trust drops).
- Delete all data deletes scans.

**Storage.** Kit `BodyScan` (Codable, Sendable, Equatable): `id: UUID`, `date: Date`, `kind: ScanKind` (`dexa, inBody, other`), `weightKg, bodyFatPercent, leanMassKg, fatMassKg, skeletalMuscleKg, visceralFat, restingEnergyKcal` all `Double?`, `source: ScanValueSource` per field is not stored; a single `workedOutFields: Set<ScanField>`. SwiftData `ScanRecord`: `id: UUID` (unique), `date`, `payload: Data` (encoded `BodyScan`). The report file or photo is **never** saved, only the confirmed numbers.

**App layer** (`Sources/App/AppModel+Scans.swift`, `AppModel` stays the only owner of data)
| Need | Use on `AppModel` |
|---|---|
| Saved scans, newest first | `scans` |
| Can the phone read documents with the model | `canExtractScans` |
| Read a file or photo into a draft | `readScan(from: ScanSource) async -> ScanDraft` (`ScanSource`: `.pdf(URL)`, `.images([Data])`, `.typed`) |
| Save a confirmed scan (and the profile change above) | `saveScan(_:logWeight:)` |
| Delete a scan | `deleteScan(_:)` |

`AppModel` takes `scanReader` and `scanExtractor` in its init with defaults, like `lookup` and `describer`; tests pass `FakeScanReader` and `FakeScanExtractor`.

**Screens.** Entry points: Progress > "Body scans" card (list newest first, "Add scan"), and Settings > Your answers > Body fat has a quiet "Import from a report" row. Add scan: three rows "Choose a PDF" (`fileImporter`), "Choose a photo" (`PhotosPicker`), "Scan with camera" (`VNDocumentCameraViewController`, uses the existing camera sentence), plus "Type the numbers". Reading shows a spinner and "Reading your report on this phone". Voice: `context/05-coaching-voice.md`; never "error", "invalid", "failed".

**Progress card.** Shows the newest scan's body fat %, lean mass, fat mass, date, and a small Swift Charts line of body fat % over scans when there are 2 or more. No judgement words about the numbers.

### 2.13 Doctor limits (P31)
Already built earlier: calorie floor and cap (`Targets`), session length (`ProgramBuilder`, `UserProfile.sessionMinutesEffective`), heavy and high-impact exercises (`ExerciseFilter`), and the sodium tip (`Tips`). `DoctorLimits` has no sugar or foods-to-avoid fields, and none are added now. What P31 adds:
- **Sodium in the meal plan:** when `sodiumLimitMg` is set, `MealPlanner` prefers recipes whose day total of food sodium (from `foods.json`, ingredients weighed as bought) stays at or under the limit. It is a preference, not a promise, because many foods lack sodium. A day over the limit is planned with the lowest-sodium good fits first. If no combination fits, the plan still shows, and the recipe sheet says "Higher in sodium than your limit."
- **Food rows:** in `PortionSheet`, when a limit is set and the portion has sodium over 40% of the limit, a quiet line "Uses about 45% of your sodium limit". Nothing else changes.
- **Checks:** a test table that every limit in `DoctorLimits` changes the output it names (calories, session length, heavy, impact, sodium plan), and that a doctor cap beats every goal and pace.

### 2.14 Events, learning, reminders and photos (set in P32, implemented in P33 to P37)
**Event goals (P33).** An event is `UserProfile.eventDate` on top of the normal goal, with an optional `eventName` (new optional field, old saves decode). Rules live in the Kit (`Events/EventPlan.swift`):
- Allowed with Lose fat, Build muscle, Recomp, Strength and Maintain. Date must be 14 days to 365 days ahead when set.
- `EventPlan.make(profile:currentWeightKg:today:calendar:)` returns `daysLeft`, `weeksLeft`, the pace the date needs (kg per week toward the goal weight), the pace the plan uses (never faster than the chosen pace, never past the safe limits in 2.3), and a status: `onTime` (goal weight reached by the date at the used pace), `needsMoreTime(reachableKg)` (the weight reachable by the date at the safe pace) or `noWeightGoal`. The app never speeds up past the safe limit to meet a date. It says what is reachable and offers: move the date, change the goal weight, or keep the plan.
- Event day is the plan's end: after it passes, Today offers the goal-reached style card ("Maintain", "A new goal", "Keep going"), nothing switches by itself.
- Today shows a calm countdown row ("45 days to Sam's wedding") under the hero, no red, no pressure. The three-path chart already runs to the event (`horizonWeeks`) and draws an event marker on the last week.
- Onboarding Goal step gets an optional "Add an event date" row (name plus date). Settings > Your answers > Goal edits it. Changing only the event does not restart the plan.

**Learn (P34).** Opens from a quiet row on Today. All content is a bundled JSON file, `Sources/Resources/lessons.json`, 12 lessons, each 150 words or less, in this order: read a food label, estimate a portion, protein targets, why weight moves day to day, calories vs trend, choose a starting weight, progressive overload, reps in reserve, rest and sleep, eating out, a plateau, a bad week. Each lesson has 1 to 3 skill-check questions (multiple choice, 3 options, one right answer, and a one-line reason shown after any answer, no score words like "wrong"). Kit (`Learning/`): `Lesson`, `SkillCheck`, `LearningProgress` (which lessons are read and which checks passed), `CoachMode` and `CoachModeAdvisor`.
- **Coach mode** has three levels: Guided (the app gives every number; the default), Shared (Eat shows the day's protein and calories as a range "about 150 to 170 g" and asks to confirm a portion before the app fills it), Independent (the app shows the targets only when opened, and the weekly check explains but doesn't push). The advisor suggests the next level after 6 lessons read and 80% of checks right in the last 10 answers, and the user taps to accept; it never switches by itself, and the user can go back any time. Level is saved in `UserDefaults` (`coachMode`) and cleared by delete all data. Level 2 and 3 only change wording and what is revealed first; targets and safety limits don't change.
- Lessons use the user's own numbers where they exist (their protein target, their unit system). Weekly: Today may show one lesson card, at most one a week, when none is unread this week.

**Reminders (P35).** Local notifications only (`UNUserNotificationCenter`), no server, no push. Settings > Reminders: weigh-in, workout days, meals (breakfast, lunch, dinner), each off by default with a time picker; permission is asked only when the first one is switched on. Re-engagement nudges follow `context/05-coaching-voice.md`: one each after 3, 10 and 30 days without opening the app, then none. They are rescheduled each time the app goes to the background (cancelled and set again from now) and cancelled when it opens, so nothing fires for an active user. Never more than one NuMacro notification a day outside the user's own scheduled ones: a nudge is skipped if its day already has one of the user's reminders. Kit `Reminders/NudgePlan.swift` decides the dates (pure, tested); `Sources/Notifications/ReminderScheduler.swift` talks to the system behind a protocol so tests use a fake. Texts live in one `ReminderText` file. No em-dash, no urgency words.

**Photos (P36).** `HeroImage` looks for `hero-<name>` in `Sources/Resources/HeroPhotos.xcassets` and falls back to the existing gradient when missing, so nothing breaks without photos. Names: `hero-today`, `hero-train`, `hero-eat`, `hero-progress`, plus per workout type `hero-push`, `hero-pull`, `hero-legs`, `hero-upper`, `hero-lower`, `hero-fullbody`, `hero-cardio`, `hero-rest`. Today and Train heroes pick the workout-type photo. Kal supplies or licenses the pictures (Unsplash, Pexels or his own); a build session never downloads photos. `Sources/Resources/Photos/CREDITS.md` lists each file, photographer, source link and license, and is created with empty rows for every name now.

**Polish (P37).** A checklist pass over every screen: empty, loading and error states with calm words, VoiceOver labels on icon buttons, charts and stat tiles, Dynamic Type up to the largest accessibility size without cut-off text, Reduce Motion, 44 pt tap targets, contrast in light and dark, and a copy review against `context/05-coaching-voice.md`.

### 2.15 Exercise art and muscle map (Kal, 2026-12-18; designed in chat, Milestone 8)
**Goal.** Every exercise shows a "How to do it" pair (01 start, 02 end) and an icon, drawn as a 3D anatomy figure in one consistent style, in a male and a female version. The figure shown follows the onboarding answer (`profile.sex`), with a Settings choice to switch. A "Muscles worked" card shows a front and back body map with the exercise's primary muscle in `#FF5A1F` and secondary muscles in pale peach `#FFBB95`. A weekly muscle map colours each muscle by how much it has been trained this week and updates every time a workout is finished. Build order: men's pictures, body maps and app screens first (Part A), then the women's version (Part B).

**Pipeline** (all in `tools/exercise-figure/`, guide in `context/07-exercise-art.md`): MakeHuman CC0 bodies are sculpted, dressed and rigged in Blender; each exercise is a small JSON pose file; a checker finds problems in plain words without needing pictures, so DeepSeek can write and fix poses; Blender renders on the Mac (Metal GPU). The engine, the checker and three finished poses (barbell-back-squat, push-up, one-arm-dumbbell-row) were built in P39.

**Assets** (one catalog, `Sources/Resources/ExerciseImages.xcassets`, 720 x 720 PNG under 150 KB):
| Image | Asset name |
|---|---|
| Male exercise images | `<id>-start`, `<id>-end`, `<id>-icon` (the names `ExerciseImage` already uses) |
| Female exercise images | `<id>-start-female`, `<id>-end-female`, `<id>-icon-female` |
| Body map base | `musclemap-<sex>-<front or back>` (600 x 1200) |
| Body map masks | `musclemap-<sex>-<front or back>-<group>` for the 10 `MuscleGroup` cases (white with alpha, 600 x 1200) |
If a female image is missing, the app shows the male one; if both are missing, the existing placeholder.

**Body maps (changed 2026-12-18).** Kal: the rendered 3D maps look nothing like real muscles. They are now drawn as original vector anatomy drawings (SVG, see P41b) with every muscle its own shape, in the clean illustrated style of a premium fitness app: light grey muscles with soft shading and fine fibre lines, thin white lines between muscles, faceless head with hair. Anatomy must be correct (real muscle shapes, sizes and positions); never trace or copy any existing app's or library's drawing. The asset names and the app side below stay the same. Old 3D method, kept only for reference: relaxed standing pose with arms slightly away from the body, facing the camera (front) and turned 180 degrees (back), long lens, the same light as the exercise images, no clothing (smooth anatomy figure like Kal's examples), hair kept. Masks are rendered with the skin emitting the group mask `m_<group>` and everything else black, then saved as white with that brightness as alpha, so each mask covers only the visible part of the muscle. The app stacks the base, then each coloured mask with `.blendMode(.multiply)` so the shading shows through.

**Weekly muscle summary (Kit, `Training/WeeklyMuscleSummary.swift`).**
- Week = Monday to Sunday in the user's calendar, containing `today`. Only finished workouts count.
- Each completed working set adds 1.0 set to the exercise's primary group and 0.5 to each secondary group.
- Level per group: `none` (0), `light` (more than 0, under 4), `building` (4 to under 8), `onTarget` (8 to 20), `above` (over 20). The 8 to 20 range is the weekly volume from 2.8.
- Colours (app, `Theme`): none = no overlay, light `#FFD9C7`, building `#FFA67E`, onTarget `#FF5A1F`, above `#C2410C`.
- Summary lines (at most 3, coaching voice): groups on target ("Chest: 10 sets, on target"), then the group furthest under target that the plan trains this week ("Hamstrings: 2 of 8 sets so far"), then untouched planned groups ("Calves not trained yet this week"). Never more than 3 lines, no guilt words.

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

## 4. Phases

**Model tags.** `[Claude]` = run `claude` (limited plan, use as little as possible; autobuild runs it on Sonnet): planning, architecture and data model, tricky bugs DeepSeek failed three times, App Store / StoreKit / privacy, milestone reviews. Claude writes the spec; DeepSeek writes the code. `[DeepSeek]` = run `cds`: screens from a clear spec, simple features, tests, renames, copy, small fixes, docs.

**Ticking.** A phase heading starts with `[ ]`; when done, change it to `[x]`. Phases marked `(STOP: phone test first)` are where Kal tests the last milestone on his iPhone before continuing.

**Rules.** One phase per session, in order. Read only `AGENTS.md`, `state/plan.md`, `state/progress.md` and the files the phase names. Touch only the files listed. A phase is done only when its "Done when" check passes; then tick it, update `state/progress.md` and stop. If a [DeepSeek] phase fails, write the problem in `state/feedback.md`; after the third failed try, retag the phase [Claude].

Each milestone starts with a [Claude] planning phase that rewrites that milestone's [DeepSeek] phases into the same explicit format as Milestone 1 (exact files, steps, done when).

---

### Milestone 1: Logic core (NuMacroKit)

#### [x] P01 [Claude] Lock architecture and data model
- Files: `NuMacroKit/Package.swift` (swift-tools-version 6.0, Foundation only, library `NuMacroKit`, test target `NuMacroKitTests`), empty folders from 2.1, `NuMacroKit/Sources/NuMacroKit/Profile/Enums.swift`, `Profile/UserProfile.swift`, `Body/WeightSample.swift`, `NuMacroKit/Tests/NuMacroKitTests/SmokeTests.swift`, `state/plan.md`.
- Steps: 1) Create the package and folders. 2) Write all Profile enums (Sex, Lifestyle, Experience, Goal, Pace, Equipment, Injury, DietTag, Allergen, UnitSystem) and `UserProfile` as `Sendable` structs. 3) Add a section "2.7 Data model (locked)" to this plan listing every SwiftData model, every field and its type, and every Theme token name from `context/06-visual-style.md`. 4) Rewrite P02 to P06 below if any detail changed.
- Done when: `swift test --package-path NuMacroKit` passes 1 smoke test, and section 2.7 exists.

#### [x] P02 [DeepSeek] BMR, age and units
- Files: `NuMacroKit/Sources/NuMacroKit/Body/BMR.swift`, `Body/Age.swift`, `Units/UnitConverter.swift`, `NuMacroKit/Tests/NuMacroKitTests/BMRTests.swift`, `UnitConverterTests.swift`.
- Steps:
  0. First run `swift test --package-path NuMacroKit`. If P01's files fail to compile, fix only those errors.
  1. `Age.years(birthDate:on:calendar:) -> Int` (whole years).
  2. `BMR.mifflin(sex:weightKg:heightCm:age:) -> Double`: male `10*kg + 6.25*cm - 5*age + 5`, female same with `- 161`.
  3. `BMR.katch(leanMassKg:) -> Double` = `370 + 21.6 * leanKg`. `BMR.leanMass(weightKg:bodyFatPercent:)`.
  4. `UnitConverter`: kg↔lb (2.2046226), cm↔ft+in, rounding helpers.
  5. Tests (exact): male 80 kg, 180 cm, 30 y = 1780.0. Female 60 kg, 165 cm, 28 y = 1330.25. Lean mass 80 kg at 20% = 64.0; Katch(64) = 1752.4. Birth 1996-06-15, on 2026-06-14 = 29, on 2026-06-15 = 30. 80 kg = 176.4 lb (1 decimal).
- Done when: all tests pass.

#### [x] P03 [DeepSeek] TDEE, goal rate, calorie and macro targets
- Files: `Energy/TDEE.swift`, `Energy/GoalRate.swift`, `Energy/Targets.swift`, `Energy/Macros.swift`, tests `EnergyTests.swift`.
- Steps:
  1. Lifestyle factors: sedentary 1.2, light 1.375, moderate 1.55, active 1.725.
  2. Training energy per day = `5 * weightKg * trainingHoursPerWeek / 7`.
  3. TDEE = BMR * factor + training energy, rounded to nearest 10.
  4. Weekly rate (% body weight): loseFat slower 0.5, standard 0.75, faster 1.0; buildMuscle beginner 0.5, returning 0.4, experienced 0.25 (pace multiplies by 0.75 / 1.0 / 1.25); recomp, maintain 0; strength +0.1.
  5. Daily change kcal = `weightKg * rate/100 * 7700 / 7`. Surplus clamped to +100...+500; deficit to -1000...0.
  6. Calories = TDEE + change, rounded to nearest 10, never below max(BMR * 1.1, 1500 male / 1200 female), never above a doctor cap if set.
  7. Macros: protein = proteinPerKg * kg (default 2.0 loseFat, else 1.8), fat = round(calories * 0.27 / 9) but at least round(0.6 * kg), carbs = round((calories - P*4 - F*9) / 4), min 0. Rounding is half-up. `totalKcal = P*4 + C*4 + F*9`.
  8. Test (exact): male, BMR 1780, light, 80 kg, 4 h/week training, buildMuscle, beginner, standard. TDEE = 2680. Change = +440. Calories = 3120. Protein 144, fat 94, carbs 425, totalKcal 3122. Add one loseFat test and one floor test (tiny female, faster) that hits 1200.
- Done when: all tests pass.

#### [x] P04 [DeepSeek] Trend weight and rate of change
- Files: `Body/TrendWeight.swift`, `Body/RateOfChange.swift`, tests `TrendTests.swift`.
- Steps:
  1. Input: `[WeightSample(date, kg)]`, sorted by date. One value per day (average if several).
  2. Trend: first trend = first weight. For each next sample with `d` days gap: `trend += (1 - pow(0.9, d)) * (weight - trend)`.
  3. Rate: least-squares slope of trend vs day number over the last 14 days, in kg per week (slope * 7). Needs 7+ days, else nil.
  4. Tests: weights 80 then 81 next day → trend 80.1. Same with a 3-day gap → 80.271 (3 decimals). Constant 80 for 14 days → rate 0. Trend line rising exactly 0.05 kg/day → rate 0.35 (2 decimals).
- Done when: all tests pass.

#### [x] P05 [DeepSeek] Weekly adjuster
- Files: `Energy/WeeklyAdjuster.swift`, tests `AdjusterTests.swift`.
- Steps:
  1. Inputs: goal direction (+1 gain, -1 loss, 0 maintain), target kg/week, actual kg/week (optional), weigh-ins in last 7 days, adherent days of last 7 (optional), current offset kcal, week index, last adjusted week index.
  2. If week index == last adjusted → no change (idempotent). If weigh-ins < 4 → no change, reason "needMoreWeighIns".
  3. progress = actual / target (for gain/loss). Moving wrong way (sign opposite to goal) → +150 toward goal. progress < 0.5 → +100 toward goal. progress > 1.5 → -100 (away from goal). Else 0. Maintain: |actual| > 0.1% body weight per week → 100 back toward zero.
  4. Adherence gate: if adherent days < 5 and the change would add food on a gain goal (or remove food on a loss goal), no change, reason "eatThePlanFirst".
  5. Offset bounds: gain goal -300...+600, loss goal -600...+300. Return new offset + reason enum.
  6. Tests: one per branch above with exact offsets, plus bound clamp and idempotency.
- Done when: all tests pass.

#### [x] P06 [DeepSeek] Three-path projection
- Files: `Projection/ThreePathProjection.swift`, tests `ProjectionTests.swift`.
- Steps:
  1. Inputs: start weight, weeks, target kg/week, baseline kg/week (default 0), adherence 0...1, observed kg/week (optional, used only after 14+ days).
  2. Weekly points for three lines: noChange = start + baseline*w; fullPlan = start + target*w; yourPace = start + rate*w where rate = baseline + adherence*(target - baseline), averaged 50/50 with observed when available.
  3. Tests: adherence 0 → yourPace equals noChange; 1 → equals fullPlan; 0.5 with target 0.4 → week 10 = start + 2.0; ordering noChange ≤ yourPace ≤ fullPlan for gain goals.
- Done when: all tests pass.

#### [x] P07 [Claude] Milestone 1 review
- Read the Kit and tests only. Fix design problems, confirm formulas match 2.3, then rewrite Milestone 2's phases if anything changed.
- Done when: all Kit tests pass and the review notes are in `state/progress.md` under Decisions.

---

### Milestone 2: First app on the iPhone (onboarding, Today, Progress, Settings)

#### [x] P08 [Claude] HealthKit service and app architecture
- Files: `project.yml`, `Sources/App/NuMacroApp.swift`, `Sources/App/AppModel.swift`, `Sources/Store/*.swift` (SwiftData models from 2.7 + mapping to Kit types), `Sources/Health/HealthService.swift` (actor: auth, read weight/body fat/height/sex/birth date/steps/active energy, write weight, observer + background delivery).
- Done when: app builds and launches on Kal's iPhone to an empty Today tab; a weight added in Apple Health shows in the app log (debug text is fine for this phase).

#### [x] P09 [DeepSeek] Design system
- Files: `Sources/DesignSystem/Theme.swift`, `Fonts.swift`, `PrimaryButton.swift`, `StatTile.swift`, `HeroHeader.swift`, `SectionLabel.swift`, `ProgressBar.swift`, `Sources/Resources/Fonts/Anton-Regular.ttf`, `Sources/App/NuMacroApp.swift` (font registration and appearance), `Sources/Features/Today/TodayView.swift` (show the components).
- Steps: 1) Copy every token from `context/06-visual-style.md` into `Theme` as light/dark `Color`s. 2) `Fonts.display(size:relativeTo:)` for Anton, system font for the rest. Register the font in code: `Fonts.register()` calls `CTFontManagerRegisterFontsForURL` with the bundled file, once, from `NuMacroApp.init`. Don't use `INFOPLIST_KEY_UIAppFonts`: Xcode ignores it (checked in P08). 3) Build each component exactly as the style guide describes, each with a `#Preview` in light and dark. 4) Appearance setting stored with `@AppStorage("appearance")` (system/light/dark) applied at the root with `.preferredColorScheme`. 5) Anton: download `Anton-Regular.ttf` from the Google Fonts repo (`ofl/anton`); if downloading isn't possible, stop and ask Kal to add the file.
- Done when: on the iPhone, Today shows a HeroHeader with the fallback gradient, a PrimaryButton and three StatTiles, and switching the phone between light and dark changes the colors.

#### [x] P10 [DeepSeek] Onboarding, steps 1 to 4
- Files: `Sources/Features/Onboarding/OnboardingFlow.swift`, `OnboardingDraft.swift`, `GoalStep.swift`, `AboutYouStep.swift`, `HealthStep.swift`, `TrainingStep.swift`, `Sources/App/RootView.swift` (show `OnboardingFlow` while `model.profile` is nil, else the tabs), `Sources/Features/Today/TodayView.swift` (remove the temporary Connect button).
- Steps: progress bar at top showing step X of 8; one question group per screen; "Why we ask" one-liners; Health step calls `model.connectHealth()`, then `model.health.snapshot()` to pre-fill empty answers only, and shows the scale tip ("Don't have a smart scale? An affordable one like RENPHO syncs your weight to Apple Health."). Copy follows `context/05-coaching-voice.md`.
- Kit details: save `bodyFatSource` with any body-fat value (typed = `selfEstimate`, from Apple Health = `smartScale`, DEXA or InBody report = `bodyScan`). Show heights with `cmToFeetAndWholeInches`. Goal weight is optional and must be on the goal's side of the current weight. Don't allow a goal weight under `18.5 * (heightCm / 100)^2` kg, or the Lose fat goal when current weight is already under it; say why in one kind sentence and suggest Maintain.
- Done when: on the iPhone you can tap through steps 1 to 4 and go back without losing answers.

#### [x] P11 [DeepSeek] Onboarding, steps 5 to 8
- Files: `LimitsStep.swift`, `FoodStep.swift`, `AgreementStep.swift`, `SummaryStep.swift`, `Sources/Resources/terms-of-use.md` (copy of `legal/terms-of-use.md`).
- Steps: Limits (injuries, doctor limits), Food (diet tags, allergens, liked foods), Agreement (two-sentence summary from `context/05-coaching-voice.md`, link opens bundled Terms, "I'm 18 or older" toggle, "I agree" button; store terms version and date), Summary (targets and mini three-path chart from the entry points in 2.7, "Start my plan"). Save with `model.completeOnboarding`. If it throws, show a short error and let them try again.
- Done when: finishing onboarding lands on Today, and relaunching the app skips onboarding.

#### [x] P12 [DeepSeek] Today screen
- Files: `Sources/Features/Today/TodayView.swift`, `TodayViewModel.swift`, `LogWeightSheet.swift`.
- Steps: layout exactly like the "Kinetic Athlete" mockup: hero with day X and goal, one primary action (Log weight if not weighed today, else Start workout once training exists), tiles for kcal target, protein target, trend weight, coach note from the newest AdjustmentRecord's reason (one line of copy per `AdjusterReason`; `atSafeLimit` must not promise a calorie change). Run the weekly check on app open and after each weigh-in, exactly as in 2.7. Use the `AppModel` calls in 2.7 for all of it.
- Done when: values on Today match the onboarding summary; logging a weight updates the trend tile immediately.

#### [x] P13 [DeepSeek] Progress tab and Settings
- Files: `Sources/Features/Progress/ProgressTab.swift` (not `ProgressView`, which is a SwiftUI name), `ThreePathChart.swift`, `Sources/Features/Settings/SettingsView.swift`, `AboutView.swift`, `HowItWorksView.swift`, `Sources/App/RootView.swift` (add the Progress tab).
- Steps: three-path weight chart (Swift Charts) from `ThreePathProjection.make`, with logged weigh-ins on top and legend; Settings with Appearance, profile basics (changing the goal restarts the plan as in 2.7), About (Terms, "How NuMacro calculates" listing formulas from 2.3), Delete all data (confirmation, says that data in Apple Health stays there).
- Done when: chart shows on the phone with the three labeled lines; Appearance switch works; Delete all data returns to onboarding.

#### [x] P13b [Claude] Units: imperial (lb, ft/in) or metric (kg, cm), in onboarding and Settings
Kal's phone feedback (2026-12-17): let people pick units during onboarding and change them any time in Settings, before Milestone 3.
- Files: `NuMacroKit/Sources/NuMacroKit/Units/UnitConverter.swift`, `NuMacroKit/Tests/NuMacroKitTests/UnitConverterTests.swift`, `Sources/Features/Onboarding/OnboardingDraft.swift`, `GoalStep.swift`, `AboutYouStep.swift`, `HealthStep.swift`, `SummaryStep.swift`, `Sources/Features/Today/TodayViewModel.swift`, `LogWeightSheet.swift`, `Sources/Features/Progress/ThreePathChart.swift`, `ProgressTab.swift`, `Sources/Features/Settings/SettingsView.swift`, plus app tests that cover the draft and Today view model.
- Rules:
  1) Storage does not change: weights stay in kg and heights in cm everywhere (SwiftData, Kit, Apple Health). Units are only how numbers are shown and typed. The choice lives in `UserProfile.unitSystem` (already saved, older profiles decode as `.imperial`); during onboarding it lives in `OnboardingDraft.unitSystem`.
  2) Default for a new user: `.imperial` when `Locale.current.measurementSystem == .us`, else `.metric`. Set it once when the draft is created.
  3) Kit: add `UnitSystem.weightUnit` ("lb" or "kg"), `UnitConverter.displayWeight(kg:in:)` (lb or kg, rounded half-up to 1 decimal), `UnitConverter.kg(fromDisplay:in:)`, and a height pair `displayHeight(cm:in:)` (cm as a whole number, or "5 ft 9 in" via `cmToFeetAndWholeInches`) and `cm(feet:inches:)` reusing `feetAndInchesToCm`. Tests: 80 kg shows 176.4 lb; 176.4 lb converts back to 80.0 kg within 0.05; 175 cm shows 5 ft 9 in; 5 ft 9 in is 175.3 cm; 6 ft 0 in never shows as 5 ft 12 in.
  4) Onboarding: on step 1 (Goal), above the goal weight, a segmented control "Units" with "lb, ft/in" and "kg, cm". On step 2 (About you), the same control again at the top so it can be changed where height and weight are typed. Switching converts any numbers already typed (draft text fields hold the value in the shown unit; parsed `heightCm`, `weightKg`, `targetWeightKg` always return metric). Imperial height uses two fields, ft and in. Health prefill fills fields in the chosen unit. Error messages name the chosen unit ("Enter your weight in lb, for example 165." / "Enter your height in feet and inches, for example 5 ft 9 in."). Accepted ranges stay 20 to 400 kg and 100 to 250 cm, checked after converting. The chosen unit is saved into the profile by `completeOnboarding`.
  5) Settings: a "Units" section with the same two choices, right under Appearance. Changing it saves right away through `model.updateProfile` (does not restart the plan: only a goal change does). The profile editor's goal weight field uses the chosen unit.
  6) Show the chosen unit everywhere a weight or height is shown or typed: Today trend weight tile and its caption, Log weight sheet (pre-fill, unit label, accessibility label, error "between 44 and 880 lb" or "between 20 and 400 kg"), Summary targets and mini chart, Progress chart y-axis values, weigh-in dots and legend, Settings profile summary, HealthStep captions. Convert in the view model or view right before showing, never in Kit math. "How NuMacro calculates" keeps its formulas in kg and cm (that's how the formulas are written).
- Done when: Kit and app tests pass and the app builds with zero warnings. Phone tests (add to `state/phone-tests.md`): pick lb, ft/in in onboarding, type 5 ft 9 in and 165 lb, switch to kg, cm and back: values convert and stay; Summary shows lb. Today, Log weight and Progress show lb. Switch Settings > Units to kg, cm: every screen shows kg right away, the plan does not restart (Day X unchanged), and Apple Health still gets the right weight when you log one.

#### [x] P13c [DeepSeek] Edit every onboarding answer from Settings
Kal's request (2026-12-17): he wants to correct any onboarding answer later (his bulk calories were low because daily activity was set too low, and Settings could only change name, goal, pace and goal weight).
- Files: `Sources/Features/Onboarding/OnboardingDraft.swift`, `AboutYouStep.swift`, `Sources/Features/Settings/SettingsView.swift`, new `Sources/Features/Settings/EditAnswersView.swift`, app tests for the draft (new `Tests/OnboardingDraftEditTests.swift` or the existing draft tests file).
- Steps:
  1) `OnboardingDraft.init(profile: UserProfile)`: fills every field from the profile, showing numbers in `profile.unitSystem` (use the existing `text(forKg:in:)` and height helpers), doctor limit numbers as text, `isAdult = true`, and the weight field from `profile.startWeightKg` (it isn't edited, see step 4).
  2) `OnboardingDraft.applying(to profile: UserProfile) -> UserProfile?`: returns the profile with every answer from the draft, keeping `startDate`, `startWeightKg`, `eventDate` and `proteinPerKg` from the old profile. Reuse the mapping in `makeProfile` (move the shared part into one private helper, don't copy it). Returns nil when a required answer is missing.
  3) `EditAnswersView(step: OnboardingStep)`: a screen with the matching onboarding step view (`GoalStep`, `AboutYouStep`, `HealthStep`, `TrainingStep`, `LimitsStep` or `FoodStep`) bound to a draft made with step 1, inside a ScrollView with the same padding as onboarding. Toolbar: Cancel and Save. Save runs `draft.problem(for: step)`; if there's a problem, show it in plain text and stay. Otherwise it calls `model.updateProfile(draft.applying(to: profile))` and closes. If saving throws, show a short error and let them try again.
  4) `AboutYouStep` gets `var showsWeight = true`. In Settings it is false: the weight field is hidden and one line says "Your weight comes from your weigh-ins. Log a new one on Today." (current weight always comes from the weigh-in log, see 2.7).
  5) Settings: replace the old profile editor with a "Your answers" section, one row per step: Goal, About you, Apple Health, Training, Limits, Food. Each row shows a one-line summary in the chosen units (for example "Build muscle, Faster, goal 165 lb", "38, male, 5 ft 9 in", "4 days, 60 min, full gym, beginner, light activity") and opens `EditAnswersView`. Keep the existing behavior: only a goal change restarts the plan (`AppModel.updateProfile` already does this); before saving a goal change, confirm with "Changing your goal starts a new plan from today." Agreement isn't editable; About keeps showing the Terms.
  6) After a save that changes daily calories, show a short note under "Your answers" for that visit: "Daily calories: 2,370 → 2,690 kcal." Read both values with `model.targets(on: .now)` before and after the save.
  7) Remove the old `ProfileEditView` once nothing uses it. Copy follows `context/05-coaching-voice.md`.
- Tests: `init(profile:)` then `applying(to:)` without changes gives back the same profile (in metric and in imperial); changing lifestyle from sedentary to light raises `Targets.make` calories; start date and start weight are kept; a goal change still restarts the plan through `updateProfile`.
- Done when: tests pass and the app builds with zero warnings. Phone tests (add to `state/phone-tests.md`): Settings > Your answers > About you: weight is hidden. Settings > Your answers > Training: change daily activity and save: the calorie note shows old and new values, Today's Calories tile matches, Day X doesn't change. Edit Training, Limits and Food and reopen them: the new answers stay. Change the goal: the confirmation shows, then Today shows Day 1.

#### [x] P14 [Claude] Milestone 2 review and plan Milestone 3 (STOP: phone test first)
- Read `state/feedback.md` from Kal's phone testing, fix architecture-level issues, build what happens when the goal weight is reached (Kal decided 2026-12-17: when trend weight reaches the goal weight, Today shows a short note that the goal is reached, using their own numbers and no hype, with one tap to switch to Maintain, plus the choice to set a new goal or keep going; nothing changes on its own), then rewrite Milestone 3 into explicit [DeepSeek] phases.

---

### Milestone 3: Training
Every rule and type name is in 2.8. If a phase and 2.8 disagree, 2.8 wins.

#### [x] P15 [Claude] Training types, split templates and exercise schema
- Files: `NuMacroKit/Package.swift` (add `resources: [.process("Resources")]` to the target), `NuMacroKit/Sources/NuMacroKit/Training/TrainingEnums.swift`, `Exercise.swift`, `ExerciseCatalog.swift`, `SplitTemplate.swift`, `Program.swift`, `NuMacroKit/Sources/NuMacroKit/Resources/exercises.json`, `NuMacroKit/Tests/NuMacroKitTests/ExerciseCatalogTests.swift`, `SplitTemplateTests.swift`, `state/plan.md`.
- Steps:
  1. Write every type in 2.8 as `public`, `Codable`, `Sendable`, `Equatable`, with public inits.
  2. `ExerciseCatalog.load() throws -> [Exercise]` decodes the bundled JSON, sorted by id. `ExerciseCatalog.problems(in:) -> [String]` returns one line per broken rule in 2.8 "Catalog rules"; coverage rules go in a separate `coverageProblems(in:)`, because 10 entries can't pass them.
  3. Write 10 sample entries: one each for squat, hinge, horizontalPush, verticalPush, horizontalPull, verticalPull, lunge, lateralRaise, elbowFlexion, coreBrace, mixing all three equipment levels.
  4. `SplitTemplate.choose(goal:experience:days:)` and the day templates from 2.8.
  5. Check 2.8 against the working code. Correct 2.8 and P16 to P20 if a detail changed.
- Done when: Kit tests pass (the 10 entries have no `problems`; every goal, experience and 1 to 7 days gives a split whose day count is `min(days, 6)`), and the app still builds.

#### [x] P16 [DeepSeek] Fill the exercise catalog to 150
- Files: `NuMacroKit/Sources/NuMacroKit/Resources/exercises.json`, `NuMacroKit/Tests/NuMacroKitTests/ExerciseCatalogTests.swift`.
- Steps: 1) Copy the shape of the 10 sample entries exactly and keep those entries. 2) Add entries pattern by pattern, in the order of `MovementPattern`, until there are at least 150 and `coverageProblems` is empty. 3) Use common gym names. One cue per exercise: one plain sentence, no em-dash, following `context/05-coaching-voice.md`. 4) Fill `avoidFor` from the 2.8 injury table; when unsure, include the injury. Include safe choices for each injury in the home and bodyweight settings too (for example, no-equipment push and triceps moves that don't load the wrist), because P17 needs at least 2 exercises on every day for every injury and setting. 5) Add tests: 150 or more entries, `problems` empty, `coverageProblems` empty.
- Done when: all Kit tests pass.

#### [x] P17 [DeepSeek] Program builder
- Files: `NuMacroKit/Sources/NuMacroKit/Training/ProgramBuilder.swift`, `ExerciseFilter.swift`, `NuMacroKit/Tests/NuMacroKitTests/ProgramBuilderTests.swift`, and `NuMacroKit/Sources/NuMacroKit/Resources/exercises.json` only to add a safe exercise when the last test in step 4 finds a gap.
- Steps:
  1. `ExerciseFilter.allowed(_ catalog: [Exercise], for profile: UserProfile) -> [Exercise]` applies 2.8 "Filter", in order.
  2. `ProgramBuilder.make(profile: UserProfile, catalog: [Exercise], swaps: [String: String] = [:]) -> Program` follows 2.8 "Building a day", using `SplitTemplate.choose`, `DayKind.slots` and `MovementPattern.fallbackMuscles` from P15. `swaps` maps an exercise id to the id the user chose; ignore a swap whose new exercise isn't allowed.
  3. `ProgramBuilder.alternatives(to: Exercise, profile:, catalog:) -> [Exercise]`: allowed, same pattern, not the same id, sorted by 2.8 "Ranking", first 5.
  4. Tests: same input twice gives an equal program; 4 days, beginner, build muscle gives Upper/Lower with 4 days; 60 minutes gives 6 exercises and 30 minutes gives 3; a doctor limit of 30 minutes wins over 60; with a shoulder injury no exercise has `shoulder` in `avoidFor`; bodyweight only never returns an exercise that needs more; `avoidHeavyLifting` removes every `isHeavy` exercise; no exercise appears twice in one day; a swap is used, and an unsafe swap is ignored; every injury alone, with every equipment level and 1 to 7 days, gives at least 2 exercises on every day.
- Done when: all Kit tests pass.

#### [x] P18 [DeepSeek] Progression, deloads and personal records
- Files: `NuMacroKit/Sources/NuMacroKit/Training/Progression.swift`, `Deload.swift`, `PersonalRecords.swift`, `NuMacroKit/Tests/NuMacroKitTests/ProgressionTests.swift`.
- Steps:
  1. `Progression.next(exercise:prescription:history:bodyWeightKg:today:isDeload:calendar:) -> SetTarget`, where `history` is `[LoggedExercise]` for that exercise, oldest first. Apply 2.8 "Progression" from top to bottom.
  2. `Deload.isDeload(programStart:sessions:today:calendar:) -> Bool` follows 2.8 "Deload".
  3. `PersonalRecords.estimatedOneRepMax(loadKg:reps:) -> Double?` and `PersonalRecords.new(in:previous:) -> [PersonalRecord]` follow 2.8 "Records".
  4. Tests (exact): barbell 60 kg, range 6 to 10, sets 10/10/10 at 2 RIR gives 62.5 kg x 6. Sets 10/9/8 gives 60 kg x 9. Sets 5/5/4 once keeps 60 kg x 6. Two sessions in a row under 6 reps gives 55 kg x 6 (60 x 0.9 = 54, rounded to the nearest 2.5). Last session 8 days ago at 60 kg gives 55 kg (54 rounded). Deload at 60 kg gives 55 kg. 100 kg x 5 has an estimated max of 116.7 (1 decimal). 13 reps gives no estimate. The first ever session gives no records.
- Done when: all Kit tests pass.

#### [x] P19 [Claude] Save workouts and connect training to AppModel
- Files: `Sources/Store/WorkoutRecord.swift`, `SwapRecord.swift`, `AppSchema.swift`, `Sources/App/AppModel+Training.swift`, `AppModel.swift`, `Tests/TrainingModelTests.swift`.
- Steps: build the two models and every `AppModel` call in 2.8 "App layer". An unfinished workout is saved after every set, so closing the app loses nothing. `deleteAllData` also deletes workouts and swaps. A goal change keeps both. Check that a database saved before this phase still opens.
- Tests: an unfinished workout survives a relaunch; finishing moves `nextWorkoutDay` on by one and wraps around; discarding deletes it; a swap survives a relaunch; delete all data clears both models.
- Done when: app and Kit tests pass and the app builds with zero warnings.

#### [x] P19b [DeepSeek] Train tab and Today's workout
- Files: `Sources/Features/Train/TrainView.swift`, `WorkoutDayCard.swift`, `SwapExerciseSheet.swift`, `TrainingText.swift` (titles for splits, muscles and prescriptions), `Sources/App/RootView.swift`, `Sources/Features/Today/TodayView.swift`, `TodayViewModel.swift`, `Tests/TrainingTextTests.swift`.
- Steps:
  1. Add the Train tab between Today and Progress (`dumbbell` symbol).
  2. Train: hero with the next workout's name and "Workout X of Y"; its exercises, each with sets x reps and the target load in the user's units; the other days of the week below, collapsed. Tapping an exercise opens the swap sheet (cue, `trainingAlternatives`, one tap to swap).
  3. Primary button on Train: "Start workout", or "Continue workout" when `activeWorkout` exists. Until P19c, it calls `startWorkout()` and shows the active workout's exercise list in place, with a quiet "Discard workout" that asks first.
  4. Today: after today's weigh-in, "Start workout" becomes the primary action, unless a workout was finished today or the goal-reached card shows. It switches to the Train tab. A finished workout shows a checkmark row like "Weighed in today".
  5. After 7 or more days without a workout, one line on Train: "Picking up where you left off. Loads are a little lighter today." Never show a count of missed days.
- Done when: tests pass and the app builds with zero warnings. Add phone tests: the Train tab shows a program that fits your days, equipment and injuries; swapping an exercise stays after a relaunch; changing training days in Settings changes the program.

#### [x] P19c [DeepSeek] Workout logger
- Files: `Sources/Features/Train/WorkoutView.swift`, `WorkoutViewModel.swift`, `SetRow.swift`, `RestTimer.swift`, `WorkoutSummaryView.swift`, `TrainView.swift`, `Tests/WorkoutViewModelTests.swift`.
- Steps:
  1. `WorkoutView` opens full screen from Start or Continue. One exercise at a time, "Exercise X of Y" with a progress bar, rows of sets pre-filled from `SetTarget`. The primary button is "Log set". Load and reps can be changed with steppers or by typing. Bodyweight exercises show no load; timed ones show seconds.
  2. After the last set of an exercise, ask once "How many more could you do?" with 0, 1, 2 and 3+ (saved as RIR 0 to 3). Skipping saves nil.
  3. `RestTimer` stores an end date, not a countdown, so it stays right after the app was in the background. It starts after every logged set with the prescription's rest, with +30 s and Skip. Haptic at zero. No notifications in this phase.
  4. "This hurts" in the exercise's menu offers `trainingAlternatives` for today only, with the line "Stop this exercise for today. Chest pain or dizziness means stop and get medical help."
  5. Finish shows the summary: sets done, time, and new records from `finishWorkout()`, one calm line each with a haptic. Finishing early is fine and says what was done.
  6. Loads are typed and shown in the user's units and saved in kg. In lb, show the target rounded to the nearest 5 lb for barbell and dumbbell.
- Tests: logging a set moves to the next one and saves; leaving and coming back keeps every set; the timer is right after a 60-second jump of the injected clock; lb input is saved in kg.
- Done when: tests pass and the app builds with zero warnings. Add phone tests: a full workout from start to summary; lock the phone during a rest and the timer is right when you come back; close the app mid-workout and continue; next time, loads follow what you logged.

#### [x] P20 [Claude] Workouts in Apple Health, strength projection and Milestone 3 review
- Files: `project.yml` (both Health usage sentences), `Sources/Health/HealthProviding.swift`, `HealthService.swift`, `Sources/App/AppModel+Training.swift`, `NuMacroKit/Sources/NuMacroKit/Projection/StrengthProjection.swift`, `Sources/Features/Progress/`, tests.
- Steps: 1) Save finished workouts to Apple Health as traditional strength training. People who connected earlier get asked once, at the end of their next workout. 2) Strength lines for the main lift of each big pattern, using 2.4 (adherence = finished workouts / planned workouts). 3) Pass the same adherence to the weight chart. 4) Review Milestone 3 and rewrite P21 if anything changed.
- Done when: tests pass, the app builds with zero warnings, and the review notes are under Decisions in `state/progress.md`.

### Milestone 4: Food logging and adaptive targets
Every rule and name is in 2.9. If a phase and 2.9 disagree, 2.9 wins. Tests never use the network.

#### [x] P21 [Claude] Plan Milestone 4 (STOP: phone test first)
- Food data checked against the real USDA files and Open Food Facts, design in 2.9, P21b to P25 written out.

#### [x] P21b [Claude] Food data, types and search
- Files: `scripts/foods/build_foods.py`, `common_foods.csv`, `raw_foods.csv`, `NuMacroKit/Sources/NuMacroKit/Resources/foods.json`, `NuMacroKit/Sources/NuMacroKit/Nutrition/Nutrients.swift`, `Food.swift`, `FoodEntry.swift`, `Meal.swift`, `FoodCatalog.swift`, `FoodSearch.swift`, `NuMacroKit/Tests/NuMacroKitTests/FoodCatalogTests.swift`, `FoodSearchTests.swift`, `NutrientsTests.swift`, `state/plan.md`.
- Steps:
  1. Write the script from 2.9 "Build rules". It takes the two downloaded zips as arguments, prints how many foods it kept, and stops with an error on a CSV id that isn't in the data. Downloads stay outside the repo.
  2. Pick the common and raw foods. Cover every WWEIA group people eat often, and check names by searching for them.
  3. Write the types, `FoodCatalog.load() throws -> [Food]` and `FoodCatalog.problems(in:)`: unique ids; name not empty; no em-dash; calories 0 to 902; protein, carbs and fat 0 to 100 each and at most 105 together; portions not empty and over 0 g. Then `FoodSearch`.
  4. Correct 2.9 and the later phases if a detail changed.
- Tests: `problems` is empty; 5,000 or more foods; 400 to 500 common; 2 eggs (50 g each, 143 kcal per 100 g) are 143 kcal; unknown sodium stays unknown on one food and counts as 0 in a sum; `egg`, `eggs`, `chicken breast`, `rice`, `oats`, `salmon`, `tofu`, `milk`, `banana`, `coke` and `broc` each give a common food first; word order doesn't matter (`white rice`, `rice white`); the same query twice gives the same list; meal suggestions at 4:00, 11:00, 16:00, 17:00 and 22:00.
- Done when: Kit tests pass, the app still builds, and `foods.json` is under 2.5 MB.

#### [x] P21c [Claude] Save the food log and connect it to AppModel
- Files: `Sources/Store/FoodEntryRecord.swift`, `SavedFoodRecord.swift`, `AppSchema.swift`, `Sources/App/AppModel+Food.swift`, `AppModel.swift`, `PreviewData.swift` (a sample day of food), `Tests/FoodModelTests.swift`.
- Steps: build 2.9 "Storage" and every "App layer" call not marked with a later phase. `deleteAllData` also clears both models. A goal change keeps both. Check that a database saved before this phase still opens.
- Tests: an entry survives a relaunch; its numbers stay the same when the saved food changes later; totals add up; an entry logged at 23:30 stays on its day after the time zone changes; editing the amount rescales; delete then restore gives the same entry; recents show each food once with the last amount; favorites survive a relaunch; delete all data clears everything.
- Done when: app and Kit tests pass and the app builds with zero warnings.

#### [x] P22 [DeepSeek] Eat tab, quick add and food on Today
- Files: `Sources/Features/Eat/EatView.swift`, `MealSection.swift`, `QuickAddSheet.swift`, `FoodText.swift` (titles for meals, text for amounts and nutrients), `Sources/App/RootView.swift`, `Sources/Features/Today/TodayView.swift`, `TodayViewModel.swift`, `Tests/FoodTextTests.swift`, `Tests/TodayViewModelTests.swift`.
- Steps:
  1. Add the Eat tab between Train and Progress (`fork.knife` symbol).
  2. Eat: hero with calories left, a `ProgressBar` each for calories, protein, carbs and fat (eaten of target), then the four meals with their entries and a calorie sum. Arrows change the day, never past today. Call `loadFoods()` in `.task`.
  3. Primary button "Log food". Until P22b it opens quick add. Empty day: "Nothing logged yet. Start with your next meal."
  4. Quick add: calories (needed), protein, carbs, fat and a name (optional, default "Quick add"), meal pre-set with `Meal.suggested`. Accept 0 to 5,000 kcal and 0 to 500 g, with a plain error otherwise.
  5. Swipe an entry to delete, with an "Undo" row for 5 seconds that calls `restoreEntry`.
  6. Today: the Calories and Protein tiles show what is left, with the target in the caption. After the weigh-in and a finished workout, "Log food" becomes the primary button; before that it's a quiet row. Both switch to the Eat tab. Keep the rule of one primary action.
- Tests: amount text (`2 x cup, cooked`, `150 g`); "left" and "over" text; quick add limits; Today's primary action in each state.
- Done when: tests pass and the app builds with zero warnings. Add phone tests: quick add a meal and see Eat and Today change; delete and undo; yesterday's log opens.

#### [x] P22b [DeepSeek] Food search, portions, recents and favorites
- Files: `Sources/Features/Eat/AddFoodView.swift`, `AddFoodViewModel.swift`, `PortionSheet.swift`, `CustomFoodSheet.swift`, `EatView.swift`, `Sources/Features/Settings/AboutView.swift`, `Tests/AddFoodViewModelTests.swift`.
- Steps:
  1. "Log food" now opens `AddFoodView`: a search field with the keyboard open, the meal at the top (can be changed), and before typing Favorites, then Recents. Each row shows name, brand, amount and calories. Quick add is a quiet button here.
  2. Search with `searchFoods` as the user types. Loading state until `foodsAreReady`. No result: "No match for ..." with "Quick add" and "Create a food".
  3. Tapping a food opens `PortionSheet`: quantity (typing and steppers of 0.5, or 10 for g and ml) and a portion picker from `amountChoices`. Calories and macros change live. A star sets the favorite. The primary button is "Log". A recent food starts with its last amount, others with `defaultAmount`. Quantity is over 0 and at most 5,000 g in total.
  4. A + on recent and favorite rows logs the shown amount with one tap, with a haptic and "Logged".
  5. Tapping an entry on Eat opens the same sheet to change the amount or meal ("Save"). Quick add entries open the quick add form filled in.
  6. `CustomFoodSheet`: name, serving size in g, and calories, protein, carbs and fat per serving, saved per 100 g with `saveFood`, then `PortionSheet`.
  7. About: "Food data: USDA FoodData Central."
- Tests: search results follow the typed text; changing portion and quantity gives the right calories; a recent food starts with the last amount; a custom food with 30 g and 120 kcal is 400 kcal per 100 g; one tap logs once.
- Done when: tests pass and the app builds with zero warnings. Add phone tests: search, change the portion and log; log a recent with one tap; favorites stay after a relaunch; create a food and find it in search.

#### [x] P23 [DeepSeek] Barcode scanning and Open Food Facts
- Files: `NuMacroKit/Sources/NuMacroKit/Nutrition/Barcode.swift`, `OpenFoodFactsParser.swift`, `NuMacroKit/Tests/NuMacroKitTests/BarcodeTests.swift`, `OpenFoodFactsParserTests.swift`, `Sources/FoodLookup/BarcodeLookup.swift`, `OpenFoodFactsClient.swift`, `Sources/App/AppModel+Food.swift`, `AppModel.swift` (takes the lookup in its init, like `health`), `NuMacroApp.swift`, `Sources/Features/Eat/BarcodeScannerView.swift`, `AddFoodView.swift`, `CustomFoodSheet.swift`, `PortionSheet.swift`, `Sources/Features/Settings/AboutView.swift`, `project.yml` (camera sentence), `Tests/BarcodeModelTests.swift`.
- Steps:
  1. Kit: `Barcode.normalized` and `OpenFoodFactsParser.parse(_ data: Data, code: String) throws -> BarcodeResult` from 2.9 "Barcode rules". Test with small JSON texts written in the test file.
  2. `protocol BarcodeLookup: Sendable { func product(code: String) async throws -> Data }`. `OpenFoodFactsClient` uses `URLSession`. Tests use a fake.
  3. `food(barcode:)`: a saved food answers without the network. Otherwise look it up, save a found food, return the result.
  4. `BarcodeScannerView` wraps `DataScannerViewController` (ean13, ean8, upce; one item at a time). Stop scanning after the first valid code, with a haptic. Always offer "Type the number", which is the only way in when the scanner isn't supported or the camera is off.
  5. Found: `PortionSheet`. Incomplete: `CustomFoodSheet` filled in, with "Some values are missing. Check the label." Not found: "Not in the database yet" with "Create a food", which saves it under the barcode. No network: "Can't look this up offline" with "Try again" and "Quick add".
  6. `PortionSheet`: when `allergens` shares something with the profile, one line "Contains milk" (the names). Nothing about foods without allergen data.
  7. Camera sentence in `project.yml`: "NuMacro uses the camera to scan food barcodes and body-scan reports. Pictures stay on your phone." About: "Packaged food data: Open Food Facts, under the Open Database License", linking to openfoodfacts.org. Also one line that a scan sends the barcode number there.
- Tests: the UPC-E example in 2.9; a wrong check digit is refused; `012000161155` becomes `0012000161155`; 0.0428 g sodium is 42.8 mg; only kJ given is converted; numbers as text work; all zeros is a real food; a missing protein value is incomplete; status 0 is not found; a second scan of the same code doesn't call the lookup.
- Done when: tests pass and the app builds with zero warnings. Add phone tests: scan a product and log it; scan it again in Airplane Mode; deny the camera and type the number.

#### [x] P24 [Claude] Adaptive expenditure, food adherence and check-in data
- Files: `NuMacroKit/Sources/NuMacroKit/Nutrition/Intake.swift`, `NuMacroKit/Sources/NuMacroKit/Energy/ExpenditureEstimator.swift`, `WeeklyCheck.swift`, `WeeklyAdjuster.swift`, `WeeklyCheckIn.swift`, `Sources/App/AppModel.swift`, `AppModel+Food.swift`, `Sources/Features/Progress/` (weight chart adherence only), `Sources/Features/Today/TodayViewModel.swift` (notes for the two new reasons), `Sources/Features/Settings/HowItWorksView.swift`, tests.
- Steps:
  1. `Intake` and `ExpenditureEstimator` from 2.9. `WeeklyCheck.run` takes `intake: [DayIntake] = []` in place of `adherentDaysLast7` and picks the estimator or the weight-only check.
  2. `AppModel.runWeeklyCheck` passes `intakeDays`. The weight chart uses `planAdherence(on:)`, strength keeps `trainingAdherence(on:)`.
  3. `WeeklyCheckIn`: `weekNumber`, `workoutsDone`, `workoutsPlanned`, `daysLogged`, `daysNearCalories`, `daysProteinMet`, `kgPerWeek: Double?`, `reason`, `caloriesBefore`, `caloriesNow`. It covers the 7 full days before the newest saved weekly check. `weeklyCheckIn(on:)` is nil once seen, when the check is over 7 days old, or with no check yet. The seen mark is in `UserDefaults` and is removed by delete all data and by a goal change.
- Tests: the three exact examples in 2.9; 9 logged days fall back to the weight-only check; a 500 kcal day is left out; two weeks in a row move toward the truth and stop; calories never go under the floor or over a doctor cap; without food logs every existing weekly check test still passes unchanged.
- Done when: app and Kit tests pass and the app builds with zero warnings.

#### [x] P24b [Claude] Describe your meal
- Files: `Sources/Intelligence/MealDescriber.swift`, `NuMacroKit/Sources/NuMacroKit/Nutrition/DescribedMeal.swift`, `Sources/App/AppModel+Food.swift`, `AppModel.swift`, `Sources/Features/Eat/DescribeMealSheet.swift`, `AddFoodView.swift`, tests.
- Steps:
  1. `MealDescriber` sits behind a protocol, so tests use a fake. It uses Apple Foundation Models with a `@Generable` list of items: `food`, `quantity`, `unit`. The model only splits the text. It never gives calories.
  2. Kit: `DescribedMeal.match(_:in:)` finds each item with `FoodSearch`. Unit to amount: g, oz and ml directly; else a portion whose label contains the unit; else quantity x `defaultAmount`. An item without a match stays in the list for the user to search.
  3. Sheet: text field with dictation, then the matches with amount and calories. Each can be changed, replaced or removed. The primary button is "Log 3 foods". Nothing is logged before that.
  4. When the model isn't available (`canDescribeMeals` is false), the entry point isn't shown. When it fails or refuses: "Couldn't read that. Try search instead."
- Tests: "two eggs and toast" as fake items gives 2 eggs and 1 bread; 200 g chicken breast is 200 g; unknown items stay unmatched; a model error shows the fallback.
- Done when: tests pass and the app builds with zero warnings. Add phone tests: describe a meal, fix one item and log it; on a phone without Apple Intelligence the option is missing.

#### [x] P25 [DeepSeek] Weekly check-in screen
- Files: `Sources/Features/CheckIn/WeeklyCheckInView.swift`, `WeeklyCheckInText.swift`, `Sources/Features/Today/TodayView.swift`, `Sources/Features/Progress/ProgressTab.swift`, `Tests/WeeklyCheckInTextTests.swift`.
- Steps:
  1. When `weeklyCheckIn(on:)` isn't nil, Today shows a quiet card "Your week is ready" that opens the check-in. It never takes the primary slot.
  2. The check-in: title "Week X", what was done (workouts, days near calories, protein days, weight change in the user's units), then calories before and after, and one sentence on why, from `reason`. Leave out a row without data instead of showing 0. The primary button "Continue" calls `markCheckInSeen()`.
  3. Text follows `context/05-coaching-voice.md`. `onTrack` means the calorie estimate fits the results, so don't say the weight is on track. With fewer than 5 logged days: "Log food on 5 or more days and your calories adapt to what you really eat." No missed-day counts.
  4. Progress: a row with the newest calorie change and its reason.
- Tests: one sentence for every `AdjusterReason`; rows without data are left out; no em-dash and no "missed" in any text.
- Done when: tests pass and the app builds with zero warnings. Add phone tests: after a full week the card shows, opens, and is gone after Continue.

### Milestone 5: Meal ideas, groceries and tips
Every rule and name is in 2.10. If a phase and 2.10 disagree, 2.10 wins.

#### [x] P26 [Claude] (STOP: phone test first) Review Milestone 4 and plan Milestone 5
- Review fixes, the portion solver and meal planner with tests, 16 sample recipes, and Kal's three requests placed: exercise cards in P26b, branded and shared foods in Milestone 6b.

#### [x] P26b [DeepSeek] Exercise cards with image placeholders
- Files: `Sources/Features/Train/ExerciseCard.swift`, `ExerciseImage.swift`, `TrainView.swift`, `WorkoutDayCard.swift`, `WorkoutView.swift`, `Sources/Resources/ExerciseImages.xcassets/Contents.json` (an empty catalog), `Tests/ExerciseImageTests.swift`.
- Steps:
  1. `ExerciseImage(exerciseID:kind:)`, kind `icon`, `start` or `end`. The image name is `<id>-icon`, `<id>-start` or `<id>-end`. Use `UIImage(named:)`; when it's nil show a neutral placeholder: a `Theme.track` rounded rectangle with the `figure.strengthtraining.traditional` symbol in `Theme.textSecondary`. Images Kal adds later show up with no code change. Do not make, draw, generate or download any figure images.
  2. `ExerciseCard(exerciseID:)`, a sheet: name, main muscle and load type (`primary.title`, `loadType.title`), start and end images side by side with the labels "Start" and "End", then `cue`. The one primary button is "Done". A quiet "Swap exercise" button shows only where a swap action is passed in.
  3. Train: every exercise row starts with its icon (44 pt). Tapping the row opens the card, also in the "Up next" days. The swap button at the end of the row stays its own button and opens `SwapExerciseSheet` as now. Both need their own accessibility label and a tap area of at least 44 pt.
  4. `WorkoutView`: tapping the exercise name or a small icon next to it opens the card without a swap button. The set rows, rest timer and menu don't change.
- Tests: the three image names; a missing image gives the placeholder; every id in the catalog gives valid names (letters, digits and hyphens).
- Done when: tests pass and the app builds with zero warnings. Add phone tests: tap an exercise on Train and during a workout and see its card; swapping still works.

#### [x] P27 [DeepSeek] Fill the recipe catalog
- Files: `NuMacroKit/Sources/NuMacroKit/Resources/recipes.json`, `NuMacroKit/Tests/NuMacroKitTests/RecipeCatalogTests.swift`, `MealPlannerTests.swift`.
- Steps:
  1. Grow to 70 to 90 recipes: at least 16 breakfasts, 28 lunches, 28 dinners and 16 snacks (one recipe can count for several meals). Keep the 16 samples and the one-object-per-line layout, sorted by id.
  2. Simple food people know: 5 ingredients or fewer (salt, pepper, dried spices, lemon juice and water go in the steps and don't count), 35 minutes or less, normal supermarket items. Mix cuisines. Steps are short, have no amounts, and say how to tell that meat, fish and eggs are cooked through.
  3. Pick `foodID`s by searching `foods.json`. Use raw and dry foods where they exist. Never guess an id or a nutrition value. If a food isn't there, use another ingredient.
  4. Set `allergens` with the rule in 2.10: when a normal version often contains it, list it. Use no alcohol. Parmesan and similar hard cheeses can contain animal rennet, so use them only in recipes with meat or fish. No catfish, shark or swordfish.
  5. Every recipe that fits a meal by name should also fit it by protein: at least 25 g for a meal and 7 g for a snack, at the recipe's own amounts.
- Tests: `problems` is empty; `coverageProblems` is empty; the counts in step 1; the protein rule in step 5; the planner test "every day adds up" also for a vegan (2,000 kcal, 130 g), a vegetarian, a pescatarian and a dairy-free and gluten-free profile, all for 4 weeks.
- Done when: Kit tests pass.

#### [x] P27b [Claude] Save the meal plan and connect it to AppModel
- Files: `NuMacroKit/Sources/NuMacroKit/Nutrition/MealWeek.swift`, `Sources/Store/MealPlanRecord.swift`, `GroceryCheckRecord.swift`, `AppSchema.swift`, `Sources/App/AppModel+MealPlan.swift`, `AppModel.swift`, `PreviewData.swift`, `Tests/MealPlanModelTests.swift`.
- Steps: build 2.10 "Storage" and every "App layer" call not marked P28. The plan for a week is made when it's first read and the planner is ready. Read recipes from a second task next to the foods, without loading `foods.json` twice. Check that a database saved before this phase still opens.
- Tests: the plan is the same after a relaunch; a swap stays and changes only that meal; logging a planned meal gives one entry with its calories and `isLogged` turns true, and false again after deleting it; calories changed by 100 keep the recipes and change the portions from today on, not yesterday's; a change of 20 does nothing; a new allergy replaces only the meals that contain it; delete all data clears everything.
- Done when: app and Kit tests pass and the app builds with zero warnings.

#### [x] P27c [DeepSeek] Eat > Plan screen with swaps
- Files: `Sources/Features/Eat/EatView.swift`, `PlanView.swift`, `PlannedMealCard.swift`, `RecipeSheet.swift`, `MealSwapSheet.swift`, `PlanText.swift`, `Tests/PlanTextTests.swift`.
- Steps:
  1. Eat gets a segmented control under the hero: Log and Plan. Log stays as it is and opens first.
  2. Plan shows one day with the same day arrows, from today to the last day of this week. Four cards in meal order: meal, recipe name, calories, protein, minutes. A logged meal shows a checkmark and "Logged".
  3. One primary button: "Log breakfast" (or the next meal today that isn't logged). On later days there is no primary button. Each card also has a quiet "Swap".
  4. Tapping a card opens `RecipeSheet`: amounts per ingredient, then the numbered steps. Amounts use `unit` when there is one ("3 eggs", halves allowed: "0.5 avocado"), else g, or oz with one decimal in lb units. When the profile has allergens, one line: "Check labels for your allergies." For halal or kosher with meat: "Choose halal-certified meat." or the same with kosher.
  5. `MealSwapSheet`: up to 5 choices with calories and protein, one tap swaps and closes.
  6. States: loading until `mealPlannerIsReady`; a meal without a recipe shows "No meal idea fits your diet and allergies yet."; saving errors in plain text.
- Tests: amount text for g, oz, units and halves; which meal the primary button logs; no em-dash.
- Done when: tests pass and the app builds with zero warnings. Add phone tests: open Plan, log breakfast and see it on Log and Today; swap a dinner and reopen the app; a saved allergy never shows in the plan.

#### [x] P28 [DeepSeek] Grocery list and prep plan
- Files: `NuMacroKit/Sources/NuMacroKit/Nutrition/GroceryList.swift`, `PrepPlan.swift`, `NuMacroKit/Tests/NuMacroKitTests/GroceryListTests.swift`, `PrepPlanTests.swift`, `Sources/App/AppModel+MealPlan.swift`, `Sources/Features/Eat/GroceryView.swift`, `PrepPlanView.swift`, `PlanView.swift`, `PlanText.swift`, `Tests/MealPlanModelTests.swift`.
- Steps:
  1. Build `GroceryList` and `PrepPlan` in the Kit from the rules in 2.10, then the three calls marked P28.
  2. Plan gets two quiet rows: "Grocery list" and "Cook ahead".
  3. Grocery list: from today to the end of the week, or tomorrow's week when today is its last day. Groups by aisle. Tapping an item ticks it, with a light haptic; ticked items stay in place, dimmed. A progress line "8 of 21". A share button sends the list as plain text. Done state: "Everything is ticked."
  4. Cook ahead: each batch with the cook day, the days it covers and the total amounts. None: "Nothing to cook ahead this week."
- Tests: 2 days x 125 g beans with a 250 g can is "1 can", and 275 g is 2 cans; 8.5 eggs is 9; 430 g chicken is 450 g, or 1 lb; 1,230 g is "1.3 kg"; staples have no amount; a logged meal leaves the list; a tick stays after a relaunch; a recipe on days 1, 3 and 5 that keeps 3 days is one batch for days 1 and 3, and day 5 isn't listed.
- Done when: tests pass and the app builds with zero warnings. Add phone tests: tick items and reopen the app; share the list to Notes or Messages.

#### [x] P29 [DeepSeek] Tips
- Files: `NuMacroKit/Sources/NuMacroKit/Nutrition/Tips.swift`, `NuMacroKit/Tests/NuMacroKitTests/TipsTests.swift`, `Sources/App/AppModel+MealPlan.swift` (`tip(on:)`; first-shown days in `UserDefaults` under `tipDates`, removed by delete all data), `Sources/Features/Today/TipText.swift`, `TodayView.swift`, `Tests/TipTextTests.swift`.
- Steps:
  1. Build `Tips` from the table in 2.10.
  2. Today shows the tip as a quiet card under the coach note: one or two sentences. No button, never the accent color, and not on a day the weekly check-in card shows.
- Tests: each rule alone, just above and just below its limit; the order when two fit; a tip stays all day, then not for 7 days; unknown fiber gives no fiber tip; a vegan never reads about yogurt; no em-dash, "missed", "bad" or "should" in any text.
- Done when: tests pass and the app builds with zero warnings. Add a phone test: after 5 logged days low on protein, Today shows the protein tip with a food you eat.

### Milestone 6: Scans, documents and doctor guidance
- [x] P30 [Claude] Document import planned: design is in 2.12 and 2.13; P30b to P31 below are explicit.

#### [x] P30b [DeepSeek] Scan values, parser and validator (Kit)
- Files: `NuMacroKit/Sources/NuMacroKit/Import/BodyScan.swift`, `ScanParser.swift`, `ScanValidator.swift`, `NuMacroKit/Tests/NuMacroKitTests/ScanParserTests.swift`, `ScanValidatorTests.swift`.
- Steps:
  1. `BodyScan`, `ScanKind`, `ScanField` and `ScanDraft` (the same fields as editable optionals plus `workedOut: Set<ScanField>` and `flags`) exactly as in 2.12. Foundation only.
  2. `ScanParser.parse(lines: [String], modelFields: ScanModelFields?) -> ScanDraft`. Label matching first, model strings second, and drop any model string not found in the text with spaces removed. Read kg, lb, g and %, decimal commas, and dates like `2026-12-01`, `01/12/2026` and `1 Dec 2026` (a day over 12 first means day first; otherwise month first). `ScanModelFields` is a plain struct of optional strings, so the Kit doesn't import FoundationModels.
  3. `ScanValidator.check(_ draft:) -> ScanDraft`: ranges, the add-up check and the worked-out body fat from 2.12.
- Tests: `Body fat 18.4 %`, `PBF 22.1`, `Lean Body Mass 61.2 kg`, `Soft Lean Mass` isn't taken as lean mass; 135.0 lb becomes 61.2 kg; `18,4 %` reads 18.4; 5 % passes and 70 % is dropped; weight 80, lean 60, fat 20 passes and weight 80, lean 60, fat 30 is flagged; body fat worked out from 16 kg / 80 kg is 20 and marked worked out; a model value not in the text is dropped; with `modelFields` nil the parser still reads a clean DEXA and a clean InBody sample (put both as strings in the test file, made up, no real person's data); empty text gives an empty draft with no crash; 3 date formats.
- Done when: Kit tests pass, build has zero warnings. No phone test.

#### [x] P30c [DeepSeek] Reading documents, storage and recalibration (app layer)
- Files: `Sources/Scanning/DocumentTextReader.swift`, `Sources/Intelligence/ScanExtractor.swift`, `Sources/Store/ScanRecord.swift`, `AppSchema.swift`, `Sources/App/AppModel+Scans.swift`, `AppModel.swift` (init takes `scanReader` and `scanExtractor`; delete all data removes scans), `Tests/FakeScan.swift`, `Tests/ScanModelTests.swift`.
- Steps:
  1. `DocumentTextReading` protocol and `DocumentTextReader` as in 2.12 step 1; `ScanExtracting` protocol and `ScanExtractor` as in 2.12 step 2 (copy `MealDescriber`'s shape, instructions say: copy numbers and units exactly as written, never convert, never guess, leave empty when absent).
  2. `ScanRecord` and the schema entry. Old stores open unchanged.
  3. The `AppModel` calls in the 2.12 table, with the recalibration rules: newest scan by report date wins, no future dates, the goal stays the same so the plan doesn't restart, scan BMR never used, weight logged only when asked, deleting the newest scan falls back as written.
- Tests (with fakes): saving a scan with 18 % sets `bodyFatPercent` 18 and `.bodyScan`, and targets use Katch-McArdle (calories differ from before); an older scan saved later doesn't change the profile; a future-dated scan doesn't; the plan's `startDate` doesn't change; weight is logged only when asked; deleting the newest scan goes back to the older one; deleting the only scan keeps the number and sets `.selfEstimate`; the model throwing still gives a draft from the parser; delete all data removes scans; reading with no text gives an empty draft.
- Done when: tests pass, build has zero warnings. No phone test yet.

#### [x] P30d [DeepSeek] Import screens
- Files: `Sources/Features/Scans/ScanListView.swift`, `AddScanView.swift`, `ConfirmScanView.swift`, `ScanText.swift`, `DocumentCameraView.swift`, `Sources/Features/Progress/ProgressTab.swift` (Body scans card), `Sources/Features/Settings/EditAnswersView.swift` (quiet row), `Tests/ScanTextTests.swift`.
- Steps: build the screens as in 2.12 "Screens" and "Progress card", using the design system and `context/04-design.md`. `ConfirmScanView` has one editable row per field in the user's units, "From your report" or "Worked out", the flags line when numbers don't add up, the "Also log this weight" toggle (off), and "Save scan" off until valid. Camera permission denied or no document camera: hide that row. No model: still works by typing.
- Tests: `ScanText` words for each flag; weight rows show lb for imperial users; no em-dash, "error", "invalid", "failed" in any text.
- Done when: tests pass and the app builds with zero warnings. Add phone tests to `state/phone-tests.md`: import a PDF report and a photo of one; check the confirm screen values against the paper; edit a wrong value; save, then see Body scans on Progress and a changed calorie target on Today; delete the scan; use it in Airplane Mode; type the numbers by hand.

#### [x] P31 [DeepSeek] Doctor limits: audit, sodium in the meal plan
- Files: `NuMacroKit/Sources/NuMacroKit/Nutrition/MealPlanner.swift`, `NuMacroKit/Tests/NuMacroKitTests/DoctorLimitsTests.swift`, `Sources/Features/Eat/RecipeSheet.swift`, `PortionSheet.swift`, `PlanText.swift`, `Tests/DoctorLimitTextTests.swift`.
- Steps: build 2.13. Do not add fields to `DoctorLimits`.
- Tests: each limit changes the output it names; a calorie cap beats every goal and pace; with a 1,500 mg limit a week's days total at or under it when a combination exists, and recipes aren't changed otherwise; with no limit the plan is byte-identical to before; the sodium line shows at over 40% only.
- Done when: tests pass, build has zero warnings. Add a phone test: set a sodium limit in Settings, open Plan and a food's portion sheet, and see the sodium line.

### Milestone 6b: More foods and shared foods
Rules and Kal's decisions are in 2.11. His open choices are in `state/feedback.md`.

- [x] P31b [Claude] Planning done. Design is in 2.11, phases below. Phase numbers P31d and P31e changed: shared foods are now P31f and P31g.

#### [x] P31c [DeepSeek] Branded foods file and build script
- Files: `scripts/foods/build_branded.py`, `NuMacroKit/Sources/NuMacroKit/Resources/branded.json`, `scripts/foods/README.md` (3 lines on how to run it).
- Steps: write the script as in 2.11 "Branded file rules". Download is already a manual step: `mkdir /tmp/fdc_branded2 && cd /tmp/fdc_branded2 && curl -O https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_branded_food_csv_2024-10-31.zip && unzip -q *.zip -x '*food_update_log_entry.csv' '*food_attribute.csv'`, then run `python3 -I scripts/foods/build_branded.py /tmp/fdc_branded2/FoodData_Central_branded_food_csv_2024-10-31 NuMacroKit/Sources/NuMacroKit/Resources/branded.json` from the repo root. If a download is not possible, write the problem to `state/feedback.md` and stop. Do not put the zip or CSVs in the repo.
- Done when: running it twice gives byte-identical files; the file is at most 12 MB and has at most 100,000 rows; every row has 14 items; no kcal over 900; the script prints the counts after each rule. Commit the file only if it is at most 12 MB. Run `cd NuMacroKit && swift build` to make sure the resource still bundles.

#### [x] P31d [DeepSeek] Branded loading, search and sources (Kit)
- Files: `NuMacroKit/Sources/NuMacroKit/Nutrition/BrandedCatalog.swift`, `BrandedSearch.swift`, `FoodSource.swift`, `Food.swift` (add `source`, `displaySource`), `NuMacroKit/Tests/NuMacroKitTests/BrandedTests.swift`.
- Steps: build 2.11 "Branded types" and "Where a food comes from". Barcode foods from Open Food Facts get `source = .community(confirmations: 1)` when parsed (`OpenFoodFactsParser`), custom foods `.yours`, bundled USDA foods `.verified` through `displaySource` when `source` is nil and the id starts with `usda:`. Old saved foods with no `source` still decode.
- Tests: all checks in 2.11 targets on the real `branded.json` (load and index under 1.5 s, a search under 25 ms averaged over 20 queries, file at most 12 MB; memory is checked with `ProcessInfo` resident size before and after and must grow under 80 MB); a barcode in the file is found by `food(barcode:)` with and without leading zeros; "cheerios" finds a General Mills product first; a query of 2 letters returns nothing; a bad row is skipped; `Food` decodes old JSON with no `source`; the ordering rule in 2.11 on a small fake list.
- Done when: Kit tests pass and the Kit builds with zero warnings.

#### [x] P31e [DeepSeek] Branded foods in the app, with sources on screen
- Files: `Sources/App/AppModel+Food.swift`, `AppModel.swift` (only if a stored property is needed), `Sources/Features/Eat/FoodText.swift`, `AddFoodView.swift`, `PortionSheet.swift`, `Sources/Features/Settings/AboutView.swift` (credit line), `Tests/BrandedAppTests.swift`.
- Steps: `loadFoods()` also loads the branded rows off the main thread; `searchFoods` follows the order and limits in 2.11; `food(barcode:)` checks saved foods, then `BrandedSearch.food(barcode:)`, then online as before (a found branded food is returned without saving it unless the user logs it, then it is saved like a scanned food). Every food row and the portion sheet show the source line from 2.11, with `FoodText` words kept in one place and tested. About credits the USDA FoodData Central and Open Food Facts (ODbL). No scary words, no colors beyond the secondary text color.
- Tests: search order with a fake branded list; a barcode in the branded file answers with no network call (`FakeBarcodeLookup` counts calls and must be 0); source words for each case; no em-dash and none of "error", "invalid", "failed", "unsafe", "warning" in the source words.
- Done when: tests pass, build has zero warnings, and `state/phone-tests.md` has: search "cheerios" and "chobani" and see branded results with the USDA source; scan a boxed product in Airplane Mode and see it found; search "chicken breast" and see the bundled food first; open the app size in Settings > General > iPhone Storage and write it down.

#### [x] P31f [DeepSeek] Shared foods with CloudKit (Kit and app layer, no screens)
- Files: `NuMacroKit/Sources/NuMacroKit/Nutrition/SharedFood.swift` (types, content hash, vote rules, `SharedFoodStore` protocol), `Sources/Scanning/CloudKitFoodStore.swift`, `Sources/App/AppModel+SharedFoods.swift`, `project.yml` (iCloud and CloudKit entitlement, then `xcodegen generate`), `Sources/Resources/terms-of-use.md` and `legal/terms-of-use.md` (new shared foods section, bump the version to 1.1 and keep both files identical), `legal/privacy-draft.md` (create it if missing), `Tests/SharedFoodTests.swift`, `NuMacroKit/Tests/NuMacroKitTests/SharedFoodTests.swift`.
- Steps: build 2.11 "Shared foods with CloudKit". The Kit holds the record types, `contentHash`, the vote counts (`confirmations`, `isHidden` at 3 report votes, picking the best of several versions) and a `SharedFoodStore` protocol with `lookup(barcode:)`, `share(_:)` and `vote(_:kind:)`. `CloudKitFoodStore` is the only file that imports CloudKit. `AppModel` takes `sharedStore` in its init (default `CloudKitFoodStore`, tests pass `FakeSharedFoodStore`). The opt-in is saved in `UserDefaults` as `sharedFoodsOptIn` (off by default) and cleared by delete all data. Sending happens only with the opt-in on and only the fields listed. The terms version change must make existing users agree again only if the existing agreement flow already supports that; if it doesn't, leave the version bump out and write a line in `state/feedback.md`.
- Tests: the contentHash is the same for the same numbers and different for others; a food with no barcode is never shared; nothing is sent with the opt-in off (the fake counts calls, must be 0); a food shared with 3 report votes is hidden; confirm and report count once per phone; two versions pick the most confirmed; offline and timeout make logging still work; the sent fields are exactly the list in 2.11 (check the encoded keys).
- Done when: tests pass, build has zero warnings. Add to `state/phone-tests.md`, as a Kal task before the phone test: in the CloudKit dashboard create container `iCloud.<bundle id>`, record types `SharedFood` and `SharedFoodVote` with the fields in 2.11, `barcode` and `foodRecordName` queryable, public read and create for all signed-in users, then deploy the schema to Production.

#### [x] P31g [DeepSeek] Screens for shared foods
- Files: `Sources/Features/Settings/PrivacyView.swift` (new, opened from Settings), `Sources/Features/Eat/SharedFoodSheet.swift`, `AddFoodView.swift`, `CustomFoodSheet.swift`, `PortionSheet.swift`, `Sources/Features/Eat/SharedFoodText.swift`, `Tests/SharedFoodTextTests.swift`.
- Steps: build the screens in 2.11: the Privacy screen with the switch and the plain explanation (what is sent, that it's public, that turning it off keeps past shares); the one-time opt-in question when a food with a barcode is saved; the "Share this food" switch on the custom food form; the community confirm screen with Log, "This matches the label", Fix numbers and Report; the source line on the portion sheet for community foods with the confirmation count. Follow `context/04-design.md`, `context/05-coaching-voice.md`.
- Tests: all words in `SharedFoodText` (no em-dash, none of "error", "invalid", "failed", "unsafe", "warning"; counts say "1 person" and "N people"); the opt-in question appears once.
- Done when: tests pass, build has zero warnings. Add phone tests: with the opt-in off, a scan of an unknown product only uses Open Food Facts; turn it on, save a custom food with a barcode and share it; delete the app, reinstall, scan the same barcode and see it as Community; confirm it; report it from 3 devices or accounts (or ask Kal to edit `hidden` by hand) and see it disappear; Airplane Mode logging still works.

### Milestone 7: Events, learning, reminders and launch prep
- [x] P32 [Claude] Plan Milestone 7, expand P33 to P37. Design in 2.14.

#### [x] P33 [DeepSeek] Event goals with countdown
- Files: `NuMacroKit/Sources/NuMacroKit/Events/EventPlan.swift`, `Profile/UserProfile.swift` (add optional `eventName`, old saves decode), `Projection/ThreePathProjection.swift` (only if the event marker needs a point), `Sources/Features/Onboarding/GoalStep.swift`, `OnboardingDraft.swift`, `Sources/Features/Today/TodayView.swift`, `TodayViewModel.swift`, `Sources/Features/Progress/ThreePathChart.swift`, `Sources/Features/Settings/EditAnswersView.swift`, `Sources/Features/Today/EventText.swift`, tests `NuMacroKit/Tests/NuMacroKitTests/EventPlanTests.swift`, `Tests/EventTextTests.swift`, `Tests/OnboardingDraftEditTests.swift`.
- Steps: build 2.14 "Event goals". `EventPlan.make` and its status as written. Goal step: optional "Add an event date" row (name, date 14 to 365 days ahead; the draft rejects other dates with a plain line). Today countdown row under the hero when an event is set and not passed; after the date the goal-reached style card from P14 with Maintain, new goal, or keep going. Chart draws a small marker with the event name on its last week. `needsMoreTime` shows a quiet card on Summary and Today with the reachable weight, and three buttons: move the date, change the goal weight, keep the plan. Editing only the event does not restart the plan (`applying(to:)` keeps `startDate`).
- Tests: days left on a table of dates (same day, 14, 365, leap day, across a time change); a date too close or too far is rejected; `onTime` when the pace allows, `needsMoreTime` with the right reachable weight when it doesn't; the used pace never beats the 2.3 limits or a doctor cap; no goal weight gives `noWeightGoal`; old profile JSON with no `eventName` decodes; changing only the event keeps `startDate` and the adjustments; event text has no em-dash and none of "error", "invalid", "failed", "unsafe", "warning", "hurry".
- Done when: Kit tests pass, app tests pass, build has zero warnings. Add phone tests: set an event 45 days out and see the countdown; pick a date too soon for the goal weight and see the reachable weight and three choices; change only the event name and see Day X unchanged.

#### [x] P34 [DeepSeek] Learn tab: lessons, skill checks, coach mode
- Files: `NuMacroKit/Sources/NuMacroKit/Learning/` (`Lesson.swift`, `SkillCheck.swift`, `LearningProgress.swift`, `CoachMode.swift`), `Sources/Resources/lessons.json`, `Sources/App/AppModel+Learning.swift`, `Sources/Features/Learn/` (`LearnView`, `LessonView`, `SkillCheckView`, `LearnText`), `Sources/Features/Today/TodayView.swift` (quiet Learn row and weekly lesson card), `Sources/Features/Eat/EatView.swift` and `Sources/Features/Eat/FoodText.swift` (only for Shared and Independent wording), `Sources/Features/Settings/SettingsView.swift` (coach mode row), tests `NuMacroKit/Tests/NuMacroKitTests/LearningTests.swift`, `Tests/LearningAppTests.swift`.
- Steps: build 2.14 "Learn". Write all 12 lessons and their checks in `lessons.json` in the coaching voice (150 words or less each, plain words, user numbers inserted through tokens like `{protein}` that `LearnText` fills). Progress (lessons read, answers given) is saved as a `LearningRecord` SwiftData model; coach mode in `UserDefaults` `coachMode`, both cleared by delete all data. `CoachModeAdvisor.suggestion(progress:current:)` follows the rule in 2.14 and the app shows a quiet "Ready for Shared mode?" row the user can accept or ignore. Levels only change wording and what is shown first, never targets or limits.
- Tests: all 12 lessons load, each at most 150 words, each check has 3 options and exactly one right answer and a reason; no em-dash and none of the banned words in any lesson; the advisor suggests only after 6 read and 80% of the last 10 right, never skips a level, never suggests going down; coach mode and progress are cleared by delete all data; the weekly card shows at most once a week; tokens are all replaced.
- Done when: tests pass, build has zero warnings. Add phone tests: open Learn from Today, read a lesson, answer a check wrong and see the reason with no harsh words; read 6 lessons and see the offer; accept Shared mode and see ranges on Eat; switch back to Guided.

#### [x] P35 [DeepSeek] Reminders and 3 / 10 / 30-day nudges
- Files: `NuMacroKit/Sources/NuMacroKit/Reminders/NudgePlan.swift`, `Sources/Notifications/ReminderScheduler.swift`, `Sources/Notifications/ReminderText.swift`, `Sources/App/AppModel+Reminders.swift`, `Sources/App/NuMacroApp.swift` (scene phase hook only), `Sources/Features/Settings/RemindersView.swift`, `Sources/Features/Settings/SettingsView.swift` (Reminders row), tests `NuMacroKit/Tests/NuMacroKitTests/NudgePlanTests.swift`, `Tests/ReminderTests.swift`.
- Steps: build 2.14 "Reminders". `NudgePlan.dates(lastOpen:userReminders:now:calendar:)` returns the nudge dates at 3, 10 and 30 days after the last open at 10:00 local, moved off any day that already has one of the user's reminders (to the next day at 10:00), and never more than one nudge a day. `ReminderScheduler` is a protocol (`schedule`, `cancel`, `permission`) with a real `UNUserNotificationCenter` version and a fake for tests. Settings > Reminders: weigh-in, workout days (only the plan's days), breakfast, lunch, dinner; each off by default with a time picker; permission is asked only when the first one is switched on, and a denied permission shows a plain line with an Open Settings button. Going to the background cancels and re-sets the nudges; opening cancels them. Delete all data cancels everything.
- Tests: nudge dates for a table of last-open dates (including a time change and month end); a day with a user reminder moves the nudge; after 30 days nothing more is scheduled; opening cancels all nudges (fake counts); no permission asked until a reminder is switched on; texts have no em-dash and none of "miss", "streak", "don't give up", "hurry", "last chance"; at most one nudge a day.
- Done when: tests pass, build has zero warnings. Add phone tests: switch on a weigh-in reminder 2 minutes ahead and see it arrive; deny permission and see the plain line; with the debug build set the nudge delays to 1, 2 and 3 minutes (a debug-only constant) and see three nudges, then none; open the app and see pending nudges cleared.

#### [x] P36 [DeepSeek] Hero photos per screen and CREDITS.md
- Files: `Sources/DesignSystem/HeroHeader.swift`, `Sources/DesignSystem/HeroImage.swift` (new), `Sources/Resources/HeroPhotos.xcassets` (empty catalog), `Sources/Resources/Photos/CREDITS.md`, `Sources/Features/Today/TodayView.swift`, `Sources/Features/Train/TrainView.swift`, `Sources/Features/Eat/EatView.swift`, `Sources/Features/Progress/ProgressTab.swift`, `Tests/HeroImageTests.swift`.
- Steps: build 2.14 "Photos". `HeroImage.name(for:)` maps a screen or workout type to `hero-<name>`; the hero shows the photo with the dark overlay when the asset exists and the existing gradient when it doesn't. Today and Train use the workout-type photo of the next workout, rest day when none. `CREDITS.md` has a table with one row per name (empty source, photographer and license) and a note that Kal fills it in when adding a picture. Never download or generate pictures.
- Tests: every screen and workout type maps to a unique valid name; all names appear in `CREDITS.md`; a missing asset gives the fallback, not a crash.
- Done when: tests pass, build has zero warnings. Add a Kal task to `state/phone-tests.md`: add licensed pictures to `HeroPhotos.xcassets` under the listed names and fill `CREDITS.md`; check each hero in light and dark with the headline readable.

#### [x] P37 [DeepSeek] Polish: empty, loading and error states, accessibility, copy review
- Files: only the screens named in the checklist as needed (`Sources/Features/**`, `Sources/DesignSystem/**`), `state/polish-checklist.md` (new, one line per screen and check, ticked as done), `Tests/CopyTests.swift`.
- Steps: build the checklist from 2.14 "Polish" for every screen (Onboarding steps, Today, Train, workout logger, Eat Log and Plan, Grocery, Cook ahead, Progress, Scans, Learn, Settings and its sub screens). Fix each item in place: empty states say what to do next in one line; loading states use a spinner with a plain word; errors say what happened and what to try, with no scary words; every icon-only button, chart and tile has an accessibility label (charts also a short value summary); no text clips at the largest Dynamic Type; animations respect Reduce Motion; tap targets 44 pt. `CopyTests` scans all string files (`*Text.swift`, `lessons.json`, `ReminderText`) for em-dash and the banned words. Anything too big goes to "Later" in this plan, not into this phase.
- Tests: `CopyTests` as above; the existing tests still pass.
- Done when: the checklist is fully ticked or the leftovers are in "Later", tests pass, build has zero warnings. Add phone tests: set text size to the largest accessibility size and open every tab; turn on VoiceOver and swipe through Today; turn on Reduce Motion.

- [x] P38 [Claude] Privacy manifest, App Store privacy labels, privacy policy, TestFlight readiness review.

---

### Milestone 8: Exercise art and muscle map (design in 2.15, guide in `context/07-exercise-art.md`)
Order (Kal, 2026-12-18): image generation runs unattended until P56, the first phone test; the women's images (P57 to P59) run right after the men's app phases, before that stop. **Part A** makes the men's pictures for every exercise and the "Muscles worked" maps, and puts them in the app. **Part B** then adds the women's version. Every render, check and sheet in Part A uses `--sex male` only.

- [x] P39 [Claude] Figure, pose engine, checker and 3 sample poses (done in a chat session, 2026-12-18).

#### Part A: men

#### [x] P40 [DeepSeek] Mac setup and first men's renders
- Files: `tools/exercise-figure/contact.py` (new), `tools/exercise-figure/poses/push-up.json`, `tools/exercise-figure/review/batch-00.jpg`, `state/progress.md`.
- Steps: 1) If `/Applications/Blender.app` is missing, run `brew install --cask blender`. 2) `tools/exercise-figure/fig.sh setup`, then `fig.sh build` (builds both figures; both must end without errors). 3) `fig.sh check --sex male --batch 0`. The push-up fingers go about 2 cm below the floor: raise both hands' `at` z (try 0.055) until all 3 print OK. 4) Write `contact.py`: `python3 contact.py --batch N --sex male|female|both` reads `batches.json`; each exercise is one cell with its start and end images (both rows when `both`) on white, 240 px each, the id written under the cell in dark grey; 3 exercises per row; saves `review/batch-NN[-female].jpg` (quality 80, under 3 MB; the male sheet has no suffix). Missing images show a grey square with "missing". 5) Render batch 0 for the male figure (`timeout 540 tools/exercise-figure/fig.sh render --sex male --batch 0 --skip-done`, repeated until done) and `fig.sh sheet --batch 0 --sex male`.
- Done when: the male check for batch 0 prints `0 failed`, its 9 renders exist, `review/batch-00.jpg` is committed. Add to `state/phone-tests.md`: "Open tools/exercise-figure/review/batch-00.jpg on GitHub and check the figure, the orange highlights and the 3 poses. Write anything that looks wrong in state/feedback.md".

#### [x] P40b [Claude] Figure detail pass: closer to a real, well-built human
Kal (2026-12-18): the figure looks good but must look much closer to a real person, well built and detailed, before it goes into all 150 exercises. This phase is visual, so it is a Claude phase; keep it to at most 5 low-res render rounds (`fig.sh look`, 480 px, 24 samples) plus one final sheet.
- Files: `tools/exercise-figure/mh.py`, `masks.py`, `dress.py`, `shading.py`, `props.py`, `context/07-exercise-art.md`, `tools/exercise-figure/review/figure.jpg` (new).
- Look to reach (described in words; never copy any image): a light grey anatomy figure like a premium fitness app, where every major muscle is clearly separated by a fine groove and shows fine fibre lines; athletic, well-built but natural proportions; real human face, ears, hands and feet.
- Steps, in this order (stop adding when it looks right):
  1. Sculpt density: subdivide twice more before sculpting (`masks.paint`, levels 3) so grooves are crisp; keep render subdivision at 1.
  2. More muscles in the atlas (`masks.atlas`), each with its own outline: pectoral fan (clavicular and sternal parts), deltoid front/side/rear with clear borders, trapezius upper/middle/lower, rhomboids, infraspinatus, teres major, lats, serratus fingers, external obliques, rectus abdominis with 3 tendon lines and the line down the middle, erectors, biceps, brachialis, triceps 3 heads, brachioradialis, forearm flexors and extensors, glute max and medius, tensor fasciae latae, sartorius line, rectus femoris, vastus lateralis and medialis (teardrop), adductors, biceps femoris, semitendinosus, gastrocnemius two heads, soleus, tibialis, peroneals. Bones that show through skin: collarbones, sternum notch, kneecaps, elbow points, ankle bones, wrist bones.
  3. Fibre lines: in `masks.paint`, for each muscle also store a per-vertex attribute `fibre` = distance across the muscle (vertex offset dotted with the muscle's across-axis) divided by 3 mm, blended by the muscle mask. In `shading.skin_mat`, feed sin(2 pi x fibre) into a Bump node (strength about 0.12, only where any muscle mask is above 0.3) so fine lines run along each muscle and move with the body.
  4. Skin: subtle pore noise bump, a little more subsurface, cavity darkening (AO 0.02 to 0.06 m) so grooves read as thin dark lines, soft specular.
  5. Body (Kal, 2026-12-18: "buff enough to display all muscles, well built and lean; now it looks skinny and a bit fake"): both figures must look clearly muscular and lean, like a fitness model, never skinny or soft.
     - Male: very low body fat (about 8 to 10% look) and a lot of muscle. In `mh.py` set muscle to 1.0, weight about 0.2, and raise the muscle targets (`upperarm-muscle`, `upperarm-shoulder-muscle`, `lowerarm-muscle`, `upperleg-muscle`, `lowerleg-muscle`, `torso-muscle-pectoral`, `torso-muscle-dorsi`) to 1.0; arms, shoulders, chest, back and legs visibly thicker; full round shoulders, wide lats and V-taper, big quads with a clear teardrop, full calves, thick neck and traps. Waist stays narrow.
     - Female: lean (about 16 to 18% look) and athletic: muscle about 0.85, weight about 0.3, defined shoulders, arms, abs, glutes and legs, with fuller hips and a smaller waist so she stays clearly female.
     - In `masks.py`, raise muscle heights about 1.5x (male) and 1.3x (female) and deepen the grooves so every muscle shows its shape from 2 m away.
     - "Not fake": no mannequin look. Real skin response (subsurface, soft specular, pores), natural face with eyebrows and lips, real hair texture, hands and feet with visible knuckles and tendons, slight veins on the male forearms. Compare against step 8's sheet and keep going within the 5 rounds until it reads as a real, well-built person.
     - Keep the joints where they are so existing pose files still work (re-check batch 0 in step 8).
  6. Head: eyebrows (dark shell or texture), short textured hair with a fade at the sides for the male, smooth hair with a bun for the female, natural eyes (no empty sockets).
  7. Clothing and equipment: shorts with a waistband and side seam, sports top with a band and straps; barbell knurling (bump), plate and dumbbell bevels, bench stitching line.
  8. Rebuild (`fig.sh build`), run `fig.sh check --sex male --batch 0` (must stay `0 failed`), and make `review/figure.jpg`: male and female, each front, side, back and three-quarter standing views, plus a chest-and-arm close-up, plus the 3 batch-0 exercises (male) re-rendered.
- Done when: `review/figure.jpg` is committed and the checks pass. Add to `state/phone-tests.md`: "Open tools/exercise-figure/review/figure.jpg on GitHub. If the figure looks right, run autobuild with --go. If not, write what to change in state/feedback.md".

#### [x] P40d [Claude] Second realism pass on the current figure (short)
Kal (2026-12-18) still finds the figure fake. Later the figure will be swapped for a bought anatomy pack (see "Later"), so keep this pass short: at most 3 low-res render rounds (`fig.sh look`, 480 px, 24 samples), then remake `review/figure.jpg`. Problems seen in the P40b sheet, fix in this order:
1. Muscles look like inflated separate blobs (bubbly abs, puffy pecs, oval outlines on the forearms). In `masks.py`: lower bump heights by about 40%, use a flatter top and a softer fall-off, make grooves narrower; let the cavity shading (AO) draw the separation lines instead of deep dips. Forearm and shin muscles should read as long smooth bellies, not ovals.
2. Skin looks like plastic. In `shading.py`: roughness about 0.6, specular lower, a bit more subsurface, faint large-scale tone variation; keep it light grey.
3. Hair looks like a swim cap. Darker, finer hair texture, a soft fade into the skin at the hairline and sides (mix by distance to the cap edge), shorter at the sides for the male; the female bun keeps a hair texture too.
4. Face looks like a doll. Real eyes (white eyeball with a dark iris and pupil looking forward), eyebrows, a subtle lip line; no closed-looking lids.
5. Highlights are flat stickers. Colour the muscle by multiplying over the grey shading so form shows through, with a 1 to 2 cm soft edge.
6. Proportions: a slightly thicker, shorter-looking neck, fuller forearms and calves.
- Done when: `review/figure.jpg` is remade and committed, `fig.sh check --sex male --batch 0` and `--batch 1` still print `0 failed`.

#### [ ] P40c [DeepSeek] Re-render the men's images with the detailed figure
- Files: `tools/exercise-figure/review/batch-NN.jpg` for every batch with renders.
- Steps: `fig.sh build`; delete `tools/exercise-figure/build/renders/male/*`; for every batch whose pose files exist, run `fig.sh check --sex male --batch N` (fix any new failures in the pose files only), then render (`timeout 540 ... render --sex male --batch N --skip-done`, repeated until done) and remake its sheet. If `build/maps/` exists, run `fig.sh maps --sex male` again.
- Done when: every existing men's pose renders with the new figure, checks print `0 failed`, sheets committed.

#### [x] P41 [DeepSeek] Men's body maps (STOP: phone test first)
- Files: `tools/exercise-figure/bodymap.py` (new), `tools/exercise-figure/review/bodymaps.jpg`.
- Steps: build 2.15 "Body maps". `fig.sh maps --sex male|female|both` runs `bodymap.py`: for each sex and view, pose the figure standing (root at `stand`, arms about 20 degrees out from the body, palms facing forward slightly), hide every object whose name starts with `cloth_`, render the base at 600 x 1200 with the exercise lighting (no highlights), then for each of the 10 groups render a mask: replace the skin material with an Emission shader whose strength comes from the attribute `m_<group>`, give hair, eyes and everything else a black Emission, 8 samples, then save as white RGB with the red channel as alpha. Output to `build/maps/musclemap-<sex>-<view>[-<group>].png`. Run it for `male` only. Make `review/bodymaps.jpg`: for each view the base, and the base with all 10 masks tinted in 10 different colours on top (multiply), side by side.
- Done when: the 22 male PNGs exist (2 views x 11), each mask is non-empty on the view where that muscle is visible (chest, core, quads, biceps on front; back, glutes, hamstrings, triceps on back; shoulders and calves on both), and the sheet is committed.

#### [x] P41b [Claude] Men's body maps as anatomy drawings
Kal (2026-12-18): the 3D maps (`review/bodymaps.jpg`) are blobs, not muscles. Replace them with drawn maps that match a real anatomy chart in muscle shapes, sizes and types. This is a drawing job, so it is a Claude phase; draw the left half and mirror it to save tokens.
- Files: `tools/exercise-figure/bodymap/male-front.svg`, `male-back.svg` (new), `tools/exercise-figure/bodymap/render.py` (new), `tools/exercise-figure/fig.sh` (`maps` runs `render.py`), `tools/exercise-figure/review/bodymaps.jpg`, `context/07-exercise-art.md` (short section on the SVG rules).
- Drawing rules:
  - viewBox 0 0 600 1200, figure about 1100 high, centred. Standing straight facing the viewer (front) or away (back), arms hanging slightly away from the body, palms forward, feet a little apart, athletic and lean, well-built proportions (8 heads tall, shoulders about 2 head widths, narrow waist).
  - One `<path>` per muscle, `id="<group>--<muscle>"` (for example `chest--pectoralis-major-L`), `class` = one of the 10 app groups or `none`. A silhouette path under them for skin between muscles. Faceless head with short hair drawn as dark grey texture. Hands with fingers, feet with toes.
  - Style: muscle fill light grey with a soft radial gradient (lighter in the middle) for roundness, fine fibre lines inside each muscle following its real fibre direction (a hatch pattern clipped to the muscle, thin, low contrast), thin white lines between muscles, a soft grey outline around the body. No colours in the source.
  - Front muscles: sternocleidomastoid, upper trapezius, deltoid (front and side), pectoralis major (clavicular and sternal parts), serratus anterior, biceps, brachialis, brachioradialis, forearm flexors, rectus abdominis (8 blocks with the centre line), external obliques, tensor fasciae latae, sartorius, rectus femoris, vastus lateralis, vastus medialis, adductors, gracilis, tibialis anterior, gastrocnemius (inner edge), soleus, peroneus. Patella and the shins' bony line shown as skin.
  - Back muscles: trapezius (upper, middle, lower), rear deltoid, infraspinatus, teres major, rhomboids edge, latissimus dorsi, erector spinae, triceps (long and lateral heads), forearm extensors, gluteus medius, gluteus maximus, biceps femoris, semitendinosus, semimembranosus, adductor magnus, gastrocnemius (both heads), soleus, Achilles tendon.
  - Groups: chest = pectoralis; shoulders = deltoids; back = trapezius, rhomboids, infraspinatus, teres, latissimus, erectors; biceps = biceps, brachialis; triceps = triceps; core = rectus abdominis, obliques, serratus; glutes = gluteus maximus and medius; quads = rectus femoris, vastus lateralis and medialis; hamstrings = biceps femoris, semitendinosus, semimembranosus; calves = gastrocnemius, soleus. Everything else `none` (never coloured).
- `render.py` (run by `fig.sh maps`): with `rsvg-convert` (`brew install librsvg`), render each SVG to `build/maps/musclemap-<sex>-<view>.png` (600 x 1200, transparent outside the body), and for each of the 10 groups a mask `musclemap-<sex>-<view>-<group>.png`: a copy of the SVG where only that group's paths are white and everything else is transparent. Masks may be empty for a view (for example hamstrings on the front); then write no file and list the view in a `maps.json` index the app can read.
- Review sheet `review/bodymaps.jpg`: front and back plain, and front and back with chest orange `#FF5A1F` plus shoulders and triceps peach `#FFBB95` (multiply), like Kal's reference screen, on white.
- Done when: the 2 SVGs and their PNGs exist, `review/bodymaps.jpg` is committed. Keep the drawing work within one session; if the back view doesn't fit, leave it as an unticked note in `state/feedback.md` and stop.

#### [x] P42 [DeepSeek] Men's poses batch 1
- Files: `tools/exercise-figure/poses/<id>.json` for the ids in `batches.json` key "1", `tools/exercise-figure/review/batch-01.jpg`, `state/feedback.md` (only if blocked).
- Steps: for each id, read its `name`, `pattern`, `cue` and `equipment` in `exercises.json`, then write the pose file following `context/07-exercise-art.md` and the three example poses. Pick the equipment from the name (barbell, dumbbell, cable, band, machine, bodyweight). Run `fig.sh check --sex male --batch 1` and fix until it prints `0 failed`. Then render (repeat `timeout 540 tools/exercise-figure/fig.sh render --sex male --batch 1 --skip-done` until nothing is left) and `fig.sh sheet --batch 1 --sex male`.
- Done when: the male check prints `0 failed` for batch 1, every male image of the batch exists, and the sheet is committed. If one exercise still fails after 3 tries, leave it out of the render, list it in `state/feedback.md` with the check message, and finish the rest.

#### [ ] P43 [DeepSeek] Men's poses batch 2
- Same as P42 with batch "2".

#### [ ] P44 [Claude] Look at sheets 00 to 02 and correct the pose rules
- Files: `review/batch-00.jpg` to `review/batch-02.jpg` and `review/bodymaps.jpg` (read only), `context/07-exercise-art.md`, `state/feedback.md`, pose files only for a fix that needs judgment.
- Steps: open each sheet. For each pose that looks wrong (wrong movement, wrong equipment, odd joint, figure clipping or too small), write one line in `state/feedback.md` with the id and what to change in numbers DeepSeek can apply. Add any rule that would have avoided the mistake to `context/07-exercise-art.md`. Keep this phase short: no rendering.
- Done when: feedback lines are written (or "sheets 00 to 02 look right" in progress).

#### [ ] P45 [DeepSeek] Apply review notes, then men's poses batch 3
- Steps: first fix every unchecked pose note in `state/feedback.md` (check, re-render with `--sex male --skip-done` after touching the pose file, remake those sheets) and tick the notes; then do batch "3" exactly like P42.

#### [ ] P46 [DeepSeek] Men's poses batch 4
- Same as P42 with batch "4".

#### [ ] P47 [DeepSeek] Men's poses batch 5
- Same as P42 with batch "5".

#### [ ] P48 [DeepSeek] Men's poses batch 6
- Same as P42 with batch "6".

#### [ ] P49 [DeepSeek] Men's poses batch 7
- Same as P42 with batch "7".

#### [ ] P50 [DeepSeek] Men's poses batch 8
- Same as P42 with batch "8".

#### [ ] P51 [Claude] Final men's art review
- Same as P44 for sheets 03 to 08, plus any re-rendered sheets and `review/bodymaps.jpg`. Kal is away during this run (2026-12-18): review the sheets yourself and write the notes; include any notes Kal already wrote in `state/feedback.md`.

#### [ ] P52 [DeepSeek] Apply art notes and export the men's images to the app
- Files: pose files named in feedback, `tools/exercise-figure/export.py` (new), `Sources/Resources/ExerciseImages.xcassets/**`, `Tests/ExerciseImageTests.swift`.
- Steps: 1) Fix every unchecked art note, re-check, re-render (male), tick. 2) Write `export.py` (`fig.sh export --sex male|female|both`): for every PNG in `build/renders/<sex>/` and `build/maps/` of that sex, quantise with `pngquant --quality 70-95 --strip` (or Pillow `quantize(256)` keeping alpha when pngquant is missing) so each file is under 150 KB (exercise) or 250 KB (maps), and write one `.imageset` per image with the names in 2.15 (female exercise images get the `-female` suffix), each with a `Contents.json` holding a single universal image. Remove imagesets of that sex that no longer have a source file. Run it with `--sex male`. 3) Add a test that every exercise id in the catalog has `-start`, `-end` and `-icon` assets, and every male musclemap asset exists.
- Done when: the test passes and the app builds with zero warnings.

#### [ ] P53 [DeepSeek] Weekly muscle summary in the Kit
- Files: `NuMacroKit/Sources/NuMacroKit/Training/WeeklyMuscleSummary.swift`, `NuMacroKit/Tests/NuMacroKitTests/WeeklyMuscleSummaryTests.swift`.
- Steps: build 2.15 "Weekly muscle summary". `WeeklyMuscleSummary.make(workouts:catalog:plan:today:calendar:)` returns `sets: [MuscleGroup: Double]`, `levels: [MuscleGroup: Level]` and `lines: [String]`. Read the Kit `Workout` type (`grep -rn "struct Workout" NuMacroKit`) for how completed sets are stored. Pure value logic, no app imports.
- Tests (exact values): a week with 3 sets of barbell-back-squat gives quads 3.0, glutes 1.5, core 1.5; 10 chest sets gives `onTarget`; 21 gives `above`; 0 gives `none`; 3.5 gives `light`; a workout from last Sunday does not count on Monday; an unfinished workout does not count; at most 3 lines, no em-dash, none of "miss", "behind", "failed", "should".
- Done when: Kit tests pass.

#### [ ] P54 [DeepSeek] Exercise card: How to do it and Muscles worked
- Files: `Sources/Features/Train/ExerciseCard.swift`, `Sources/Features/Train/HowToCard.swift` (new), `Sources/DesignSystem/MuscleMapView.swift` (new), `Tests/MuscleMapTests.swift` (new).
- Steps: 1) `MuscleMapView(sex:, view:, colors: [MuscleGroup: Color])` stacks the base image and each coloured mask with multiply blend; `MuscleMapPair` shows front and back side by side. Part A uses the male maps only (the `sex` parameter is there for Part B; no toggle yet). 2) `HowToCard`: "How to do it" title, the start and end images side by side labelled 01 and 02, then the cue. Below it "Muscles worked": the map pair coloured primary `#FF5A1F` and secondary `#FFBB95`, and a legend with the muscle names and "Primary" / "Secondary". Open it from the exercise card (tap the image).
- Tests: colours for a known exercise (squat: quads primary, glutes and core secondary); every `MuscleGroup` has front or back mask names; legend text has no em-dash.
- Done when: tests pass, build has zero warnings. Add phone tests: open an exercise and see the 01 and 02 pictures and the coloured map.

#### [ ] P55 [DeepSeek] Weekly muscle map card
- Files: `Sources/Features/Progress/WeeklyMuscleCard.swift` (new), `Sources/Features/Progress/ProgressTab.swift`, `Sources/Features/Today/TodayView.swift` (quiet row linking to it), `Sources/App/AppModel+Training.swift` (or the file that owns workouts: one `weeklyMuscleSummary(on:)` call into the Kit), `Tests/WeeklyMuscleCardTests.swift`.
- Steps: card titled "This week's muscles" with the front and back map (male for now) coloured by level (2.15 colours), a small legend (Light, Building, On target, Above), and the summary lines. Recomputed on appear and when a workout finishes, so it updates every day. Empty week: the grey map and one line "Your first workout this week will show up here."
- Tests: the colours for each level; the empty state line; lines come from the Kit unchanged.
- Done when: tests pass, build has zero warnings. Add phone tests: finish a workout and see its muscles coloured on Progress; check the next Monday that the map starts empty.

### Milestone 9: Premium polish and smart extras (Claude-planned 2026-12-18, Kal gave free control)

Goal: NuMacro should feel as fast, smooth and effortless as the best App Store apps, with fewer taps for daily tasks and a few features leading apps have that we didn't plan yet. All phases are [DeepSeek] except P69 (project and data-sharing setup). No STOP here: Kal tests Milestone 9 at the P56 phone test. Every phase adds its phone checks to `state/phone-tests.md` and follows `context/04-design.md`, `context/05-coaching-voice.md` and `context/06-visual-style.md`.

#### [ ] P63 [DeepSeek] Audit the whole app (no code changes)
- Files: create `state/audit.md` only. Read `Sources/**`, `context/04-design.md`, `context/06-visual-style.md`.
- Steps: check every item below and write one table row per problem found: `ID | Group | File:line | Problem | Fix | Size (S/M)`. IDs A1, A2... for group A, B1... for B, C1... for C. Max 25 rows per group; keep the most important ones.
  - **Group A, visual consistency:** colors not from `Theme` (search `Color(red`, `Color(hex`, `.orange`, `.gray`, `.secondary` used as a brand color); spacing, corner radius or fonts not from `Theme`/`Fonts`; a screen without the hero or a clear title; text that can truncate at the largest Dynamic Type size; tap targets under 44 pt; light or dark mode contrast problems; inconsistent button styles (every primary action must use `PrimaryButton`); emoji or icons outside SF Symbols.
  - **Group B, speed:** work inside a view `body` (sorting, filtering, `DateFormatter()`/`NumberFormatter()` created in `body`); `@Query` or fetches without a predicate or `fetchLimit` on lists that grow (food log, weights, workouts); large images shown without downsampling; `ForEach` without stable ids; long lists not in `List` or `LazyVStack`; JSON catalogs or food files decoded more than once; slow work on the main actor (food search, scan parsing, plan building); launch work that could wait until after the first screen (HealthKit sync, notification scheduling, CloudKit).
  - **Group C, friction:** count the taps for: log a weight, log a food from recents, log a usual breakfast, start today's workout, finish a set, do the weekly check-in. Any task over 2 taps from Today gets a row with a proposed shortcut. Also list dead ends (sheets with no clear next step), confusing labels and missing confirmations.
- Done when: `state/audit.md` exists with groups A, B and C, and the summary at its top lists the 5 biggest wins.

#### [ ] P64 [DeepSeek] Fix audit group A (visual consistency)
- Files: only the files named in group A rows of `state/audit.md`, plus `Sources/DesignSystem/*` if a token is missing.
- Steps: fix every A row, smallest first. If a needed token doesn't exist, add it to `Theme` with light and dark values from `context/06-visual-style.md`. Mark each row `Fixed` in `state/audit.md`.
- Done when: every A row is Fixed or has a one-line reason, tests pass, build has zero warnings.

#### [ ] P65 [DeepSeek] Fix audit group B (speed)
- Files: only the files named in group B rows.
- Rules: formatters become `static let`; sorting and filtering move to the view model or a computed property cached on change; growing lists use predicates and `fetchLimit` (default 200, "Show more" loads the next 200); images use `UIImage.preparingThumbnail(of:)` sized to the view; catalogs load once into a `static let` or the existing cache; food search and scan parsing run in a `Task.detached` or a non-main actor and publish results on the main actor; HealthKit sync, reminder scheduling and CloudKit start in `.task` after the first screen appears.
- Tests: one test per moved piece of logic proving results are unchanged.
- Done when: every B row is Fixed, tests pass, build has zero warnings.

#### [ ] P66 [DeepSeek] Fix audit group C, plus haptics and motion
- Files: group C files; `Sources/DesignSystem/Motion.swift` (new).
- Steps: 1) Fix every C row (shortcuts, dead ends, labels, confirmations). 2) Add `Motion.swift` with shared springs (`.snappy` 0.25 s, `.smooth` 0.35 s) and use them for sheets and card changes. 3) Haptics with `.sensoryFeedback`: `.success` when a set, food, weight or check-in is saved; `.impact(weight: .heavy)` plus a short orange flash for a personal record; `.selection` on steppers and pickers. 4) Numbers that change (kcal left, protein, weight, timer) use `.contentTransition(.numericText())`. 5) Checkmarks use `.symbolEffect(.bounce)`. 6) With Reduce Motion on, use fades only.
- Done when: every C row is Fixed, the taps table in `state/audit.md` shows the new counts, tests pass, zero warnings.

#### [ ] P67 [DeepSeek] One-tap food logging
- Files: `Sources/Store/SavedMealRecord.swift` (new), `Sources/Store/AppSchema.swift`, `Sources/App/AppModel+Food.swift`, `Sources/Features/Eat/AddFoodView.swift`, `Sources/Features/Eat/MealSection.swift`, `Sources/Features/Today/TodayView.swift`, `Sources/Features/Eat/SaveMealSheet.swift` (new), tests.
- Data: `SavedMealRecord`: `id: UUID`, `name: String`, `itemsJSON: Data` (array of `{foodId: String, grams: Double}`), `createdAt: Date`, `lastUsedAt: Date`. Add it to the schema (new model, no migration needed).
- Steps: 1) "Log again" row on Today: up to 3 chips with the foods or saved meals logged most often at this time of day over the last 14 days; one tap logs it with the same portion and shows an Undo toast for 4 s. 2) Each meal section gets a menu: "Copy yesterday's [meal]" and "Save as a meal". 3) AddFoodView shows Saved meals and Recents first, before search results. 4) Swipe a logged food to delete or change the portion.
- Tests: ranking of Log again chips (time of day window ±2 h, then frequency, then recency); copy yesterday creates the same items with today's date; saved meal round-trips through JSON.
- Done when: tests pass, zero warnings; phone tests added: log breakfast from a Log again chip in 1 tap; Undo removes it; copy yesterday's lunch.
- (This replaces "Copy a whole meal or day, saved meals" in Later.)

#### [ ] P68 [DeepSeek] Warm-up sets, plate calculator and a smarter rest timer
- Files: `NuMacroKit/Sources/NuMacroKit/Training/WarmupCalculator.swift`, `.../Training/PlateCalculator.swift` (new), Kit tests, `Sources/Features/Train/ExerciseCard.swift`, `Sources/Features/Train/SetRow.swift`, `Sources/Features/Train/RestTimer.swift`, `Sources/Features/Train/PlateSheet.swift` (new).
- Kit rules: warm-ups only for barbell compounds with a top set of at least 40 kg (90 lb): 40% x 8, 60% x 5, 80% x 3, rounded down to 2.5 kg (5 lb), never below the bar (20 kg / 45 lb), duplicates removed. Plates per side for a target: bar 20 kg with plates 25, 20, 15, 10, 5, 2.5, 1.25 kg; or bar 45 lb with 45, 35, 25, 10, 5, 2.5 lb; greedy from heaviest; return the leftover if it can't be made exactly.
- Tests (exact): warm-ups for 100 kg = 40, 60, 80; for 50 kg = 20, 30, 40; 225 lb = 90, 135, 180. Plates for 100 kg = [25, 15]; 60 kg = [20]; 225 lb = [45, 45]; 102 kg = [25, 15] leftover 1 kg.
- App: warm-up rows appear above work sets in a lighter style (tap to tick, not counted in volume); a "Plates" button on barbell sets opens PlateSheet with a drawn bar and colored plates; finishing a set starts the rest timer automatically (time from the exercise's rep range: 6 or fewer reps 180 s, 7 to 12 reps 120 s, more 75 s), with a haptic at 10 s left and at 0, and +15 s / Skip buttons.
- Done when: Kit and app tests pass, zero warnings; phone tests added for warm-ups, plates and the auto timer.

#### [ ] P69 [Claude] Widgets and Live Activity groundwork
- Files: `project.yml` (widget extension target `NuMacroWidgets` with sources in `Widgets/`, App Group `group.com.upbeamtech.numacro` on both targets, `NSSupportsLiveActivities: YES`), `Sources/Shared/` (new, compiled into both targets): `WidgetSnapshot.swift` (Codable: kcalLeft, kcalTarget, proteinLeft, proteinTarget, trendWeight, unit, nextWorkoutName, nextWorkoutDate, dayOfPlan, updatedAt), `SnapshotStore.swift` (read/write JSON in the App Group container), `RestActivityAttributes.swift` (ActivityKit attributes: exerciseName, setNumber, endsAt). App writes a fresh snapshot after any log, check-in or plan change and calls `WidgetCenter.shared.reloadAllTimelines()`. Keep SwiftData in the app only (widgets read the snapshot, nothing else).
- Done when: both targets build with zero warnings, a test round-trips `WidgetSnapshot`, and P70 below is updated if anything changed. Add a phone test: Kal enables the App Group in the developer portal if Xcode asks.

#### [ ] P70 [DeepSeek] Home Screen, Lock Screen and Control Center widgets, rest timer Live Activity
- Files: `Widgets/NuMacroWidgets.swift` (bundle), `Widgets/TodayWidget.swift`, `Widgets/LockScreenWidgets.swift`, `Widgets/StartWorkoutControl.swift`, `Widgets/RestTimerLiveActivity.swift`, `Sources/Features/Train/RestTimer.swift` (start/end the activity).
- Widgets (all read `SnapshotStore`, refresh at least every 30 min and on reload): small = calorie ring with kcal left; medium = kcal ring, protein bar and next workout; Lock Screen = circular protein ring, rectangular "1,840 kcal left · Push A today", inline "Day 18 of 84". Styling from `context/06-visual-style.md` (Anton numbers, orange accent, dark/light). Tapping opens the matching tab via a `numacro://today` or `numacro://train` URL.
- Control Center control (iOS 18+ `ControlWidgetButton`): "Start workout" opens Train on today's workout.
- Live Activity: rest timer on the Lock Screen and Dynamic Island (compact: timer; expanded: exercise, set number, timer, +15 s and Skip as `LiveActivityIntent` buttons). Ends when the timer ends or the workout finishes.
- Done when: build has zero warnings, previews exist for every widget family; phone tests added: add each widget, start a rest timer and lock the phone.

#### [ ] P71 [DeepSeek] Siri and Shortcuts
- Files: `Sources/Intents/LogWeightIntent.swift`, `StartWorkoutIntent.swift`, `LogSavedMealIntent.swift`, `MacrosLeftIntent.swift`, `NuMacroShortcuts.swift` (`AppShortcutsProvider`), tests for the intents' logic.
- Intents: "Log my weight in NuMacro" (asks for the number in the user's unit, saves like LogWeightSheet); "Start my workout in NuMacro" (opens Train on today's session); "Log [saved meal] in NuMacro" (saved meals from P67 as an `AppEntity`); "How much protein do I have left in NuMacro" (answers with a spoken sentence, no app launch, e.g. "You have 68 grams of protein and 1,840 calories left today.").
- Done when: tests pass, zero warnings; phone tests added: try each phrase with Siri and find NuMacro's actions in the Shortcuts app.

#### [ ] P72 [DeepSeek] Progress photos and body measurements
- Files: `Sources/Store/ProgressPhotoRecord.swift`, `Sources/Store/MeasurementRecord.swift` (new), `Sources/Store/AppSchema.swift`, `Sources/App/AppModel+Body.swift` (new), `Sources/Features/Progress/PhotosView.swift`, `PhotoCompareView.swift`, `MeasurementsView.swift` (new), `Sources/Features/Progress/ProgressTab.swift`, `NuMacroKit/Sources/NuMacroKit/Body/Measurements.swift`, tests.
- Data: `ProgressPhotoRecord`: `id: UUID`, `date: Date`, `pose: String` (front, side, back), `fileName: String` (JPEG in Application Support/ProgressPhotos, file protection `.complete`, never in the photo library unless the user exports). `MeasurementRecord`: `id: UUID`, `date: Date`, `site: String` (waist, chest, hips, arm, thigh, neck), `cm: Double`.
- Steps: 1) Progress tab gets a "Body" section: photos grid by month and a measurements list with a small trend chart per site. 2) Take a photo with the camera with a 30% see-through overlay of the last photo of the same pose, so poses line up; or pick from Photos. 3) Compare: two dates side by side with a drag slider. 4) Measurements entry in the user's unit; Kit computes change over 4 weeks and since start. 5) Monthly reminder (default off, in Reminders settings): "New month. A photo and a waist measurement show changes the scale can't."
- Tests: measurement change math; unit conversion round trip; photo file is written with the complete protection option.
- Done when: tests pass, zero warnings; phone tests added: take two front photos, compare them, add a waist measurement.

#### [ ] P73 [DeepSeek] Weekly recap you can share
- Files: `Sources/Features/Recap/WeeklyRecapView.swift`, `RecapCard.swift`, `RecapText.swift` (new), `Sources/Features/Today/TodayView.swift`, `NuMacroKit/Sources/NuMacroKit/Progress/WeeklyRecap.swift` (new), tests.
- Kit: `WeeklyRecap` from the week's data: workouts done vs planned, total sets, personal records, average protein vs target, days on calorie target, trend weight change, one highlight chosen by fixed priority (PR, then best adherence, then weight on track).
- App: on Monday, Today shows a "Your week" card at the top for 2 days; it opens a full-screen recap in the Kinetic style (big numbers, the week's hero photo). "Share" renders `RecapCard` with `ImageRenderer` at 1080 x 1920 and opens `ShareLink`. The card shows no body weight unless the user turns it on.
- Tests: recap numbers for a fixed sample week; highlight priority.
- Done when: tests pass, zero warnings; phone tests added: open the recap, share it to Photos and check the image.

#### Part B images (moved here 2026-12-18 so all images finish in one unattended run)

#### [ ] P57 [DeepSeek] Women's poses, batches 0 to 4
- Files: pose files of batches 0 to 4 (only to add `"female"` override blocks), `tools/exercise-figure/review/batch-0N-female.jpg`.
- Steps: for each batch 0 to 4: `fig.sh check --sex female --batch N`; for each failure add or adjust a `"female"` block in that pose file (only the values that change, see `push-up.json`) and run the male check again so the male result stays OK; render with `timeout 540 tools/exercise-figure/fig.sh render --sex female --batch N --skip-done` until done; `fig.sh sheet --batch N --sex female`.
- Done when: female and male checks print `0 failed` for batches 0 to 4, the female images exist and the sheets are committed. Same 3-try rule as P42.

#### [ ] P58 [DeepSeek] Women's poses, batches 5 to 8
- Same as P57 for batches 5 to 8.

#### [ ] P59 [Claude] Women's body maps as anatomy drawings
- Same as P41b for `female-front.svg` and `female-back.svg`: start from the male drawings and reshape them for a lean, athletic woman (narrower shoulders, smaller waist, wider hips, fuller glutes and thighs, smaller muscle bulk, hair in a bun), same muscle ids and classes. Add the female rows to `review/bodymaps.jpg`.
- Done when: the 2 SVGs and their PNGs exist and the sheet is committed.

#### [ ] P56 [DeepSeek] Apply phone notes for the men's part (STOP: phone test first)
- Steps: work through the unchecked Part A notes in `state/feedback.md` (workflow 04), one commit per note.
- Done when: all Part A notes are ticked, tests pass, build has zero warnings.

#### Part B: women

#### [ ] P60 [Claude] Women's art review (STOP: phone test first)
- Same as P51 for the `-female` sheets and the female body maps. Kal's notes in `state/feedback.md` are included.

#### [ ] P61 [DeepSeek] Women's images in the app and the figure choice
- Files: female pose overrides named in feedback, `Sources/Resources/ExerciseImages.xcassets/**`, `Sources/Features/Train/ExerciseImage.swift`, `Sources/Features/Train/HowToCard.swift`, `Sources/DesignSystem/MuscleMapView.swift`, `Sources/Features/Progress/WeeklyMuscleCard.swift`, `Sources/Features/Settings/SettingsView.swift` (one row), `Tests/ExerciseImageTests.swift`, `Tests/MuscleMapTests.swift`.
- Steps: 1) Fix unchecked women's art notes, re-render, then `fig.sh export --sex female`. 2) `FigureChoice` (`matchMe`, `male`, `female`) in `@AppStorage("exerciseFigure")`, default `matchMe` = the onboarding answer `profile.sex`. Settings row "Exercise pictures": Match me, Male, Female. 3) `ExerciseImage` takes the figure; female names add `-female` and fall back to the male name, then the placeholder. 4) The How to do it card, the Muscles worked maps and the weekly card use the chosen figure; the Muscles worked card gets a Male/Female segmented toggle like Kal's screenshot, starting on the chosen figure.
- Tests: asset name for each figure choice; female falls back to male; every catalog id has the three `-female` assets and every female musclemap asset exists; matchMe follows `profile.sex`.
- Done when: tests pass, build has zero warnings. Add phone tests: switch Settings to Female and see the female pictures and maps; Match me follows the onboarding answer; the toggle on the card switches the map.

#### [ ] P62 [DeepSeek] Apply phone notes for the women's part (STOP: phone test first)
- Steps: work through the unchecked Part B notes in `state/feedback.md` (workflow 04), one commit per note.
- Done when: all Part B notes are ticked, tests pass, build has zero warnings.

---

## 5. Later (do not build yet)
- Exercise figure swap (Kal, 2026-12-18): Kal plans to buy the "Female and Male Muscle Anatomy Pack Rigged and Animated 43 Gym Exercises" (TurboSquid/CGTrader, $79, Blender 5.x, royalty-free; confirm the license covers rendered images in a paid app) and put it in `tools/exercise-figure/vendor/anatomy-pack/` (never committed). Then a Claude phase maps its rig to `posing.py`, uses its real muscle meshes for highlights and body maps, keeps all pose files, and every image is re-rendered.
- Strength lines for bodyweight exercises (most reps in a set)
- More training programs: body-part split, beginner linear, 70-day lean bulk, and a program library to pick from
- Writing food to Apple Health (saved meals moved to P67)
- Plate photo calorie estimates (needs a cloud vision model and backend)
- [Claude] Pricing (Free / Pro, similar to Novadia's model), StoreKit 2
- Novadia sleep and wake data; recovery score from sleep, HRV and resting heart rate
- Apple Watch workout logging (widgets and the rest-timer Live Activity moved to P69 and P70)
- iCloud sync across devices
- Affiliate link for the recommended scale
- Ask Coach: an on-device Apple Intelligence chat that answers from the user's own data ("What should I eat tonight to hit protein?", "Why did my calories go up?"), using the existing Foundation Models setup in `Sources/Intelligence`
- Water and caffeine tracking, written to Apple Health
- Recovery score from Apple Health sleep, HRV and resting heart rate, used to suggest a lighter session
- Meal plan that adapts the rest of the day to what was already logged, and a plan for next week
- Privacy Policy (required for App Store release), hosted at getupbeam.com/numacro/privacy; lawyer review of Terms and Privacy Policy before public launch
