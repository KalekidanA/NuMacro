# Workflow 04: apply Kal's device-test feedback

Kal runs the app on his iPhone and writes notes in `state/feedback.md`, often from his phone. Use this when that file has unchecked `- [ ]` items.

1. Read every unchecked item. Group them: bugs, layout/visual, copy, behavior changes, new ideas.
2. For layout or visual items, re-read `context/04-design.md` first.
3. **Bugs and layout first**, then copy, then behavior changes.
4. **New ideas or anything that changes the plan's scope:** do not build them silently. Add them to the "Later" or the right phase in `state/plan.md` and mention them in your summary, unless Kal wrote "build now".
5. For each fix, open only the files involved. Follow `workflows/02-build-feature.md` rules (complete code, tests for logic changes).
6. Run the build loop in `context/03-build-loop.md` until it passes.
7. In `state/feedback.md`, change `- [ ]` to `- [x]` and add a short note: `(fixed: what changed, file)`.
8. Log the work in `state/progress.md` and give Kal the short summary, including exactly what to re-check on the phone.
