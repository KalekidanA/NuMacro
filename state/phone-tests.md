# Phone tests for Kal

Things to check on the iPhone. The AI adds items here when it can't check them itself. Tick what works; anything wrong goes in `state/feedback.md`.

## To check
P08 to P13 checked by Kal on 2026-12-17: looks and works great.

Setup once: `xcodegen generate`, open `NuMacro.xcodeproj`, pick your Team under Signing & Capabilities, run on the iPhone. To keep the Team after the project is regenerated, put your Team ID in `DEVELOPMENT_TEAM` in `project.yml`.

- [x] P08: The app opens to a Today tab with a "Connect Apple Health" button.
- [x] P08: Tap it, allow everything. Your latest weight from Health shows on Today.
- [x] P08: Add a weight in the Health app, go back to NuMacro. The new weight shows.
- [x] P08: With NuMacro in the background, step on the smart scale. Open NuMacro: the weigh-in is already there.
- [x] P09: Today shows the hero with the fallback gradient and "TODAY" in Anton, one full-width orange button, and three stat tiles (Trend weight, Weigh-ins, Apple Health).
- [x] P09: Switch the iPhone between Light and Dark in Settings > Display & Brightness. Today's background, tiles and text change to match.
- [x] P10: Fresh install (or after Delete all data) opens onboarding with "Step 1 of 8" and a progress bar.
- [x] P10: Pick a goal, set a goal weight, then go forward and back. Your goal, pace and goal weight stay filled in.
- [x] P10: Enter height 175 cm: the caption shows about 5 ft 9 in. Enter a height and weight near BMI 18.5 with Lose fat: it offers Choose Maintain and stops Continue.
- [x] P10: On Health, tap Connect Apple Health and allow access. Empty About you fields fill from Health, filled body fat says "From Apple Health", and the scale tip shows.
- [x] P10: Type a body fat number on About you, then connect Health: your typed number is kept and says "Your own estimate".
- [x] P10: On Training, change experience, days, session length, equipment and daily activity, go back and forward: answers stay.
- [x] P11: On Limits, pick a couple of injuries and set a doctor calorie cap, go back and forward: answers stay. Enter a calorie minimum above the maximum: Continue shows the plain error.
- [x] P11: On Food, pick diet tags and allergens, add two liked foods and remove one, go back and forward: they stay.
- [x] P11: On Agreement, the I agree button is off until "I'm 18 or older" is on. Tap Read the Terms of Use: the full terms open in a sheet and Done closes it.
- [x] P11: On Summary, daily targets and a three-line weight chart show, and a low doctor calorie cap is respected in the targets.
- [x] P11: Tap Start my plan: you land on Today. Close and reopen the app: onboarding is skipped and Today shows.
- [x] P12: Today shows the hero with your goal and "Day X", the orange Log weight button, Calories and Protein tiles matching your onboarding Summary, Trend weight and a Coach note.
- [x] P12: Tap Log weight: the sheet opens with your trend weight pre-filled. Change it to today's reading and save: the sheet closes, Trend weight updates immediately and "Weighed in today" replaces the button.
- [x] P12: In the Log weight sheet, clear the field and tap Log weight: a plain error shows and the sheet stays open. Tap Cancel to close.
- [x] P12: With Apple Health disconnected (fresh install, skip it in onboarding), Today shows the Apple Health card. Tap Connect Apple Health and allow access: the card disappears.
- [x] P13: Progress tab shows the weight chart with three labeled lines (No change, Your pace, Full plan), logged weigh-ins as dots, and a legend with values for each.
- [x] P13: Log a weigh-in on Today, then open Progress: the new weigh-in shows as a dot and the legend's Logged weigh-ins value updates.
- [x] P13: Tap the gear button on Progress to open Settings. Switch Appearance between System, Light and Dark: the app changes right away and keeps the choice after closing Settings.
- [x] P13: Settings > Profile: change name, pace or goal weight and save: the summary updates. Change the goal: the plan restarts from today (Today shows Day 1) and the chart restarts.
- [x] P13: Settings > About: Terms of Use opens in a sheet and Done closes it. How NuMacro calculates shows the formulas.
- [x] P13: Settings > Delete all data shows the confirmation saying Apple Health data stays there. Confirm: the app returns to onboarding, and Apple Health still has your old weights.
- [x] Onboarding fix: on Goal, every choice card shows its whole description (Build muscle wraps to two full lines). Also try with a larger text size in iPhone Settings > Display & Brightness > Text Size.
- [x] Hero fix: on Today and Progress, the goal line under the big title shows in full, above the dark sheet.
- [x] Chart fix: on Progress, the orange fill stays inside the Weight path card (nothing below the legend or behind the tab bar), and the orange Your pace line is visible.
- [x] P13b: Delete all data to start onboarding again. Pick Lose fat or Build muscle: a Units control (lb, ft/in or kg, cm) shows above the goal weight, already set for your region. It shows again at the top of About you.
- [x] P13b: With lb, ft/in, type 5 ft 9 in and 165 lb. Switch to kg, cm (about 175.3 cm and 74.8 kg) and back: it shows 5 ft 9 in and 165 lb again.
- [x] P13b: Connect Apple Health in onboarding: empty height and weight fill in the unit you picked. Summary shows lb in the chart legend.
- [x] P13b: Today, the Log weight sheet and Progress (axis, dots and legend) all show lb.
- [x] P13b: Progress > gear > Units: switch to kg, cm. Today, Log weight, Progress and the goal weight in your profile show kg right away, and Day X doesn't change.
- [x] P13b: Log a weight in lb. Apple Health shows the same weight.
- [ ] P13c: Settings > Your answers shows rows for Goal, About you, Apple Health, Training, Limits and Food with summaries in your units.
- [ ] P13c: Settings > Your answers > About you: the weight field is hidden and the note says weight comes from weigh-ins.
- [ ] P13c: Settings > Your answers > Training: change daily activity and save. The calorie note shows old and new values, Today's Calories tile matches, and Day X doesn't change.
- [ ] P13c: Edit Training, Limits and Food and reopen them: the new answers stay.
- [ ] P13c: Settings > Your answers > Goal: change the goal and save. The confirmation "Changing your goal starts a new plan from today." shows, then Today shows Day 1.
- [ ] P14: Settings > Your answers > Goal: set a goal weight just past your trend weight (for Build muscle, a little above), then log weigh-ins on Today until the trend passes it. It needs weigh-ins on 3 different days since the plan started. Today shows "Goal reached" with your numbers.
- [ ] P14: Tap Keep going: the note goes away, and Day X and calories stay the same. It stays away after a relaunch.
- [ ] P14: On the note, tap Set a new goal: the Goal screen opens. A goal weight on the wrong side of today's weight is refused; a good one saves and the note goes away.
- [ ] P14: On the note, tap Switch to Maintain: Today shows Maintain, Day 1 and the calories the note promised.
- [ ] P19: Install over the current app (don't delete it first). It opens normally, and your profile, Day X and weigh-ins are still there. There is nothing new to see yet.
- [ ] P19b: The Train tab is between Today and Progress with a dumbbell icon. It shows your next workout, "Workout X of Y", and exercises with sets, reps and target loads in your units.
- [ ] P19b: The program fits your training days, equipment and injuries. Change training days in Settings > Your answers > Training: the Train tab updates.
- [ ] P19b: Tap an exercise on Train: the swap sheet shows its cue and safe replacements. Pick one: the exercise changes right away and is still there after closing and reopening the app.
- [ ] P19b: On Today, log a weigh-in: Start workout becomes the main button and opens the Train tab. Tap Start workout on Train: it shows the workout in progress with a Discard option that asks first.
- [ ] P19c: Tap Start workout: the workout logger opens full screen. Do a full workout to the summary: sets check off, the question after the last set of each exercise works (try Skip too), and the summary shows sets done, time and any records.
- [ ] P19c: Log a set, lock the phone during the rest, wait, and unlock: the rest timer shows the right time (or Rest done with a haptic). Try +30 s and Skip.
- [ ] P19c: Close the app mid-workout, reopen it and tap Continue workout: every set is still there and you pick up at the next set.
- [ ] P19c: Finish a workout, then start the next one: loads follow what you logged (and in lb, barbell and dumbbell targets are rounded to the nearest 5 lb).
- [ ] P19c: Open the exercise menu and tap This hurts: the line about stopping and getting medical help shows, and a replacement swaps for today only (not in the program).
- [ ] P20: Finish a workout with Apple Health connected. Apple asks once to allow saving workouts. Allow it: the workout shows in the Health or Fitness app as strength training with the right time. Workouts you finished earlier are added too.
- [ ] P20: Finish another workout: no question this time, and there is only one copy of each workout in Health.
- [ ] P20: Progress shows a Strength path card after a workout with weights. Tap the lift name to switch lifts. Loads are in your units.
- [ ] P20: In lb, log a barbell lift at 135 lb under the top of its rep range. Next time it still says 135 lb.
- [ ] P20: During a workout, open the exercise menu > This hurts > Skip this exercise today: the next exercise shows, and the program on Train doesn't change.
- [ ] P20: Change the load on the first set: the next sets keep it.
- [ ] P21c: Install the update over the current app (don't delete it first). Your profile, weigh-ins and workouts are all still there.
- [ ] P22: The Eat tab sits between Train and Progress with a fork and knife icon. It shows the hero with calories left, progress bars for calories, protein, carbs and fat, and the four meals.
- [ ] P22: Tap Log food and quick add a meal (try calories only, then all fields). A blank or too-high number shows a plain error. After saving, the entry shows under its meal with its calories, the meal sum adds up, and Eat and Today update.
- [ ] P22: Swipe an entry to delete: it disappears and an Undo row shows for 5 seconds. Tap Undo: the entry is back. Let another delete sit 5 seconds: the Undo row goes away.
- [ ] P22: The arrows on Eat open yesterday (shows "Yesterday" and yesterday's log, or the empty message). The forward arrow is off on Today. Close and reopen the app: logged food is still there.
- [ ] P22: On Today, the Calories and Protein tiles show what is left with the target in the caption. With no weigh-in, Log food is a quiet row under Log weight. After weighing in, Start workout is the main button and Log food stays quiet. After finishing a workout, Log food becomes the main button. Both Log food buttons open the Eat tab.
- [ ] P22b: On Eat, tap Log food: Add food opens with the keyboard up, the meal chips at the top, and Favorites then Recents before typing. Type "egg": common foods come first as you type; clearing the field brings Favorites and Recents back.
- [ ] P22b: Tap a search result: the portion sheet opens. Change the portion and quantity (try the steppers and typing): calories and macros change live. Tap the star, tap Log: the entry shows on Eat under the meal and the food appears in Favorites.
- [ ] P22b: On Add food, tap + on a recent row: it logs the last amount right away with a haptic and "Logged" (2 seconds). It shows on Eat.
- [ ] P22b: Close and reopen the app: favorites and recents are still there. Tap a favorite row and a recent row: the portion sheet starts at the default amount for a favorite and the last amount for a recent.
- [ ] P22b: Tap the star off a favorite: it leaves Favorites. Search "zzzz": "No match for ..." shows with Quick add and Create a food available. Tap Create a food: enter a name, serving 30 g and 120 kcal, save: the portion sheet opens showing about 400 kcal per 100 g, and the new food is found in search.
- [ ] P22b: Tap a logged food entry on Eat: the portion sheet opens with its amount and meal. Change the amount and meal, tap Save: the entry moves and its calories update. Tap a quick add entry: the quick add form opens filled in and Save updates it.
- [ ] P22b: Settings > About shows "Food data: USDA FoodData Central."
- [ ] P23: On Add food, tap Scan barcode and allow the camera. Point it at a packaged food barcode: it stops at once with a haptic and opens the portion sheet for that food. Log it.
- [ ] P23: Scan the same product again in Airplane Mode: it opens right away from the saved food with no network.
- [ ] P23: Turn camera access off for NuMacro in iPhone Settings (or tap Type the number): the camera screen offers Type the number. Type a wrong number: a plain error shows and the card stays open. Type the real digits: the food opens.
- [ ] P23: Scan a product with missing label data: the custom food form opens filled in with "Some values are missing. Check the label." Fill the blanks from the label and save; the portion sheet opens and a later scan in Airplane Mode finds it.
- [ ] P23: Scan a product that isn't in Open Food Facts (or type an unknown valid barcode): "Not in the database yet" shows. Tap Create a food, save it: the portion sheet opens, and a later scan in Airplane Mode finds it.
- [ ] P23: With Airplane Mode on and a never-scanned barcode: "Can't look this up offline" shows with Try again and Quick add.
- [ ] P23: Add an allergen (for example milk) in Settings > Your answers > Food, then open a scanned food that contains it: the portion sheet shows "Contains milk". A food without allergen data shows no such line.
- [ ] P23: Settings > About shows the Open Food Facts credit linking to openfoodfacts.org and the line that a scan sends only the barcode number.
- [ ] P24: After 10 or more days of logged food (within 14) and 4 weigh-ins in the last 7 days, the coach note on Today says whether you burn more or less than estimated, or that your results match the estimate, and the calorie target matches it.
- [ ] P24: After 7 or more full days of logged food, the "Your pace" line on Progress reflects days near your calories as well as workouts.
- [ ] P24: Settings > How NuMacro calculates explains the weekly check with and without food logs.
- [ ] P24b: With Apple Intelligence on, open Eat > Log food: "Describe it" is next to Scan barcode. Type "two eggs, a slice of toast and 200 ml oat milk" and tap Find foods: the foods show with amounts and calories, and nothing is logged yet.
- [ ] P24b: Change one amount, use the ... menu to replace one food and remove another, then tap Log: only the foods in the list show on Eat, under the chosen meal.
- [ ] P24b: Describe a meal with the microphone on the keyboard. Also type something that isn't food: "Couldn't read that. Try search instead." shows.
- [ ] P24b: On a phone without Apple Intelligence (or with it turned off in iPhone Settings), "Describe it" isn't there and everything else works.
- [ ] P25: After a full week with 4 or more weigh-ins (and, if logging food, 5 or more logged days), Today shows a quiet "Your week is ready" card under the main action, never the orange button. Tap it: the check-in opens with "Week X", what you did, calories before and after, and one sentence on why.
- [ ] P25: With fewer than 5 logged days, the check-in shows "Log food on 5 or more days and your calories adapt to what you really eat." No missed-day counts appear.
- [ ] P25: Tap Continue: the check-in closes and the card on Today is gone, including after closing and reopening the app.
- [ ] P25: Progress shows a Weekly check card with the newest calorie change (for example "2,200 → 2,300 kcal") and its reason, in your units for weight change on the check-in.
- [ ] P26: On Eat, quick add 1,250 kcal, then tap the entry: the field says 1250. Tap Save: it is still 1,250 kcal.
- [ ] P26: Leave NuMacro open on Eat in the evening and open it the next morning: Eat shows Today, not yesterday.
- [ ] P26: Search "egg", "bread" and "rice" in Add food: the plain food comes first (Egg, boiled; Bread; Rice).
- [ ] P26b: On Train, every exercise row starts with a placeholder icon. Tap a row: the exercise card opens with the name, muscle and load type, Start and End placeholder images with their labels, the cue, Swap exercise and Done.
- [ ] P26b: On the card, tap Swap exercise: the swap sheet opens. Tap Done on the card: it closes. On Train, the swap button at the end of the row still opens the swap sheet directly.
- [ ] P26b: Open "Other days" and tap an exercise: the card opens without a Swap exercise button. Expand and collapse still work.
- [ ] P26b: During a workout, tap the exercise name or the small info icon next to it: the card opens without Swap exercise. Sets, the rest timer and the menu still work.
- [x] P27b: Install the update over the current app (don't delete it first). It opens normally, and your profile, weigh-ins, workouts and food are still there. There is nothing new to see yet.
- [x] P27c: On Eat, Log and Plan sit in a segmented control under the hero, with Log open first.
- [x] P27c: Open Plan: four cards show breakfast, lunch, dinner and snack with the recipe name, calories, protein and minutes, and the main button says "Log breakfast". Tap it: breakfast gets a checkmark and "Logged", the button changes to "Log lunch", and the meal shows on Log and Today.
- [x] P27c: On Plan, tap the right arrow: a later day this week shows no main button, and the right arrow is off on the last day of the week. The left arrow is off on Today.
- [x] P27c: On Plan, tap a card: the recipe sheet shows amounts per ingredient (for example "3 eggs" or "150 g", or oz when you use lb), then the numbered steps, and Done closes it.
- [x] P27c: On Plan, tap Swap on dinner: up to 5 choices show with calories and protein. Tap one: the sheet closes and the new dinner shows. Close and reopen the app: the swap is still there.
- [x] P27c: Add an allergy in Settings > Your answers > Food, then reopen Plan: no meal shown contains it, and recipes show "Check labels for your allergies." With halal or kosher selected and a meat meal open, the recipe sheet says to choose certified meat.
- [x] P28: On Eat > Plan, two quiet rows show below the meals: "Grocery list" and "Cook ahead".
- [x] P28: Open Grocery list: items are grouped by aisle (Produce, Meat and fish, and so on), with amounts like "2 cans", "9 eggs", "450 g" or "1.3 kg" (or lb when your units are lb). Staples like olive oil are last under "Check you have" with no amount.
- [x] P28: Tick a couple of items: each gets a light haptic and dims in place, and the "X of Y" line and bar move. Close and reopen the app: the ticks stay.
- [x] P28: Tick every item: "Everything is ticked." shows. Tap Share list and send it to Notes or Messages: a plain text list with aisles and amounts arrives.
- [x] P28: Open Cook ahead: each batch shows its recipe, the cook day, the days it covers and the total amount of each ingredient. An empty week says "Nothing to cook ahead this week."
- [x] P28: Log a planned meal on Plan, then reopen Grocery list and Cook ahead: that meal's ingredients are left out of both.
- [ ] P29: After 5 logged days low on protein, Today shows the protein tip under the coach note with a food you eat. The tip card has no button, isn't orange, and isn't shown on a day the weekly check-in card shows. After closing and reopening the app the same day it is still there; the next day that kind rests for 7 days.
- [ ] P30d: Progress shows a Body scans card with "Add scan". Tap Add scan > Choose a PDF and pick a body scan report PDF: a spinner shows "Reading your report on this phone", then the confirm screen opens. Check each field against the paper.
- [ ] P30d: Add scan > Choose a photo and pick a photo of a report: same confirm screen. Edit a wrong value (or clear one): the row updates, warnings update as you type, and "Save scan" stays off until the numbers are valid and add up.
- [ ] P30d: With numbers that don't add up (for example weight 80, lean 60, fat 30), "These numbers don't add up. Check them against your report." shows and "Save scan" is off until you edit or clear a field.
- [ ] P30d: Save a scan with body fat: Progress shows the newest scan's body fat, lean mass, fat mass and date. With a second scan a small body fat line shows. Today's calorie target changes and Settings > Your answers > About you shows the new body fat.
- [ ] P30d: Turn on "Also log this weight" before saving: the scan's weight shows in the weigh-in log. With it off, no weight is added.
- [ ] P30d: Delete the scan from Progress > Body scans > All scans: it asks first, then the scan is gone and the card updates. If it set your body fat, the profile goes back to the older scan or keeps the number as your own estimate.
- [ ] P30d: In Airplane Mode, import a PDF and a photo and type numbers by hand: everything works offline.
- [ ] P30d: Add scan > Type the numbers: the confirm screen opens empty with "Type the numbers from your report". "Save scan" stays off until body fat, lean mass or weight is filled in.
- [ ] P30d: Settings > Your answers > About you has a quiet "Import from a report" row that opens the same add scan screen.
- [ ] P30d: With camera access off for NuMacro (or in the simulator), "Scan with camera" is hidden on Add scan. On the iPhone with camera access on, Scan with camera opens the document camera and reads the pages.
- [ ] P31: In Settings > Your answers > Limits, set a sodium limit (for example 1,500 mg). Open Eat > Plan and a recipe: if the day's plan is over the limit, the recipe sheet shows "Higher in sodium than your limit." Open a food in Add food whose portion is over 40% of the limit: a quiet line "Uses about X% of your sodium limit" shows under the macros; a low-sodium food shows no line.
- [ ] P31e: On Add food, search "cheerios" and "chobani": branded results show with the USDA source under the brand.
- [ ] P31e: Scan a boxed product in Airplane Mode: it is found right away from the branded list (or the saved food if scanned before).
- [ ] P31e: Search "chicken breast": the bundled food comes first.
- [ ] P31e: Open Settings > General > iPhone Storage on the iPhone and write down the NuMacro app size.
- [ ] P31f (Kal task before the phone test): In the CloudKit dashboard for your Apple Developer account, create container `iCloud.com.upbeamtech.numacro`, then record types `SharedFood` (fields: barcode, name, brand, kcal, protein, carbs, fat, fiber, sugar, saturatedFat, sodiumMg, servingGrams, servingLabel, isLiquid, confirmations, reports, hidden, contentHash; `barcode` queryable) and `SharedFoodVote` (fields: foodRecordName, kind, deviceDay; `foodRecordName` queryable). Allow public read and create for all signed-in users, then deploy the schema to Production. There are no shared-food screens to test yet.

- [ ] P31g: With shared foods off, scan an unknown product whose barcode is not in the branded list: it only asks Open Food Facts, and no Community food appears.
- [ ] P31g: Settings > Privacy > Shared foods has the switch and the plain explanation. Turn it on. Save a custom food with a barcode (from an incomplete scan) with "Share this food" on: it is shared. Turn the switch off and check the explanation says past shares stay public.
- [ ] P31g: Delete the app, reinstall and set up again with shared foods on. Scan the same barcode: it opens the Community confirm screen ("These numbers were added by NuMacro users. Check the label before you log.") with Log, "This matches the label", Fix numbers and Report. Tap "This matches the label" once and see the thanks line; reopen the sheet and it still says confirmed.
- [ ] P31g: From the Community confirm screen tap Fix numbers, change a value and save: the food opens in the portion sheet as Yours, and the corrected version is shared when the switch is on.
- [ ] P31g: Report the shared food from 3 devices or accounts (or ask Kal to set `hidden` to 1 in the CloudKit dashboard): it disappears from scans.
- [ ] P31g: In Airplane Mode, scan a known product and log food: logging still works and votes show a quiet line when they can't be sent.

- [ ] P33: In Settings > Your answers > Goal, turn on "Add an event date", name it (for example "Sam's wedding") and set it 45 days ahead. Save: Today shows "45 days to Sam's wedding" under the hero, and Progress shows a small marker with the name on the last week of the weight chart.
- [ ] P33: Set an event date 14 days ahead with a goal weight that needs longer. Today and the onboarding Summary show a quiet card with the reachable weight and the choices Move the date, Change the goal weight and Keep the plan. Tap Keep the plan: the card rests. Progress shows the event marker.
- [ ] P33: Change only the event name in Settings > Your answers > Goal and save: Today still shows the same Day X (the plan didn't restart) and the new name in the countdown.
- [ ] P33: With an event date in the past (set the phone date forward past it), Today shows the Event day card with Switch to Maintain, Set a new goal and Keep going.

- [ ] P34: Open Today, scroll to the quiet Learn row and open Learn: all 12 lessons show with "0 of 12 lessons read". Open "Read a food label", tap "I've read this", answer a check (try a wrong answer): the reason shows after the answer with no harsh words, and the lesson shows a checkmark in the list. Close and reopen the app: it is still read.
- [ ] P34: Read 6 lessons and answer enough checks right: a quiet "Ready for Shared mode?" card shows on Learn. Leave it or tap Not now: the mode stays Guided. Tap "Try Shared mode": Settings > Coaching shows Shared, and Eat shows ranges like "about 150 to 170 g" for calories and protein with the quiet Shared note. The calorie and protein numbers stay the same.
- [ ] P34: In Settings > Coaching switch to Independent: Eat hides the bars behind "Show today's targets" and the hero says "Your log for today." Tap it and the bars appear. Switch back to Guided: exact targets show again.
- [ ] P34: Delete all data: coach mode returns to Guided and Learn shows "0 of 12 lessons read", and the weekly lesson card shows again.
- [ ] P34: On Today, the weekly lesson card shows once. Close and reopen the app in the same week: the card is gone and only the Learn row shows. Next week it shows again for the next unread lesson.

- [ ] P35: Settings > Reminders shows switches for Weigh-in, Workout days, Breakfast, Lunch and Dinner, all off with no reminders scheduled. Open Reminders: no permission prompt appears until you switch one on.
- [ ] P35: Switch on Weigh-in and allow notifications. Set its time 2 minutes ahead and lock the phone: the weigh-in reminder arrives. Switch it off: no further reminders.
- [ ] P35: Switch on Workout days: the row shows the weekdays of your plan's training days (for example Mon, Wed, Fri for 3 days). Change your training days in Settings > Your answers > Training, put the app in the background and back: the weekday list and scheduled days update.
- [ ] P35: Turn NuMacro notifications off in iPhone Settings > Notifications, then open Settings > Reminders and switch a reminder on: it stays off and a plain line with "Open Settings" shows; tapping it opens NuMacro's notification settings.
- [ ] P35: For the nudge test, in `NuMacroKit/Sources/NuMacroKit/Reminders/NudgePlan.swift` set `debugDelayMinutes` to `[1, 2, 3]`, rebuild in Debug (remember to set it back to `nil` afterwards). With at least one reminder switched on (so notifications are allowed), send the app to the background and lock the phone: three nudges arrive at 1, 2 and 3 minutes, then none more. Set it back to `nil` after the test.
- [ ] P35: Open the app after a background: the pending nudges are cleared (no further nudges arrive). With Delete all data: all reminders are cancelled and Settings > Reminders shows every switch off.

- [ ] P36 (Kal task): add licensed pictures to `Sources/Resources/HeroPhotos.xcassets` under the listed names (one image set per name, for example `hero-push`) and fill in `Sources/Resources/Photos/CREDITS.md` with photographer, source link and license. A build session never downloads pictures.
- [ ] P36: With the pictures added, open Today, Train, Eat and Progress in light and dark: each hero shows its photo with the dark overlay and the headline and subtitle are readable. With a picture missing (or all missing), the hero shows the gradient as before. On Today and Train the hero matches the next workout (Push, Pull, Legs, Upper, Lower, Full Body), and the rest photo shows when there is no next workout.

- [ ] P37: Set text size to the largest accessibility size (Settings > Accessibility > Display & Text Size > Larger Text) and open every tab: Today, Train, Eat (Log and Plan), Progress, Learn and Settings. No text is cut off; cards grow to fit.
- [ ] P37: Turn on VoiceOver and swipe through Today: the hero reads as one item, the primary action is clear, tiles read label and value, the weekly check-in card and log food row are buttons, and decorative icons are not read.
- [ ] P37: Turn on Reduce Motion (Settings > Accessibility > Motion): onboarding steps, progress bars and card expand/collapse change without spring animation.

- [ ] P38 (Kal task): follow `state/testflight-readiness.md` before the first upload: team ID, CloudKit production schema, privacy policy placeholders and hosting, App Store Connect privacy answers from `legal/app-store-privacy.md`. After an Archive build, check Xcode's Privacy Report shows the manifest.

- [ ] P40: Open tools/exercise-figure/review/batch-00.jpg on GitHub and check the figure, the orange highlights and the 3 poses. Write anything that looks wrong in state/feedback.md.
- [ ] P45: Open tools/exercise-figure/review/batch-03.jpg on GitHub and check the 19 start and end poses (incline presses, overhead presses, rows). Write anything that looks wrong in state/feedback.md.
- [ ] P41b: Open tools/exercise-figure/review/bodymaps.jpg on GitHub. Do the muscle shapes look like a real anatomy chart? Write what to change in state/feedback.md.
- [ ] P40b: Open tools/exercise-figure/review/figure.jpg on GitHub. If the figure looks right, run autobuild with --go (P40c re-renders all men's images). If not, write what to change in state/feedback.md.
- [ ] P40d: Open tools/exercise-figure/review/figure.jpg on GitHub (male and female: front, 3/4, side, back, close-up). If the figure looks right, run autobuild with --go (P40c re-renders all men's images). If not, write what to change in state/feedback.md.

- [ ] P54: Open Train, tap an exercise, then tap the Start/End pictures: the How to do it sheet shows 01 and 02 side by side, the cue, and Muscles worked with front and back maps coloured orange and peach for the right muscles, plus the legend. Done closes it. Works in light and dark and at large text size.

- [ ] P55: Finish a workout, then open Progress: the "This week's muscles" card shows the front and back map with the trained muscles coloured by level, the Light, Building, On target and Above legend, and up to 3 calm lines. Open Today's "This week's muscles" quiet row: the same card opens in a sheet. Open it on a Monday before training: the map is grey and says "Your first workout this week will show up here."

- [ ] P65: Open the app from cold: the loading spinner shows for a moment, then Today appears with your data (not onboarding) and Apple Health sync still runs. Open each tab: no visible change in behavior.
- [ ] P65: Open Add food and type in search: results update as you type from the first or second letter. Favorites and recents show right away, and one-tap plus still logs.
- [ ] P65: Open Eat on a day more than 60 days ago (or scroll back to a very old day): the day's food shows after a brief moment, editing and deleting still work.
- [ ] P65: Open Plan > Grocery list and tick items: ticks move instantly with no rebuild stutter; untick works and ticks persist after closing and reopening the app.
- [ ] P65: Open Train and expand Other days: rows load when tapped and the target sets/reps/load match before. Start a workout and log sets: targets and progress update as before.
- [ ] P65: Open Progress: weight path, strength path, weekly muscles and check-in all match before; no flicker on tab switch. On Today, the check-in card and Tip still show when they should.
- [ ] P65: Open Train > exercise > How to do it and Muscles worked maps: pictures are sharp on the device, and heroes look the same as before. Open Terms of Use in Settings > About: it still shows.
- [ ] P65: Open a meal's recipe sheet from Plan on today and another day: the sodium over-limit line still appears on the right day.

- [ ] P66: With Reduce Motion off, open and close sheets (Log weight, Add food, Portion, Quick add), switch Eat Log/Plan and expand Other days on Train: changes animate with quick springs, not jumps. Turn Reduce Motion on: the same changes fade only, no scale or bounce.
- [ ] P66: Log a weight, log a food, log a set, save a scan and tap Continue on the weekly check-in: each gives a success haptic. Steppers on the workout logger and portion sheet and picked chips/segmented controls give a light selection click.
- [ ] P66: Finish a workout with a new personal record: the record card flashes orange briefly with a heavy haptic, and the checkmark bounces. With Reduce Motion on, the flash fades with no bounce.
- [ ] P66: Watch numbers change on Today (calories/protein left, trend weight), Portion sheet calories/macros, rest timer and grocery progress: digits roll instead of swapping instantly.
- [ ] P66: Double-tap Save/Log on the portion, quick add, custom food, plan log, swap, scan and settings edit screens: each saves once. Buttons dim while saving.

- [ ] P67: On Today, the one main orange button follows the order: Log weight before today's weigh-in, then Start workout after weighing in, then Log food after finishing a workout, then "You're set for today" once your calorie target is met. The goal-reached card still owns the main slot when it shows.
- [ ] P67: Tap Log weight: the sheet opens full height with your last weigh-in pre-filled and the number pad up. The Log weight button sits above the keyboard, Done closes the keyboard, and one tap on Log weight saves it (2 taps from Today).
- [ ] P67: Tap the Calories, Protein and Trend weight tiles: each opens a short note with one sentence on how that number was set (the Calories note names the weekly check reason and offset once there is one). Done closes it.
- [ ] P67: Tap the weekly check-in card on Today: one screen shows a headline of what changed, Before and Now, the reason, and one Continue button.
- [ ] P67: Leave Today open across midnight (or change the phone's time zone while the app is open): the day number and weigh-in state refresh for the new day when the app comes back or the day rolls over.
- [ ] P67: Turn off NuMacro's Health access for weight in iPhone Settings: connecting on Today shows the access-off line with Open Settings and does not say Connected. With Health connected and no weigh-ins read yet, Today shows a calm line that no weigh-ins came through with Open Settings; it goes away once a weigh-in arrives.

- [ ] P68: On Today tap Log food: Add food opens straight away with favorites and recents visible before typing. Tap + on a recent food: it logs in 2 taps, a "Logged ... Undo" row shows (on Eat it shows after logging from Add food), and Undo removes it.
- [ ] P68: On Add food search "egg": foods whose names start with "egg" come first, then foods you logged before, then common foods, then branded ones. After logging a food once, search for it again: it ranks above other common foods of the same match.
- [ ] P68: Log a food with a cup or egg portion, then log it again: the portion sheet starts on the portion you used last time. A food you haven't logged (for example raw bacon) starts on a natural unit (slice, cup) before grams.
- [ ] P68: Scan a known barcode: Add food goes straight to the portion sheet. Scan an unknown valid barcode: "Not in the database yet" offers Create a food and Quick add. Quick add it, then scan the same barcode again: it opens the portion sheet for the saved food.
- [ ] P68: On Add food, tap Type the number on the scanner: the field is focused, the number pad has Done above it, and Look up and Cancel stay above the keyboard.
- [ ] P68: Log food from the portion sheet, Quick add and Describe it: Eat shows "Logged ..." with Undo for 5 seconds, and Undo removes what was logged. Edit a logged food, tap Delete entry: it returns to Eat with "Deleted ..." and Undo.
- [ ] P68: On Eat swipe a logged food left and delete it: Undo puts it back. Tap a logged food: the portion sheet opens to change the portion or meal.
- [ ] P68: Search for something with no match: the no-match state has a Create a food button that opens the custom food form.
- [ ] P68: On Add food tap + on a recent food twice quickly: it logs once. The Logged row has Undo and clears after 5 seconds.
- [ ] P68: Leave Eat open across midnight (or change the phone time zone while the app is open): the food day moves to the new day and does not stay on yesterday.

- [ ] P69: On Eat > Plan tap the main Log lunch button: the meal gets its checkmark and "Logged" and a "Logged lunch · Undo" row shows for 5 seconds. Tap Undo: the meal is unlogged again on Plan and gone from Log.
- [ ] P69: On Plan tap Swap on a meal: three to five options show, each with its calories, protein and how it differs from the meal it replaces (for example "150 kcal more · 4 g protein more" or "Same calories"). Tap one: it swaps in one tap and closes.
- [ ] P69: Open Grocery list and tick an item: it dims and moves to the bottom of its aisle, and the aisle header shows its own count (for example "1 of 5"). Change your calories or swap a meal, then reopen the list: ticks that are still on the list stay ticked.
- [ ] P69: Open Cook ahead: each batch shows its cook day, days covered, about how many minutes it takes, the amounts, then the numbered steps in cooking order.
- [ ] P69: Open a meal's recipe from Plan: the header shows the day and meal (for example "Today · Lunch"). Use minus and plus on Portions: the ingredient amounts and the calories and protein scale live from the planned portion, back to 1 portion by default.
- [ ] P69: Open Plan, Grocery list, Cook ahead and a recipe in light and dark and at the largest text size: no cut-off text, and the plan week is only saved by the screen's task (no swipe or flicker on open).

- [ ] P70: On Today tap Start workout: the workout logger opens straight away (no extra tap on Train). Tick the set's checkmark: the set is saved in one tap and the rest timer starts. Tap a set value (load or reps): a stepper opens; minus and plus change load by the exercise step (2.5 kg or 5 lb) and reps by 1.
- [ ] P70: Tap a logged set on the logger: the Edit set sheet opens. Change reps or load with the steppers and Save: the row updates. Delete set: the set is removed and a "Set removed / Undo" row shows for 5 seconds; Undo puts it back in the same place.
- [ ] P70: Double-tap the tick quickly: only one set is logged. Tap Finish with no sets logged: "Discard this workout?" asks first. Log one set and tap Finish: "Finish this workout?" asks before finishing early. Finish after every planned set: the summary shows sets, time, volume (load times reps) and any records before Done.
- [ ] P70: Tick the last set of an exercise: the logger moves to the next exercise and the "How many more could you do?" prompt shows as a small card below. Log the next exercise's first set while the prompt shows: it works. Answer or Skip the prompt: the next load updates.
- [ ] P70: Start a workout, log a set, and close the app (or restart the phone). Reopen Train > Continue workout: the same exercise, logged sets, inputs, rest timer and RIR prompt return. Background the app while resting: a "Rest done" notification arrives at 0. Skip or finish: the notification is cancelled.
- [ ] P70: Swap an exercise in the running workout after logging a set: the old sets stay in the workout and show in the final summary sets count.

- [ ] P71: Start onboarding, pick a goal and fill About you, then swipe the app away (or restart the phone) and reopen it: onboarding resumes on the same step with every answer kept. Finish or Delete all data: onboarding starts fresh at step 1 next time.
- [ ] P71: On Health, Training, Limits and Food, tap Skip at the top right: it moves to the next step using the defaults. Goal, About you and Agreement have no Skip.
- [ ] P71: On Progress, tap or drag on the weight chart: a card shows either the nearest weigh-in's date and weight, or the week with Your pace, Full plan and No change values. Do the same on the Strength chart: a session shows its week and value.
- [ ] P71: With no weigh-ins yet, Progress says logged weigh-ins will show as dots as you add them. Open Learn: the progress bar and "X of 12 lessons read" update after marking a lesson read, finished lessons show a checkmark and "Read", and after all 12 it says all lessons are read.
- [ ] P71: On Add scan, choose a PDF or photo with several pages and tap Cancel reading while it reads: the spinner stops and you return to the report choices without the sheet closing. Report dates in the future can't be picked; a report dated tomorrow shows today.
- [ ] P71: On the body scan confirm screen, a worked-out body fat (from weight and fat mass) and any field it couldn't read show an orange border and label. Fixing the number removes the highlight.
- [ ] P71: In Settings > Your answers, open Training and Limits: the answers show right away with no blank frame. Switch Units in Settings and check Today, Train, Eat and Progress: numbers change at once and Day X stays the same. Switch Appearance: the app changes at once.
- [ ] P71: In Settings > Reminders, tap a reminder switch on and off very quickly while the permission question is up: after allowing, the reminder is off and no notification is scheduled. Delete all data, then check on Today and in Add food: the event card and the shared foods opt-in question behave like a fresh install.
