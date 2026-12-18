# AGENTS.md

For any AI assistant. Read this first, then only what the current phase needs.

## Every session
1. Read `state/progress.md` (where we are), then the **next unticked phase** in `state/plan.md` (section 4). Read `state/feedback.md` only if it has unchecked items.
2. Check the phase tag. `[Claude]` phases are for `claude`, `[DeepSeek]` phases for `cds`. If you are the wrong model for the phase, say so in one line and stop.
3. Do **one phase only**. Read and touch only the files the phase names (plus the context files below when relevant). No guessing: if a needed detail is missing, write the question in `state/feedback.md` and stop.
4. A phase is done only when its "Done when" check passes. Then change its `[ ]` to `[x]` in `state/plan.md`. If you're running unattended, checks that need Kal's iPhone go into `state/phone-tests.md` as unchecked items, and the phase counts as done once it builds and its tests pass.
5. If a `[DeepSeek]` phase fails, write what went wrong in `state/feedback.md` so the next try can avoid it. After the third failed try, retag the phase `[Claude]` and stop.
6. Claude's weekly and 5-hour limits are scarce. In a `[Claude]` phase, write specs, designs and reviews, not feature code: hand the code to explicit `[DeepSeek]` phases unless the phase says otherwise. Read only what the phase needs and run the build or tests at most once at the end.
7. Update `state/progress.md` (keep it short), commit and push.
8. End with a phone-friendly summary: what changed, what to test on the iPhone, what is next, and the command to run next (`claude` or `cds`).

## Context files (read only when the phase involves them)
| For | Read |
|---|---|
| Swift rules (always for code) | `context/02-architecture.md` |
| Build and test commands | `context/03-build-loop.md` |
| Any screen | `context/04-design.md`, `context/06-visual-style.md` |
| Any on-screen text | `context/05-coaching-voice.md` |
| Names, bundle ID, publisher | `context/01-identity.md` |
| Build errors | `workflows/03-fix-compiler.md` |
| Exercise art, poses, body maps (Milestone 8) | `context/07-exercise-art.md` |

## Never
- Edit `*.xcodeproj` (change `project.yml`, run `xcodegen generate`).
- Put API keys or secrets in code, prompts or commits.
- Build features outside the current phase. New ideas go to "Later" in `state/plan.md`.
