# Workflow 05: autopilot (one step per session)

Use when `state/progress.md` says `Mode: autopilot`. Each session is started fresh (often on a schedule) and does **exactly one step**, then saves and ends. This keeps every session small and avoids wasted tokens.

## A "step" is
One unchecked `- [ ]` item in the active phase of `state/plan.md`, in order. If an item is too big for one session, split it into smaller items in `state/plan.md`, do the first one, and leave the rest unchecked.

## Each session
1. Read `AGENTS.md`, `state/progress.md`, the active phase in `state/plan.md`, and `context/02-architecture.md`. Read other files only if the step needs them.
2. If `state/feedback.md` has unchecked items, handle those first instead (that is the step).
3. Pick the first unchecked item in the active phase. Build it fully following `workflows/02-build-feature.md` (complete code, tests for logic).
4. Verify with what this machine can run:
   - Swift available: `swift test --package-path NuMacroKit` must pass.
   - Xcode available (Mac): run the full build loop in `context/03-build-loop.md`.
   - Neither available: re-read every changed file for compile errors (types, imports, `async`/`await`, actor isolation, missing cases) and note "Not compiled in this session" in progress.
5. Tick the item `- [x]` in `state/plan.md`. When every item in a phase is ticked, the next phase becomes active automatically (no waiting for Kal in autopilot).
6. Update `state/progress.md` (status, files, verification result, decisions, next step).
7. Commit with a clear message (`Phase 2: add ProgramBuilder + tests`) and push to the default branch.
8. End with a 3-line summary: step done, verification result, next step.

## Stop conditions
- **All phases done:** set `Mode: done` and `Status: Ready for Mac build` in `state/progress.md`. Final summary tells Kal to open the project on his Mac and run: "Read AGENTS.md, run the full build loop and fix all errors."
- **Blocked** (same error 3 times, missing decision that can't be undone, missing credentials): write it under "Known issues", set `Mode: paused`, push, and stop. Later sessions do nothing until Kal sets `Mode: autopilot` again.
- If `Mode` is `paused` or `done`, the session makes no changes and ends immediately.

## Rules
- Never rewrite or delete working code from earlier steps without a clear reason logged under "Decisions".
- Never change `state/plan.md` scope except to split items or add notes. New ideas go in "Later".
- Never force-push. Pull before starting; if the branch moved, rebase on it.
