# AGENTS.md (Master Router)

For any AI assistant (coding CLI or chat app). Read this file first in every session. It tells you which other files to load. Load only what the current task needs so context stays small and sharp.

## 1. Always read, in this order

1. `state/progress.md` to see where the last session stopped.
2. `state/plan.md` to see what we are building and which phase is active.
3. `context/02-architecture.md` for the hard technical rules.
4. `state/feedback.md`, but only if it has unchecked `- [ ]` items.

Do not read conversation history, old chats, or the whole `Sources/` tree to rebuild context. These files are the memory.

## 2. Load only when the task calls for it

| When you are... | Read |
|---|---|
| Writing UI, on-screen copy, onboarding, names, bundle IDs | `context/01-identity.md` |
| Designing, building or changing any screen | `context/04-design.md` and `context/06-visual-style.md` |
| Writing any on-screen text, notification, coach note or disclaimer | `context/05-coaching-voice.md` |
| About to say any code task is finished | `context/03-build-loop.md` |
| Starting a new project, or `project.yml` still says `AppName` | `workflows/01-scaffold-app.md` |
| Building a phase or feature from the plan | `workflows/02-build-feature.md` |
| A build or test fails | `workflows/03-fix-compiler.md` |
| Kal left device-test notes in `state/feedback.md` | `workflows/04-apply-feedback.md` |
| `state/progress.md` says `Mode: autopilot`, `paused` or `done` | `workflows/05-autopilot.md` (it overrides "stop after each phase") |

## 3. Working rules

- Work one phase at a time, exactly as `state/plan.md` defines it. Stop at the end of the phase and wait for Kal.
- Open only the source files you are changing. Use `grep`/`find` to locate code instead of reading whole folders.
- Never edit `*.xcodeproj` or `*.pbxproj`. Change `project.yml` and run `xcodegen generate`.
- Never mark work done until the build loop in `context/03-build-loop.md` passes.
- If the plan is unclear, make the most reasonable choice, write it under "Decisions" in `state/progress.md`, and keep going. Only stop for something that cannot be undone.
- Keep terminal output short: filter build logs (see the build loop) instead of printing them whole.

## 4. If you cannot run terminal commands

Some assistants (chat apps) can read these files but cannot run `xcodegen` or `xcodebuild`. Then:
- Still follow every rule and playbook here.
- Output complete files with their full paths (or a ZIP if you can create files), never partial snippets.
- Write the updated `state/progress.md` in full as part of your answer.
- Tell Kal exactly which commands from `context/03-build-loop.md` to run, and ask him to paste any errors into `state/feedback.md`.

## 5. Before ending every session (mandatory)

1. Update `state/progress.md` using the template inside it.
2. Tick off any `state/feedback.md` items you handled.
3. End with a short, phone-friendly summary for Kal:
   - What changed (3 to 6 bullets)
   - What to test on the iPhone
   - What is next
