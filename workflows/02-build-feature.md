# Workflow 02: build a phase or feature

Use when implementing a phase or feature from `state/plan.md`.

1. **Scope it.** Read only the active phase in `state/plan.md` and the "Next" line in `state/progress.md`. List the files you will create or change before writing any code.
2. **Logic first.** Write pure `struct`s (calculators, planners, generators, data loaders) before any UI.
3. **Tests next.** For each logic type, add an `XCTest` (or Swift Testing) file in `Tests/` mirroring the source path. Use concrete inputs and exact expected outputs (real numbers, not "greater than zero"). Cover edge cases and determinism (same input twice = same output).
4. **Then UI.** Before each screen, answer the five questions in `context/04-design.md`. Build views, view models and navigation following `context/01-identity.md` and `context/04-design.md`. Add a `#Preview` with sample data for each screen, and run the design review checklist.
5. **File rules:**
   - First line: `// Path/FileName.swift — purpose`.
   - Complete code only: no `// TODO`, stubs, placeholder views or "implement later".
   - Follow every rule in `context/02-architecture.md`.
6. **Regenerate and build.** Run `xcodegen generate` (new files), then the full build loop in `context/03-build-loop.md`. Fix with `workflows/03-fix-compiler.md` until build and tests pass.
7. **Self-check** before finishing:
   - Every item in the phase's checklist in `state/plan.md` is done.
   - No `random`, force-unwraps without `// SAFETY:`, em-dashes in UI copy, or network calls the plan didn't allow.
   - `grep -rn "TODO\|fatalError(\"" Sources/` returns nothing.
8. **Log progress** in `state/progress.md`: completed files, build/test status, decisions, known issues, next step.
9. **Stop** at the end of the phase. Give Kal the phone-friendly summary (what changed, what to test on the iPhone, what is next).
