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
