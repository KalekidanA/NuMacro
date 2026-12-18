# Progress

## Mode
paused (the cloud scheduled task is turned off; builds run on the Mac with ./scripts/autobuild.sh)

## How to run
On the Mac, in this folder: `caffeinate -i ./scripts/autobuild.sh`. It runs until a phone-test point, then `caffeinate -i ./scripts/autobuild.sh --go` after testing.

## Status
Milestone 1 (logic core) and Milestone 2 (P08 to P14) complete. Milestone 3 (Training): P15 to P20 done, complete. Milestone 4 (Food): P21 to P25 done, reviewed in P26. Milestone 5 (Meal ideas): P26, P26b, P27, P27b, P27c, P28 and P29 done, complete. Milestone 6: P30 (design in plan 2.12 and 2.13), P30b, P30c, P30d, P31, P31b, P31c, P31d, P31e, P31f and P31g done. P13c, P14, P19 to P20, P22 to P31g wait for Kal's phone test. P31f needs the CloudKit dashboard setup task in `state/phone-tests.md`. Milestone 6b screens are done. Milestone 7 is planned (P32, design in plan 2.14); P33, P34, P35, P36 and P37 are done. P38 is done (launch prep review). Milestone 8 Part A (men's exercise art): P40 is done (pipeline built on the Mac, push-up pose fixed, batch 0 rendered, sheet in `tools/exercise-figure/review/batch-00.jpg`; batch 0 re-rendered after the prop material fix, equipment is black). P41 is done (male body maps: 22 PNGs in `build/maps/`, sheet in `tools/exercise-figure/review/bodymaps.jpg`). P42 is done (men's poses batch 1: 19 squat and hinge pose files, check `0 failed`, 57 renders, sheet `tools/exercise-figure/review/batch-01.jpg`). Check `state/polish-checklist.md` and the phone tests.

## Next
2026-12-18 (Claude, chat): Milestone 9 (P63 to P72) added after P55 and before the women's images: no new features, only making existing features look, feel and work better (audit, look, speed, motion, then a pass per feature and a reliability pass). All [DeepSeek]. Kal tests it at the P56 phone test.
P40b, P40c and P40d done (see Decisions). P43 is done (men's poses batch 2: 19 lunge and chest push pose files, check `0 failed`, 57 renders, sheet `tools/exercise-figure/review/batch-02.jpg`). P44 is done (sheets 00 to 02 reviewed, 6 fix notes in `state/feedback.md`, rules added to `context/07-exercise-art.md`). P45 is done: all 7 P44 notes fixed, re-checked and re-rendered (sheets 01 and 02 remade); men's poses batch 3 done (19 incline press, overhead press and row poses, check `0 failed`, 57 renders, sheet `tools/exercise-figure/review/batch-03.jpg`). P46 is done: men's poses batch 4 (19 pulldown, pull-up, pullover, hip thrust, glute bridge, kickback, leg extension and squat poses, check `0 failed`, 57 renders, sheet `tools/exercise-figure/review/batch-04.jpg`). P47 (`cds`) is next: men's poses batch 5.
Milestone 8 (exercise art and muscle map, plan 2.15): Part A men's pictures, maps and app screens. P41b is done (men's body maps drawn as SVG anatomy: `tools/exercise-figure/bodymap/`, sheet `review/bodymaps.jpg`). P43 and P45 are done (batch 2 and batch 3, P44 notes applied). Next P46 to P56 (`cds`), then Part B women's (P57 to P62). Kal: earlier TestFlight and phone checks still stand.

## Decisions (P40c)
- 2026-12-18 P40c: rebuilt both figures, deleted `build/renders/male/*`, re-rendered every men's pose (batches 0 and 1: 22 exercises, 66 images). Both checks print `0 failed`. One push-up render hit a GPU out-of-memory error while the body maps ran at the same time; re-running `--skip-done` alone finished it. Sheets `review/batch-00.jpg` and `review/batch-01.jpg` remade; `fig.sh maps --sex male` rerun (no change).

## Decisions (P46)
- 2026-12-18 P46: batch 4 poses (19: lat pulldown, pull-ups, straight-arm pulldowns, pullover, hip thrusts, glute bridges, donkey kick, cable kickback, leg extension, terminal knee extension, Spanish squat) in `tools/exercise-figure/poses/`. Male check `0 failed`, 57 renders in `build/renders/male/`, sheet `tools/exercise-figure/review/batch-04.jpg`. Gotcha: `Props.resolve` only draws `band`/`cable`/`towel` props when a hand is attached; world-anchored bands or cables are silently skipped, so draw them as `cyl` with `mat` `"band"` or `"cable"` (works with `end` overrides). `box` `at` is the top face centre. Hip thrusts: bench at y 0.60, barbell/dumbbell at `{"rel":"root","off":[0,-0.02,0.14]}` so it follows the hips; barbell ones use facing 55 so the plates don't hide the figure. Pull-up/chin-up bar at 2.08 m, hanging root 1.05 to 1.42, feet at ankle `at` (omitted feet reach the floor). Band-glute-bridge loop is 4 `cyl` segments around the thighs above the knees. Spanish squat and knee extension bands are `cyl` segments meeting at the back of the knee.

## Decisions (P45)
- 2026-12-18 P45: P44 notes applied. `dowel-hip-hinge` dowel r 0.014, mat rubber; in the hinge end phase it moves with the back (reg `root` off [0,-0.073,0.127] to reg `head` off [0,0.032,0.037]) so it lies on the spine instead of inside the torso. `fist-push-up` start plank raised (root [0,0.075,0.506], pelvis 63) with fists at [±0.229,-0.36,0.058] (z 0.04 fails the check: curled fingers 27 mm below the floor). `chair-squat` seat moved under the hips (at [0,0.42,0.45]), back panel at [0,0.615,0.65] size 0.05 x 0.40 on the seat top, end root off [0,0.47,-0.285], flat hands rel shoulders. `bodyweight-squat` end hands grip `flat` (open curls the fingers into a claw). `dumbbell-floor-press` body lowered to root z 0.055 on a 1.0 x 2.0 x 0.02 dark grey mat (`mat` `mat` at z 0), end hands z 0.31 so elbows touch it. New prop materials in `props.py`: `wall` (0.30 linear, renders mid grey ~130-145) and `mat` (0.11 dark grey). `wall-sit` uses `wall`. Batch 3: 19 pose files (incline press and pike push-ups, standing and machine overhead presses, rows), male check `0 failed`, 57 renders, sheet `review/batch-03.jpg`.

## Decisions (P43)
- 2026-12-18 P43: batch 2 poses (19: 8 lunges/split squats/step-ups and 11 chest push moves) in `tools/exercise-figure/poses/`. Male check `0 failed`, all 57 renders in `build/renders/male/`, sheet `tools/exercise-figure/review/batch-02.jpg` (draft renders at 360/16 were checked by eye first, then deleted and rerendered at full size). Machines are built from `bench` (85° seat for chest press, 45° for incline), `box` base and `cyl` posts and lever arms; benches sit with the head end at -Y and the figure lies supine with `pelvis: [-90, 0, 0]` (head toward +Y). Bar-press hands use `dir [0,0,1]`, `palm [0,-1,0]` so the wrist reaches the bar. Bench edges: an incline bench with the hips at the hinge let the shin clip the seat edge, so the pelvis sits nearer the hinge (`root [0, 0.105, 0.545]` for 30° incline). Knee push-up end keeps the knee at (0.385, 0.075) by fixing the ankle at [0.76, 0.29].

## Decisions (P40d)
- 2026-12-18 P40d: realism pass done in 3 look rounds. Muscle bumps 40% lower with flat tops and narrow grooves (AO draws separation), skin roughness 0.6 with tone variation, strand-textured hair that fades at the hairline and sides, iris/pupil eyes (bigger, set forward), highlights multiplied over the grey with a wider soft edge, thicker neck, forearms and calves. Still weak: pecs read as separate ovals and abs are still a little bubbly; the bought anatomy pack in Later is the real fix. `dumbbell-bulgarian-split-squat` bench shortened to 0.55 m (thicker calf hit it). Checks: batch 0 and batch 1 `0 failed`. Batch renders are NOT yet redone (P40c). `review/figure.jpg` remade.

## Decisions (P40b)
- 2026-12-18 P40b: figure detail pass done (buff male, athletic female, 3x-subdivided sculpt, fibre-line bump, eyebrows, waistband). Muscles are still ellipsoid shapes; textured hair, knurling and stitching skipped. `one-arm-dumbbell-row` left hand raised 2 cm (thicker fingers hit the bench). Batch 0 re-rendered, `review/figure.jpg` made. P40c should run after Kal looks at it. Details in `context/07-exercise-art.md`.

## Last build
P37: App builds with zero warnings and 247 app tests pass (3 new in CopyTests); Kit 324 tests pass.

## Decisions
- 2026-12-18 11:20: Kal is away until evening and wants the run to continue unattended until the images are done. P40d figure accepted for now (Claude checked `review/figure.jpg`). Stops removed from P40c and P51; women's images (P57 to P59) moved before the P56 phone test.
- 2026-12-18 P41b: body maps are SVGs generated by `bodymap/draw.py` (left half as point lists, mirrored; body width scaled 1.12). `fig.sh maps` now runs `bodymap/render.py` (rsvg-convert, installed with brew). Male: 13 PNGs per view set (front 7 masks, back 6 masks) plus `maps.json`. Old 3D `bodymap.py` kept for reference only. Shapes are a first drawing: arms and hands are simple, so a look in P44 may ask for refinements.
- 2026-12-18 P42: batch 1 poses (19 squats and hinges) in `tools/exercise-figure/poses/`. Male check `0 failed`, all 57 renders in `build/renders/male/`, sheet in `tools/exercise-figure/review/batch-01.jpg`. Machines built from `bench` (leg press seat/backrest), `box`/`cyl` rails, `tower` + `cable` rope (pull-through), `box` wall for wall sit. Every phase specifies both hands (omitted hands hang 0.66 m down and fail the reach check).
- 2026-12-18 P39 (chat): exercise art pipeline in `tools/exercise-figure/` (MakeHuman CC0 figures, sculpted muscles, JSON poses, plain-word pose checker, Blender renders). Male and female image sets; body maps as base + per-muscle masks tinted in the app. Secondary muscles pale peach, primary `#FF5A1F`. Guide: `context/07-exercise-art.md`.
- 2026-12-18 P41: `tools/exercise-figure/bodymap.py` (`fig.sh maps --sex male|female|both`). Standing pose: root at `stand`, arms 20 degrees out, open hands with palms slightly forward, `cloth_*` hidden. Base 600 x 1200 RGBA (transparent, grey skin, no highlights) and 10 masks rendered with Emission (strength from `m_<group>`, everything else black, 8 samples, Raw view transform) saved as white RGBA with the red channel as alpha. Male check: 22 PNGs, every group shows on its view (chest, core, quads, biceps front; back, glutes, hamstrings, triceps back; shoulders and calves both). `review/bodymaps.jpg` has the base next to the all-muscles tinted composite for front and back. Also re-rendered male batch 0 after the prop material fix: plates, bench and dumbbell are black on `review/batch-00.jpg`.
- 2026-12-18 P40: `contact.py` rewritten for `--sex male|female|both` (one cell per exercise, start+end, 3 per row, `batch-NN[-female].jpg`). Push-up pose fixed for the male figure: hands `at` z 0.055, feet `at` z 0.181; male batch 0 checks `0 failed`. Female push-up fails (feet 17 mm out of reach, left for Part B).
- 2026-12-16: Model split. [Claude] for planning, architecture, hard bugs, App Store and milestone reviews; [DeepSeek] (`cds`) for explicit build phases.
- 2026-12-16 P01: Event goals are `UserProfile.eventDate` on top of a normal goal (not a separate goal). Profile is stored as one encoded JSON blob in SwiftData so new fields don't need migrations. Current weight always comes from the weigh-in log, not the profile.
- 2026-12-16 P07 review: Formulas match plan 2.3. Changes from the original P02 to P06 steps:
  - Katch-McArdle only with a body-scan value; lean users lose at most 0.5% a week.
  - Observed rate uses daily averages, not the lagging trend.
  - Planned rate comes from the final calories (after floors and doctor limits), so nothing is overpromised. Macros fit inside a low doctor cap.
  - Weekly check ignores weight history from before the plan, doesn't wind up at a limit, and can now recover when someone at the calorie floor loses too fast.
  - `ThreePathProjection.make` added, also ignoring pre-plan history. Older saved profiles still decode.
  - The app calls only the Kit entry points listed in plan 2.7. P10 to P14 updated to match.

- 2026-12-16 P08: `AppModel` is the only owner of saved data, Health sync and the weekly check (plan 2.7, "App layer"). Choices behind it:
  - Weigh-ins are saved in the app first, then to Apple Health, and linked by Health ID so they never double up. Health history is imported for the last 365 days. Values outside 20 to 400 kg are skipped.
  - If saved data can't be read, the app shows an error screen instead of starting over on top of it.
  - Delete all data also disconnects Health, so old weigh-ins don't come straight back.
  - P09 to P13 and P20 updated to match. Anton must be registered in code, because Xcode ignores the plist build setting.

- 2026-12-16 P09: Design system in `Sources/DesignSystem/` (`Theme`, `Fonts`, `PrimaryButton`, `StatTile`, `HeroHeader`, `SectionLabel`, `ProgressBar`). Colors are semantic tokens with light/dark values; extra fixed tokens `onAccent`, `heroText`, `accentGlow`, `glassFill`, `glassBorder`, `cardShadow`, plus `heroOverlay`/`heroFallback`. `AppearanceSetting` lives in `Theme.swift` and is applied at the root in `NuMacroApp` from `@AppStorage("appearance")`. `OFL.txt` for Anton is bundled next to the font. Today shows the components with live weigh-in data.
- 2026-12-16 P11: Onboarding steps 5 to 8 in `Sources/Features/Onboarding/` (`LimitsStep`, `FoodStep`, `AgreementStep`, `SummaryStep`) plus `Sources/Resources/terms-of-use.md` (copy of `legal/terms-of-use.md`). `OnboardingDraft` keeps all answers when going back: injury pills, doctor limit fields (whole numbers, min not above max), diet tags, allergens, liked foods, and the 18+ toggle. `TermsDocument` reads the bundled Terms and its version ("1.0") from the file; Summary reads targets and the three-path projection through the 2.7 entry points and draws a mini Swift Charts view. The footer button becomes "I agree" on the Agreement step (off until 18+ is on) and "Start my plan" on Summary, which calls `model.completeOnboarding` with the terms version and date; a save failure shows a plain error and can be retried.
- 2026-12-16 P10: Onboarding steps 1 to 4 in `Sources/Features/Onboarding/` (`OnboardingFlow`, `OnboardingDraft`, `GoalStep`, `AboutYouStep`, `HealthStep`, `TrainingStep`). `OnboardingDraft` is a value type holding all profile answers, parsing metric text, prefilling only empty fields from Health, and validating goal weight and BMI 18.5 rules. About you fields are optional so Health can fill them on step 3. Body fat source is `.smartScale` when prefilled, `.selfEstimate` when typed. `RootView` shows `OnboardingFlow` while `profile` is nil. Step 4 Continue is disabled until P11 adds steps 5 to 8. Today's temporary Connect button was removed.

- 2026-12-16 P12: Today screen in `Sources/Features/Today/` (`TodayView`, `TodayViewModel`, `LogWeightSheet`). Hero shows the goal and Day X (days since `profile.startDate`, day 1 on start day). Log weight is primary until weighed in today; then a checkmark row with a quiet "Log another" (the Start workout primary action waits for P19). Targets use `model.targets(on:)`, trend weight `model.currentWeightKg`. Coach note has one line per `AdjusterReason`; `atSafeLimit` only says calories are at a safe limit and the target stays the same. `TodayViewModel` runs `model.runWeeklyCheck()` on appear and on scene active, and after each saved weigh-in. A quiet Apple Health card connects Health while disconnected. Weight entry is in kg, pre-filled with trend weight, accepted 20 to 400 kg.

- 2026-12-16 P13: Progress tab in `Sources/Features/Progress/` (`ProgressTab`, `ThreePathChart`). Chart uses `ThreePathProjection.make` through the 2.7 entry point; logged weigh-ins since the plan start are plotted as dots on the week axis (days since start / 7). Legend shows No change, Your pace, Full plan and Logged weigh-ins with end values. Settings lives in `Sources/Features/Settings/` (`SettingsView`, `AboutView`, `HowItWorksView`) and opens from a gear button on the Progress hero for now, because `TodayView` wasn't in P13's file list. Appearance uses `@AppStorage("appearance")`. Profile editor edits name, goal, pace and goal weight with the same goal-weight validation as onboarding; saving calls `model.updateProfile`, so a new goal restarts the plan automatically. Delete all data confirms first, says Apple Health data stays there, and returns to onboarding. About has the bundled Terms sheet and the formulas from 2.3.

- 2026-12-17: Units are display only. Everything is stored in kg and cm; `UserProfile.unitSystem` picks lb, ft/in or kg, cm for showing and typing. Default follows the phone's region.
- 2026-12-16 P13b: Screens format weights with `UnitSystem.weightText(kg:)` and share `UnitsPicker` (both in `GoalStep.swift`). `OnboardingDraft.setUnitSystem` converts typed numbers and remembers the exact metric value behind converted text, so switching back and forth doesn't drift. Feet and inches are whole numbers. The chart plots converted values so the axis gets round numbers. On the Goal step the Units control shows with the goal weight, so not for Recomp or Maintain; About you always has it.
- 2026-12-17: Goal reached: Today offers Maintain with one tap (or a new goal, or keep going). Nothing switches on its own. Built in P14.
- 2026-12-17: Every onboarding answer (except the agreement) can be edited in Settings > Your answers. Weight still comes only from weigh-ins. Only a goal change restarts the plan. Built in P13c.
- 2026-12-17 P13c: `OnboardingDraft.init(profile:)` fills the draft from a saved profile in its units; `applying(to:)` keeps the old `startDate`, `startWeightKg`, `eventDate` and `proteinPerKg` and shares the profile mapping with `makeProfile`. `EditAnswersView` reuses the onboarding step views (About you hides weight). Settings > Your answers lists the six steps with summaries; the old `ProfileEditView` is gone.
- 2026-12-16 P14 review:
  - Goal reached is decided by `GoalReached` in the Kit: trend weight at or past the goal weight, with weigh-ins on 3 days since the plan started. Keep going is saved as `UserProfile.keptGoingPastKg`, for that goal weight only, and isn't offered below a healthy weight (BMI 18.5).
  - Fixed: the goal editor compared a new goal weight with the starting weight. It now uses today's weight. Other answers still use the starting weight, so they stay editable after the goal is passed.
  - Fixed: the progress chart now grows past the planned weeks, so someone who keeps going still sees today.
  - Training rules and types are in plan 2.8. P19 is split into P19 [Claude] storage, P19b Train tab and P19c workout logger.
- 2026-12-16 P15: Training types live in `NuMacroKit/Sources/NuMacroKit/Training/`. The fallback muscles are code (`MovementPattern.fallbackMuscles`), shared by the coverage check and the P17 builder. Added one catalog rule: anything doable with no equipment is also listed for home and gym, so the equipment filter never hides it. Bands count as home equipment, as onboarding says.
- 2026-12-16 P16: Catalog filled to 150 exercises in `exercises.json`, 4 to 11 per pattern, keeping the 10 samples. Bodyweight and home settings have safe options for every non-exempt pattern, and a check of all injuries, settings, days and session lengths found at least 2 exercises per day. `band-pull-apart` is the shoulder-safe shoulders exercise used by the lateral raise and rear delt fallback.
- 2026-12-16 P18: `Progression.next` takes an optional `experience: Experience = .beginner` after `calendar` for the 2.8 start-load multiplier. `Deload.isDeload` takes `sessions: [Date]` (one date per finished workout). A gap of 7+ days between sessions, or 7+ days since the last one, resets the training-week count.
- 2026-12-16 P17: `ExerciseFilter.allowed` (equipment, experience, injuries, doctor heavy/impact limits) and `ProgramBuilder` in `NuMacroKit/Sources/NuMacroKit/Training/`. Patterns cycle through ranked exercises across the week and skip exercises already used that day; when a pattern runs out, `fallbackMuscles` picks the best unused exercise by primary muscle. `ProgramBuilder.make` also sets prescriptions from the 2.8 table and the lose-fat non-compound set reduction. The beginner first-14-days set reduction needs today's date, so it belongs in the app layer (P19). The bundled catalog already covers all cases; no exercise entries were added.

- 2026-12-16 P19: Training storage and calls are in plan 2.8 "App layer". Choices behind it:
  - The beginner's 14 lighter days count from the first finished workout, and deload weeks count from all workouts, so a new goal restarts neither.
  - A running workout keeps its own copy of the plan and its deload flag, so Settings changes don't alter it. Finishing with no logged set discards it.
  - Swapping a replacement again updates the first swap; swapping back removes it. A swap for good also applies to the running workout if that exercise has no sets yet.
  - `ProgramBuilder.prescription(for:profile:)` is now public, so a swapped exercise gets the right sets and reps.

- 2026-12-16 P19b: Train tab in `Sources/Features/Train/` (`TrainView`, `WorkoutDayCard`, `SwapExerciseSheet`, `TrainingText`). Hero shows the next workout's name, split and "Workout X of Y"; exercise rows show sets, reps (or seconds) and load via `AppModel.setTarget` in the user's units. In lb, barbell and dumbbell targets snap to the nearest 5 lb (shared with P19c). Swaps from Train call `swapExercise` so they stay everywhere and after a relaunch. Until P19c, Start/Continue shows the active workout's planned exercises in place with Discard (asks first). Today makes Start workout the primary action after a weigh-in unless a workout was finished today or the goal-reached card shows; it switches to the Train tab through a closure from `RootView`. After 7+ days since the last finished workout, Train shows the pick-up line; new users with no workouts don't see it.

- 2026-12-16 P19c: Workout logger in `Sources/Features/Train/` (`WorkoutView`, `WorkoutViewModel`, `SetRow`, `RestTimer`, `WorkoutSummaryView`). Train's Start/Continue opens `WorkoutView` full screen; closing it keeps the workout running and Continue reopens it. One exercise at a time with set rows pre-filled from `SetTarget`; the model reads logged sets from `AppModel.activeWorkout`, so sets already logged survive closing the app. Rows are logged, active (typing or steppers) or upcoming; after the last planned set the logger shows the "How many more could you do?" card, saved through `setRIR` (Skip saves nil), then moves to the next exercise. Logged sets show the exact load shown in the user's units while barbell and dumbbell targets in lb round to the nearest 5 lb. `RestTimer` stores an end date and uses an injected clock for tests; `RestTimerBar` ticks from the real clock with +30 s, Skip and a completion haptic. "This hurts" in the exercise menu offers `trainingAlternatives` and calls `swapToday`, with the required stop and medical-help line. Finish shows sets, exercises, time and record lines with staggered haptics; finishing with no set discards the workout. Toolbar Finish works early. Train keeps the active card and Discard while a workout is running.

- 2026-12-16 P20 and Milestone 3 review:
  - Apple Health: every finished workout not saved yet is sent when a workout ends, so a failed save is retried then. The app's workout id is the Health sync id, so there are no copies. The saved end is at most 10 minutes after the last set, and anything over 6 hours (continued the next day) is left out. No calories are written.
  - Strength path rules are in plan 2.8. Adherence counts from the first workout, so plans older than the Train tab aren't marked down.
  - Fixed: in lb, "same load" dropped (135 to 130 lb) and 55 lb dumbbells never went up, because logged loads were rounded to kg steps.
  - Fixed: in a deload week the logger still asked for the full number of sets.
  - Fixed: a changed load now stays for the next sets. Timed exercises skip the "How many more" question, and their records say seconds.
  - Fixed: a first set that can be estimated no longer counts as a record, and the summary counts only planned exercises as done.
  - Added: "Skip this exercise today" under This hurts. Without a safe replacement there was no way past the exercise.
  - Decided: losing fat without a goal weight stops at BMI 18.5 with the goal-reached card (Maintain or a new goal, no Keep going).

- 2026-12-16 P21: Milestone 4 design is in plan 2.9, phases P21b to P25. Choices behind it:
  - Foods ship as a JSON file searched in memory, not SQLite. A trial with 5,200 real USDA foods took 1.5 MB and 0.5 ms per search on the Mac.
  - USDA's survey foods (FNDDS) are the main source, because they are foods as eaten with household portions. A short list of raw and dry ingredients comes from SR Legacy. About 300 everyday foods get friendly names and come first, because plain search put "Egg burrito" before eggs.
  - Barcode lookups send only the barcode, the app name and its version. Open Food Facts also asks apps for a contact address. None is sent; Kal can choose a public one before launch.
  - A day under 60% of its calorie target counts as an unfinished log and is left out, so half-logged days can't lower anyone's calories.
  - With 10 logged days in 14, the weekly check uses real intake (at most 150 kcal a week). Otherwise it works from weight only, as now.
  - The on-device model only splits "two eggs and toast" into items. Calories always come from the food data, and nothing is logged before the user confirms.
  - P21 split into P21b data, P21c storage; P22 into P22 and P22b; P24 into P24 and P24b.

- 2026-12-17 P21b: Food data in `foods.json` (5,297 foods, 1.88 MB), types and search in `NuMacroKit/Sources/NuMacroKit/Nutrition/`. Running the script again on fresh USDA downloads gives exactly the same file. Changes from the P21 plan, all in 2.9:
  - 470 common foods instead of about 300, to cover the everyday food groups. The 134 raw and dry ingredients aren't marked common, so "chicken breast" finds the cooked one first.
  - Raw and dry foods start with 100 g, because people weigh them.
  - Search ignores apostrophes, and "cookie" and "cookies" find the same foods.

- 2026-12-17 P21c: Food storage and calls are in plan 2.9 "App layer". Choices behind it:
  - A past day keeps the target it was logged with, also for food added later. Today always follows the current plan.
  - Added `updateQuickAdd`, because P22b edits quick adds and `updateEntry` only changes amounts.
  - Search shows the user's own scanned and custom foods before the bundled ones. Recents use the corrected version of a custom food; logged entries never change.
  - Removing a bundled favorite deletes its saved copy. Scanned and custom foods stay saved.
  - Day keys are always Gregorian, so changing the phone's calendar type doesn't hide old days.

- 2026-12-17 P22: Eat tab (`Sources/Features/Eat/`, `EatView`, `MealSection`, `QuickAddSheet`, `FoodText`). Choices behind it:
  - Eat is a `List` so entries get native swipe to delete; the hero and top of the sheet share one row with the same 28 pt overlap as Today and Train.
  - Deleting shows an Undo row for 5 seconds; Undo calls `restoreEntry`, so the entry returns to the same day.
  - Today always shows a quiet "Log food" row that opens Eat, except when it takes the primary slot (after today's weigh-in and a finished workout) or the goal-reached card owns the primary slot.
  - Quick add: calories required from 0 to 5,000, macros optional from 0 to 500 g (blank counts as 0), name defaults to "Quick add". A past-day quick add is saved at a meal-fitting time on that day.
  - Eat bars: calories and protein use the day's saved target; carbs and fat use `targets(on:)`, because `DayTarget` stores only calories and protein. Past days show the current plan for those two bars.
  - Amount text: portion labels read like "2 × cup, cooked"; plain units read "150 g", and a "100 g" portion reads as total grams.

- 2026-12-17 P22b: Food search, portions, recents and favorites (`Sources/Features/Eat/`, `AddFoodView`, `AddFoodViewModel`, `PortionSheet`, `CustomFoodSheet`). Choices behind it:
  - `AddFoodViewModel` holds the query, meal, one-tap logging and an injectable `now` for tests. `PortionDraft` and `CustomFoodDraft` live in the same file so portion and per-100 g rules are tested without UI.
  - `PortionSheet` handles both logging a new food ("Log") and editing an entry ("Save"): quantity typing or steppers of 0.5 (10 for g and ml), portion picker from `amountChoices`, live calories and macros, favorite star, meal chips, amount over 0 and at most 5,000 g total.
  - One-tap + on favorites logs the default amount, on recents the last amount, and shows "Logged" for 2 seconds with a haptic.
  - Quick add entries open `QuickAddSheet` filled in and save with `updateQuickAdd`; food entries open `PortionSheet` with `updateEntry`. Tapping rows needed `MealSection` to take an `onTap` closure.
  - A custom food is saved with a `custom:<uuid>` id and a "serving" portion at the typed grams, so a 30 g serving with 120 kcal stores 400 kcal per 100 g.

- 2026-12-17 P23: Barcode scanning and Open Food Facts. Choices behind it:
  - `Barcode.normalized` returns 8 digits for EAN-8, else 13: 12-digit UPC-A gets a leading 0, and UPC-E expands to UPC-A first then gets the leading 0 (`04252614` → `0042100005264`). Wrong check digits return nil. `food(barcode:)` returns `.notFound` for an invalid code without calling the network.
  - The parser reads only `_100g` values (kcal from kJ / 4.184 when kcal is missing), multiplies sodium grams by 1000 for mg, and treats missing, negative or out-of-range main values as missing. Missing main values return `.incomplete(FoodDraft)` with only the trustworthy values so the custom food form leaves bad fields blank for the label.
  - `AppModel` takes `lookup` in its init (defaulting to `OpenFoodFactsClient` so existing call sites and previews don't change); tests pass `FakeBarcodeLookup`. A found food is saved under `barcode:<13 digits>` and answers locally next time. Incomplete and not-found foods are saved under the barcode id when the user saves the form.
  - The scanner stops at the first code that normalizes and plays a success haptic. Camera permission is requested up front; when unsupported or denied the screen offers Type the number, and the manual card validates the check digit with a plain error.

- 2026-12-17 P24: Learning from real intake (`Intake`, `ExpenditureEstimator`, `WeeklyCheckIn` in the Kit). Choices behind it:
  - The estimator may move the correction to plus or minus 600, past the weight-only ranges. If someone then stops logging food, the weight-only check keeps the offset at most where it is. Without this, "losing too fast" could have cut calories.
  - The `onTrack` note on Today now says the results match the plan's estimate. With food logged, the estimate can be right while the weight isn't moving, because the person ate above target.
  - In a check-in, calories before and now both use today's weight, so they differ only by the check. Week 1 is the first full week of the plan.
  - The seen mark is the check's week number. A new goal, new onboarding and Delete all data remove it.

- 2026-12-17 P24b: Describe your meal. The matching rules are in plan 2.9 "Describe a meal". Choices behind it:
  - Changed from the plan after trying the real model: it copies the amount as words and the Kit reads the number, and anything not in the user's text is dropped.
  - Amounts are changed right in the list, with the same `PortionDraft` as the portion sheet. "Replace" opens a food search. Items without a food show "No match yet" and aren't logged.
  - Changing the text after reading brings back "Find foods", so the list always fits the text.
  - Dictation is the microphone on the keyboard, so no extra permission is needed. `AppModel` takes `describer` in its init; tests pass `FakeDescriber`.
  - `FoodSearch.words` is now internal, so matching uses the same word rules as search.

- 2026-12-17 P26: Milestone 4 review and Milestone 5 plan (2.10, 2.11). Choices behind it:
  - Fixed: editing a quick add or portion over 999 read "1,250" back as 1.25.
  - Fixed: with the app left open overnight, Eat stayed on yesterday and logged breakfast there.
  - Fixed: a custom food could hold more grams or calories than its serving can weigh.
  - Fixed: search puts the plain food first ("Egg, boiled" before "Egg Benedict", "Bread" before "Garlic bread").
  - Diets and allergies sit on ingredients, not recipes, so one correct entry covers every recipe. Ingredients are weighed as bought, so the plan and the grocery list use the same numbers.
  - Few recipes a week (2, 2, 3, 2), so shopping and cooking stay simple. The plan is saved per week, so the grocery list doesn't move while shopping.
  - Kal's requests: exercise cards are P26b, branded and shared foods are Milestone 6b before launch prep. His choices are in `state/feedback.md`.

- 2026-12-17 P26b: Exercise cards with image placeholders. `ExerciseImage` looks up `<id>-icon`, `<id>-start` and `<id>-end` with `UIImage(named:)` and shows a `Theme.track` rounded placeholder with the strength-training figure when missing; `ExerciseImages.xcassets` is an empty catalog for Kal's pictures. Train rows start with a 44 pt icon, the row opens `ExerciseCard`, and the swap button stays its own 44 pt button; other days open the card too. The workout logger's exercise name and info icon open the card without swap. `ExerciseImage.imageName` and `isValidAssetName` are `nonisolated` so tests and callers can use them outside the main actor.

- 2026-12-17 P27: Recipe catalog filled to 87 recipes (21 breakfasts, 45 lunches, 39 dinners, 21 snacks) on 92 ingredients. Every new recipe uses 2 to 5 items, 35 minutes or less, no amounts in new steps, and cooked-through cues for meat, fish and eggs. Allergens follow 2.10 (breads gluten+soy, GF bread and corn tortillas none, oats/gluten, tofu/tempeh/edamame soy, hummus sesame, nuts treeNut). Vegan recipes alone cover the 4/6/6/4 minimum for vegetarian, pescatarian, halal, kosher and dairy-free; gluten-free recipes cover that diet and the no-gluten allergy; soy-free recipes cover no-soy. Parmesan appears only with meat or fish. New tests check coverage, counts, the protein rule and 4 planner weeks for vegan, vegetarian, pescatarian, dairy-free and gluten-free at 2,000 kcal and 130 g protein.

- 2026-12-17 P27b: The meal plan is saved per calendar week (`MealWeek` in the Kit, `AppModel+MealPlan`). Choices behind it:
  - `plannedMeals(on:)` makes, updates and saves the week by itself when it's read. Making a week takes about 10 ms on the Mac, so it runs right there.
  - The week also remembers the diets and allergies it was made for. When one is removed, a meal that had no recipe gets one again.
  - Logged meals stay as they are, and the rest of that day fills what is left.
  - Fixed in `MealPlanner.updated`: after a new diet, lunch and dinner could both get the same replacement recipe.
  - Logging the same planned meal twice does nothing, so a double tap can't count twice.
  - If the recipes or foods can't be read, saved plans are left alone and the day shows no meals.
  - `PreviewData` needed no change: the Plan screen can use `modelWithFood` and load the planner itself.

- 2026-12-17 P27c: Eat > Plan screen in `Sources/Features/Eat/` (`PlanView`, `PlannedMealCard`, `RecipeSheet`, `MealSwapSheet`, `PlanText`). Choices behind it:
  - `EatView` keeps one hero and puts a Log/Plan segmented control under it; Log content is unchanged and opens first. Plan lives inside the same sheet so the layout matches Log.
  - Plan covers today to the last day of the week (calendar week of the model), with day arrows off at both ends.
  - The primary button is the first planned meal in meal order that isn't logged, and disappears on later days and once every planned meal is logged.
  - Amounts round to half units when an ingredient has a `unit` ("3 eggs", "0.5 avocado", plural over one); otherwise grams in metric and oz to one decimal in lb.
  - Recipe notes show "Check labels for your allergies." when the profile has allergens, and halal or kosher meat certification where the recipe has meat.

- 2026-12-17 P28: Grocery list and cook-ahead plan (`GroceryList`, `PrepPlan` in `Sources/Features/Eat/GroceryView`, `PrepPlanView`). Choices behind it:
  - `GroceryList` in the Kit sums planned meals over the days passed to it; `AppModel.groceryList(from:)` leaves out meals already logged and adds ticks from `GroceryCheckRecord`. Ticks are keyed by the week of the day the list starts on.
  - `setBought` reuses `mealPlanRevision` so open screens redraw without adding stored state to `AppModel.swift`.
  - Grocery list and Cook ahead both start today, or tomorrow when today is the last day of the week, so the list covers a full shop.
  - Cook ahead also leaves out meals already logged. A batch is a recipe with `keepsDays` 1 or more that comes back within `keepsDays` days of its first day; a day past that starts a new batch, and batches with a single serving are not listed. Batches are sorted by cook day, then name.
  - Amounts: staples have no amount and sit last under "Check you have"; pack then unit counts round up with plural labels ("2 cans", "9 eggs", "2 loaves"); weights round up to 50 g, or 100 g in kg from 1,000 g, and to a quarter pound in lb.

- 2026-12-17 P29: Tips in `NuMacroKit/Sources/NuMacroKit/Nutrition/Tips.swift` (`Tips.today(_:)`, `Tip`, `TipKind`, `TipFacts`, `Tips.allowedProteinIngredient`). Choices behind it:
  - `Tip` carries the kind and numbers its words use; `TipText` in the app writes the sentences.
  - Rules run in the 2.10 order and skip a kind cooling down; a kind shown today stays all day, rests for the next 6 days, and comes back 7 days after. The day each kind first shows is saved in `UserDefaults` under `tipDates` (JSON by kind) and cleared by delete all data through `forgetTips()`.
  - Fiber and sodium averages are nil unless 80% or more of the logged calories came from entries with that value. Weigh-ins count distinct days in the last 7, like the weekly check. Protein pulls the first allowed food from `Tips.allowedProteinIngredient` using the recipe catalog's ingredients and diet/allergy rules.
  - Today loads the meal planner, then shows the tip as a quiet card under the coach note, never with a button or accent color, and not when the weekly check-in card shows. `AppModel.tip(on:)` returns nil on check-in days so no tip is marked seen.
  - `AppModel.defaults` is no longer private only so the extension in `AppModel+MealPlan.swift` can read and write `tipDates`.

- 2026-12-18: Save Claude's limits. Autobuild runs [Claude] phases on Sonnet (`CLAUDE_MODEL=opus` to override). Claude phases write specs, DeepSeek writes the code: P30 is now a plan phase with P30b to P30d [DeepSeek], P31c and P31d are [DeepSeek]. A [DeepSeek] phase gets 3 tries (each reads the last try's notes) before it goes to Claude. The 5-hourly cloud scheduled task is off.

- 2026-12-18 P30b: `NuMacroKit/Sources/NuMacroKit/Import/` (`BodyScan`, `ScanParser`, `ScanValidator`). Choices behind it:
  - `ScanFlag` is `.outOfRange(ScanField)` (the report had a value, dropped by the range check) or `.numbersDontAddUp`; `ScanDraft.flags` is rebuilt fresh by `ScanValidator.check`, which also clears worked-out flags for fields that were dropped or cleared.
  - Mass fields without a unit in the value default to kg; body fat defaults to %, visceral fat to a level and BMR to kcal. Model strings only fill empty fields and must appear in the text with spaces removed.
  - Add-up checks run independently: lean + fat within 5% of weight when those three exist, and fat mass within 1.5% of weight (percentage points of body fat) when weight, body fat and fat mass exist.
  - Report dates use noon in the phone's time zone, so the day shown matches the report. Day-first only when the first number is over 12, else month-first.

- 2026-12-18 P30c: `Sources/Scanning/DocumentTextReader.swift`, `Sources/Intelligence/ScanExtractor.swift`, `Sources/Store/ScanRecord.swift`, `Sources/App/AppModel+Scans.swift`. Choices behind it:
  - The scan that set the profile's body fat is remembered in `UserDefaults` under `bodyFatScanID` (cleared by delete all data), so deleting an older scan never touches the profile, and deleting the setter falls back to the next newest past-dated scan with a body fat value, or keeps the number as `.selfEstimate`.
  - A scan with only lean mass and weight gives body fat as (weight - lean) / weight when in 3 to 60 %.
  - `DocumentTextReader` uses `VNRecognizeTextRequest` (accurate, language correction on) for photos and PDF pages with under 40 characters of text, capped at 20 pages and 20,000 characters. `readScan` never throws: unreadable text gives an empty draft and a model failure keeps the parser's draft.
  - `saveScan` takes `logWeight:` (internal name `alsoLogsWeight` to avoid shadowing `logWeight(kg:date:)`) and is async because logging a weight is; `deleteScan` is sync.

- 2026-12-18 P30d: Import screens in `Sources/Features/Scans/` (`ScanListView`, `AddScanView`, `ConfirmScanView`, `ScanText`, `DocumentCameraView`), Body scans card on Progress, and the quiet "Import from a report" row in Settings > Your answers > About you. Choices behind it:
  - `ConfirmScanView` keeps typed text separate from validation, so an out-of-range number isn't erased while typing. Each edit replaces the report source label; clearing a field drops its "Couldn't read this" flag.
  - Clearing a worked-out body fat leaves it empty instead of working it out again.
  - Save is off while numbers don't add up, and needs body fat, lean mass or weight in range. A report date later today (noon from the parser) saves as now, so it is never in the future.
  - The camera row is hidden when there's no document camera or camera access is denied. Photos and PDFs share the reading spinner and open the same confirm screen; no text opens it empty with "Type the numbers from your report".
  - Progress shows the newest scan's body fat, lean mass, fat mass and date, a small body fat line with 2+ scans, and quiet "Add scan" and "All scans" rows. No judgement words.

- 2026-12-18 P31: Doctor limits audit and sodium in the meal plan. `MealPlanner.week` leaves normal plans byte-identical when no limit is set or every day is under it; days over the limit use the lowest-sodium good fits first (liked foods no longer jump ahead of sodium), with a per-day fallback to the single lowest-sodium good fit per meal. Days that still go over the limit still show all four meals. `PlanText.sodiumOverLimitNotice` and `portionSodiumNotice` drive the recipe sheet line (day sodium over limit) and the quiet portion sheet line (over 40% of limit). `ExerciseFilter` already enforced impact limits, but the bundled catalog has no high-impact moves yet, so the test adds one. Note: `MealWeek.follow` doesn't watch `sodiumLimitMg` yet, so a saved week keeps its recipes until it is remade; new weeks use the limit.

- 2026-12-18 P30: Document import design (plan 2.12). Body composition reports only (no lab values). Model copies text, the Kit parses and validates, so numbers can't be invented. Nothing saves without the confirm screen. A scan with body fat sets `bodyFatSource = .bodyScan` (no plan restart); scan BMR and weight are not used unless the user asks to log weight. Doctor limits are mostly wired already; P31 is now sodium in the meal plan plus tests (2.13).

- 2026-12-18 P31c: `scripts/foods/build_branded.py` and `branded.json` (91,920 rows, 12.00 MB, 14-item arrays, sorted by barcode). Running it twice gives the same SHA-256. `scripts/foods/README.md` has the run line. Rows kept after each rule: 1,927,715 -> 1,715,705 -> 418,868 per barcode -> 183,652 from 2021 on -> 167,311 per brand/name/kcal -> 100,000 by count -> 91,920 by the 12 MB cap. Gtin digits only (hyphenated or over 13 digits dropped), leading zeros removed, zero-padded to 13. Whole-capital names and brands become sentence case.

- 2026-12-18 P31e: Branded foods in the app. `loadFoods()` loads `branded.json` into `BrandedSearch` off the main thread (a failed branded load still leaves bundled and own foods working). `searchFoods` follows 2.11 limits (50 own, 30 bundled, 15 branded) and drops branded duplicates when the user's saved barcode food or a bundled food has the same id. `food(barcode:)` checks saved foods, then branded offline, then Open Food Facts. A branded food isn't saved at lookup; logging one saves it like a scanned food. `FoodText` holds the source words: row label "USDA", "Open Food Facts", "Community, N people confirmed", "Yours" shown next to the brand; portion sheet plain line for each source. About credits USDA FoodData Central (including branded) and Open Food Facts (ODbL).
- 2026-12-18 P31d: `FoodSource` (`verified`, `community(confirmations:)`, `yours`), `Food.source` (nil in old saves, read via `displaySource`: `usda:` = verified, old `barcode:` = Open Food Facts, else yours), Open Food Facts parser sets community 1. `BrandedCatalog` reads `branded.json` with a small byte parser and skips rows failing rule 3. `BrandedSearch` builds a stem index once (same word rules as `FoodSearch.words`, prefix only on the last query word), answers barcodes with or without leading zeros offline, and returns `Food` only for the limited results. ASCII tokenizer keeps debug load + index under the 1.5 s target.
- 2026-12-18 P31b: More foods design (2.11). The USDA Branded CSV (440 MB) has 1.98M rows but only 432k barcodes (old versions repeat). Keep the newest row per barcode, US, 2021 or later, deduped by brand and name: at most 100k foods and 12 MB, as compact arrays in `branded.json`, searched through a separate index that builds `Food` only for results. Sources: Verified (USDA, branded), Community (Open Food Facts, shared foods), Yours. Shared foods use public CloudKit with votes as new records (public databases can't edit others' records), hidden at 3 report votes. Phases renumbered: P31c file, P31d Kit search, P31e app, P31f CloudKit, P31g screens.

- 2026-12-18 P31g: Shared food screens. Choices behind it:
  - `SharedFoodText` holds the community words and `SharedFoodPrompt` holds the one-time opt-in rules (question asked once on the first saved food with a valid barcode while shared foods are off; saved under `sharedFoodsOptInAsked`).
  - `SharedFoodSheet` opens for a community food from a scan (unsaved `.community` food; Open Food Facts foods are saved at lookup and still open PortionSheet). It has Log, "This matches the label", Fix numbers (opens CustomFoodSheet prefilled, saved as Yours) and Report with the three reasons.
  - `CustomFoodSheet` shows the share switch for a food with a valid barcode, on by default only when the opt-in is on, asks the opt-in question once on save, and shares after saving without blocking.
  - `PrivacyView` opens from a new Privacy row in Settings (SettingsView edited even though not in the phase file list). PortionSheet shows the community source line with counts ("1 person confirmed" / "N people confirmed") through `SharedFoodText.portionSourceDetail`, except a single confirmation which stays Open Food Facts.
- 2026-12-18 P31f: Shared foods Kit and app layer. Choices behind it:
  - `SharedFood` encodes exactly the 18 listed fields (nil optionals omitted); contentHash is the first 16 hex of SHA-256 over `barcode|kcal|protein|carbs|fat|fiber|sugar|satFat|sodium` at 1 decimal (nil is `-`), using a small Swift SHA-256 so the Kit stays Foundation only. Record names pad EAN-8 barcodes to 13 digits.
  - `SharedFoodVotes.resolve` adds the record's stored counts to the vote records; a version is hidden when the record is hidden or it has 3+ report votes. `best(of:)` picks the visible version with the most confirmations, then newest, then smallest record name.
  - `CloudKitFoodStore` creates its `CKContainer` lazily on the first call, so launch and unsigned simulator builds never touch CloudKit. It does not log through OSLog (the app layer logs quietly).
  - `AppModel` takes `sharedStore` in its init; `sharedFoodsOptIn` is a saved property (key `sharedFoodsOptIn`), off by default. Vote history is remembered in `UserDefaults` under `sharedFoodVotes` as `<recordName>:<confirm|report>`.
  - `food(barcode:)` order is saved, branded, Open Food Facts, then community (only when opt-in is on; Open Food Facts errors still pass on when community has nothing). Logging any barcode food that isn't saved saves it, including community foods.
  - Terms version stays 1.0 because the app has no re-agree flow for a newer bundled version; noted in `state/feedback.md`. `legal/privacy-draft.md` created.

- 2026-12-18 P33: Event goals. `EventPlan.make` in `NuMacroKit/Sources/NuMacroKit/Events/EventPlan.swift` returns nil without an event; `usedKgPerWeek` is the plan's own rate after floors and doctor limits, clamped to the chosen/safe 2.3 pace and never moving away from the goal (a doctor minimum that forces a surplus gives 0). `UserProfile.eventName` is optional and old saves decode. GoalStep has the optional event row (name and date) for every goal, validated in `OnboardingDraft.eventProblem` (14 to 365 days). Today shows the quiet countdown row under the hero, the needs-more-time card (Move the date, Change the goal weight, Keep the plan) and the Event day card after the date passes; "Keep the plan" and "Keep going" are remembered in `UserDefaults` keys `eventPlanKeptKey` and `eventEndHandledKey` per event and goal. ProgressTab.swift and SummaryStep.swift were also edited (not in the file list) to pass the chart event marker and show the quiet reachable-weight card on Summary with a line to go back.
- 2026-12-18 P35: Reminders and nudges. Choices behind it:
  - `NudgePlan.dates` moves a nudge off a day with a user reminder to the next day at 10:00, up to 7 days; if a whole week is busy (for example a daily weigh-in reminder), that nudge is skipped so there is still only one notification that day. Past nudges are dropped, not moved. `debugDelayMinutes` in `NudgePlan.swift` is a DEBUG-only constant for testing nudges in 1, 2 and 3 minutes.
  - Workout reminders fire weekly on a fixed set of weekdays for the plan's training days (`NudgePlan.workoutWeekdays`): 1 day Mon; 2 Mon, Thu; 3 Mon, Wed, Fri; 4 Mon, Tue, Thu, Fri; 5 Mon to Fri; 6 Mon to Sat. They are rescheduled when the app goes to the background, so a changed training day count is picked up.
  - Reminder switches and times are stored in `UserDefaults` under `reminders`; all off by default. Permission is asked only on the first switch-on; a denied permission keeps the switch off and shows a plain line with Open Settings.
  - Scene phase: `.active` cancels nudges and saves `lastOpen`; `.background` refreshes the user's reminders and sets the nudges again from now. `AppModel` init takes `scheduler` (default `NotificationReminderScheduler`) for tests, and `deleteAllData` calls `forgetReminders()`. `AppModel.swift` was edited for those stored properties and the delete hook even though it wasn't in the phase's file list.

- 2026-12-18 P34: Learn tab and coach mode. Choices behind it:
  - `lessons.json` lives in `Sources/Resources/` (app bundle) and is loaded once by `LessonCatalogLoader`; `LessonCatalog.problems()` checks order, 150-word limit, 3 options, one answer, kebab ids, banned words and the tokens `{protein}`, `{calories}`, `{weightUnit}`. Kit tests read the file from the repo path like BrandedTests.
  - Progress is one `LearningRecord` row with an encoded `LearningProgress` (`readLessons` dates, `answers` oldest first, weekly card week). Coach mode is `UserDefaults` `coachMode`, default Guided; delete all data removes both.
  - Weekly card: first unread lesson, at most once per calendar week, recorded when Today shows it, and skipped if a lesson was read that week.
  - `LearnView` opens as a sheet from Today's quiet Learn row and weekly card (RootView unchanged). Learn shows the advisor's quiet offer; the user accepts or taps Not now.
  - Shared mode shows calories and protein as a range (5% each side, rounded out to 5 g or 50 kcal; 160 g gives "about 150 to 170 g") plus a quiet note. Independent mode hides Eat's bars behind "Show today's targets" and the hero shows no number. Targets never change.
- 2026-12-17 P32: Milestone 7 design is plan 2.14. Choices behind it:
  - The app never speeds past safe limits to meet an event date; it shows the reachable weight and offers to move the date, change the goal weight or keep the plan.
  - Coach mode (Guided, Shared, Independent) only changes wording and what is shown first; the app suggests the next level and the user accepts. Targets and limits never change.
  - Reminders are local only, off by default; 3/10/30-day nudges are rescheduled when the app goes to the background and cancelled on open.
  - Hero photos are Kal's to supply; the app falls back to the gradient. A build session never downloads pictures.

- 2026-12-18 P36: Hero photos. `HeroImage` in `Sources/DesignSystem/` maps the four screens and eight workout types to 12 unique `hero-<name>` asset names; `DayKind` maps to push, pull, legs, upper, lower or fullbody, and nil to rest. `HeroHeader` takes `imageName` plus an optional `fallbackImageName` and shows the first bundled photo with the dark overlay, else the gradient. Today and Train prefer the next workout's photo (active workout first on Train) and fall back to `hero-today`/`hero-train`; Eat and Progress use their screen photo. `HeroPhotos.xcassets` is an empty catalog and `Sources/Resources/Photos/CREDITS.md` has a row for every name for Kal to fill in.

- 2026-12-18 P37: Polish pass. `scaledFont(size:weight:)` in `Sources/DesignSystem/Fonts.swift` scales every system font with Dynamic Type; only the lone dash placeholder in `FoodText` is exempt in `CopyTests`. Reduce Motion respected in buttons, onboarding steps, cards and progress bars. Checklist and fixes are in `state/polish-checklist.md`.

- 2026-12-18 P38: `Sources/PrivacyInfo.xcprivacy` (no tracking, Other Data not linked, UserDefaults CA92.1), `legal/app-store-privacy.md` (label answers), `state/testflight-readiness.md` (Kal's pre-upload list). Not built: the manifest is a plain resource file and project generation includes it.

## Known issues
- Right after the phone starts, the first described meal can fail with "Couldn't read that" (seen once in the simulator). Tapping Find foods again works.
- A goal change also clears the weekly calorie correction, so Maintain starts again from the estimate until the weekly check has new data.
- iOS 27 lets people share only the past 30 days of Health data. NuMacro works with that, with less history.
- The "no change" line is flat for now. Using the pre-app Health trend (plan 2.4) needs a sensible cap first, or a short trend gets stretched over a year.
- Without food logs, after a calorie change the 14-day rate still includes a week of old data, so two changes in a row can overshoot slightly. Steps are small (100 to 150 kcal).
