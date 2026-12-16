# Start here (for Kal)

NuMacro is ready for any AI assistant. `AGENTS.md` is the entry point, the full spec is in `state/plan.md`, and `project.yml` is already set for `com.upbeamtech.numacro` with HealthKit.

## First run
1. Put this folder on the Mac, e.g. `Documents/AI Projects/NuMacro`.
2. One-time: `brew install xcodegen`.
3. Open the folder in your AI tool and send:

```
Read AGENTS.md in this folder and follow it. Run workflows/01-scaffold-app.md, then build Phase 1 from state/plan.md. Stop when Phase 1 is done and give me the phone summary.
```

## Every session after that
```
Read AGENTS.md, then continue from state/progress.md.
```
After testing on the iPhone and writing notes in `state/feedback.md`:
```
Read AGENTS.md, then apply my feedback.
```
Next phase:
```
Read AGENTS.md. Phase 1 looks good, build Phase 2.
```

## Using different AI tools
- **Coding tools that run on the Mac** (terminal or editor agents): open the folder in the tool. They write the files and run the build checks themselves.
- **Chat apps** (web or phone): upload the folder or a ZIP of it. They give you complete files and the commands to run; paste any errors into `state/feedback.md`.

## Testing loop
1. The AI finishes a phase and the build passes.
2. Run `xcodegen generate`, open `NuMacro.xcodeproj` in Xcode, pick your iPhone, press Run. The first time, choose your Team under Signing & Capabilities.
3. Write what you see in `state/feedback.md`.
4. Back in the AI tool: "Read AGENTS.md, then apply my feedback."

## TestFlight
In Xcode: Product > Archive, then Distribute App > TestFlight. Bump `CURRENT_PROJECT_VERSION` in `project.yml` for each new upload.
