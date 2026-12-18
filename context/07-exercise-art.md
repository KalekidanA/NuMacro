# 07 Exercise art: 3D figure, poses and body maps

Read this for any phase in Milestone 8. The tools live in `tools/exercise-figure/`; run everything through `tools/exercise-figure/fig.sh` from the project root.

## Order
Part A of Milestone 8 is men only: use `--sex male` for every check, render and sheet. Part B adds the women's version through `"female"` override blocks in the same pose files.

## What we make
- For each of the 150 exercises in `NuMacroKit/Sources/NuMacroKit/Resources/exercises.json`, and for both figures (male, female): `<id>-start`, `<id>-end` and `<id>-icon`, 720 x 720 PNG, transparent background, under 150 KB each.
- Body maps per figure: front and back standing views, one grey base image plus one white mask per muscle group, so the app can colour any muscle in any colour.
- Look: light grey anatomy figure, black fitted shorts (female also a black sports top), bare feet, black equipment. The exercise's primary muscle is orange `#FF5A1F` and secondary muscles are pale peach. Same camera, lens and light in every image; start and end line up exactly.

## The figures
Built from MakeHuman (CC0, see `tools/exercise-figure/LICENSE-MAKEHUMAN-ASSETS.md`) by `fig.sh build` into `build/male.blend` and `build/female.blend`. `mh.py` sets the body shape, `masks.py` sculpts the muscles and writes the muscle-group masks, `dress.py` makes the shorts, top, hair and eyes. Do not change these files in a pose phase.

## Poses (the main job)
One file per exercise: `tools/exercise-figure/poses/<id>.json`. Read `posing.py` (top comment) and `props.py` (top comment) for every field. The three finished examples are the best guide:
- `barbell-back-squat.json`: standing, barbell on the back, hands on the bar.
- `push-up.json`: on the floor, flat hands, toes, and a `"female"` override block.
- `one-arm-dumbbell-row.json`: bench, knee and hand on the bench, dumbbell in one hand.

Rules:
1. Coordinates are metres. The figure faces -Y, its left is +X, floor is z = 0. Get real sizes with `fig.sh marks` (shoulder, hip, arm and leg lengths for both figures).
2. Standing poses: `"root": {"rel": "stand", "off": [dx, dy, dz]}` so they fit both figures.
3. Planted feet: `"floor": [x, y]`. Hands on equipment: `{"rel": "<prop>", "off": [...]}` or a prop anchor such as `bench.top`.
4. `facing` turns the whole scene toward the camera (degrees). Pick the angle that shows the movement best: side-on (60 to 90) for squats, hinges, rows, push-ups and curls; about 30 for presses and raises seen from the front; 180 minus that for back-facing moves. Use the same facing for start and end. `frame_z` moves the camera up or down (about 1.0 standing, 0.6 to 0.8 lying or on the floor).
5. `start` is the position before the effort, `end` the hardest point (bottom of a squat, top of a curl). `icon` names the clearer of the two.
6. If the female figure misses by a little, add a `"female"` block with only the values that change (see `push-up.json`). Never make a separate female file.
7. Machines with no ready-made prop are built from `box`, `cyl`, `bar`, `bench`, `tower` and `cable` parts at real sizes (seat about 0.45 m high, pads 0.06 m thick, frame tubes 0.05 to 0.08 m).

## The check (no pictures needed)
`fig.sh check --sex male --ids a,b,c` (Part B: `--sex female`) poses each exercise and reports problems in plain words, for example `end: left toes goes 27 mm below the floor`, `hand L is 20 mm out of reach`, `left shin sinks into equipment at (0.17, 0.2, 0.42)`, `out of frame`, `start and end look the same`. It takes about a second per exercise. Fix the pose file and run it again until every exercise prints `OK`. Typical fixes: raise the contact point a few centimetres, move the root closer, change `frame_z`, or add a `female` override.

## Rendering
`fig.sh render --sex male --batch N --skip-done` renders the start, end and icon images into `build/renders/<sex>/` and stops at the first error for that exercise. Renders take a while: run it as `timeout 540 tools/exercise-figure/fig.sh render ... --skip-done` and repeat the same command until it prints `0 failed` and no exercise is left to render (`--skip-done` resumes). `--force` renders even with errors (only for looking at a problem); `SAMPLES=16 ... --res 360` makes a fast draft.

## Review
`fig.sh sheet --batch N --sex male` writes `tools/exercise-figure/review/batch-NN.jpg` (each exercise: start and end on white, name under each; `--sex female` writes `batch-NN-female.jpg`). Commit it; Kal looks at it on his phone on GitHub. Claude review phases also open these sheets.

## Body maps (drawn SVGs, P41b)
Body maps are anatomy drawings, not 3D renders. `tools/exercise-figure/bodymap/draw.py` holds the left half of each muscle as a list of points and writes `male-front.svg` and `male-back.svg` (mirrored for the right half). Female drawings (P59) reuse the same script with reshaped points.
- One `<path>` per muscle: `id="<group>--<muscle>-<L|R>"`, `class` = one of the 10 app groups or `none`. Front view: the viewer's left is the figure's right.
- Edit the points in `draw.py`, run `python3 bodymap/draw.py`, then `fig.sh maps --sex male` (needs `brew install librsvg`). It writes `build/maps/musclemap-<sex>-<view>[-<group>].png` and `maps.json`, and `review/bodymaps.jpg`. Empty masks are not written.
- Style: grey radial fill, thin fibre hatch per muscle, white lines between muscles, soft grey outline, no colour in the source. Never trace any existing chart.

## Never
- Copy or trace any existing illustration or image library.
- Commit `build/` or `vendor/` (they are in `.gitignore`); commit only pose files, tools, review sheets and the exported app assets.

## Figure detail (P40b)
- Male: muscle 1.0, weight 0.2, all muscle targets at 1.0. Female: muscle 0.85, weight 0.3, wider hips. Muscle heights are 1.5x (male) and 0.78x (female) of the old values; grooves are narrower and deeper.
- `masks.paint` subdivides 3 times before sculpting and writes two extra attributes: `fibre` (distance across the muscle in 3 mm steps) and `fmask` (1 inside a muscle). `shading.skin_mat` turns them into fine fibre-line bumps, plus pore noise, more subsurface and cavity darkening.
- Head: eyebrows (`hair_brow_L/R`) are dark bars bone-parented to the head. Shorts have a waistband shell (`cloth_band`).
- Not done in this pass (small gains, many render rounds): textured hair, knurling and bench stitching. Muscle shapes are still separate ellipsoids, so a close-up looks like pills on skin; use the drawn SVG body maps for anatomy views.
- Build time: `fig.sh build` about 25 s; one pose render about 50 s (was about 30 s).

## Review rules (P44)
- Thin props (dowel, band, rope) need radius 0.014 m or more and a dark material, or they vanish at sheet size.
- A hand that is not holding anything must still be given a position: open palm, never left to the default claw.
- Floor work (floor press, push-ups, planks) gets a floor mat under the figure so it does not look like it is hovering.
- A prop built from two boxes (chair seat and back) must touch; check the sheet for gaps.
- Light props (walls, mats) use mid grey so they stay visible on the white background.
