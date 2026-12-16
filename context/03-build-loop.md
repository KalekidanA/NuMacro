# 03 Build loop: must pass before any task is "done"

If you can run commands, run these yourself. If you cannot (chat app), give Kal the commands and have him report the results. Run them from the project root (the folder that holds `project.yml`). Replace `AppName` with the `name:` in `project.yml`.

## One-time setup check
```bash
which xcodegen || brew install xcodegen
xcodebuild -version   # must be Xcode 26 or newer
```

## Step 0: test the logic package (NuMacro)
Runs anywhere Swift is installed, including Linux cloud agents without Xcode.
```bash
swift test --package-path NuMacroKit 2>&1 | grep -E "error:|failed|passed|Test run|Executed" | tail -n 40
```
Must end with all tests passing. If you have no Xcode (cloud agent), Step 0 is the build loop; say so in `state/progress.md` and leave Steps 1 to 3 for Kal's Mac.

## Step 1: generate the project
```bash
xcodegen generate
```

## Step 2: build for the iOS Simulator (no signing needed)
```bash
xcodebuild build \
  -project AppName.xcodeproj -scheme AppName \
  -destination 'generic/platform=iOS Simulator' \
  -configuration Debug CODE_SIGNING_ALLOWED=NO -quiet 2>&1 \
  | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)" | head -n 60
```
If `-quiet` hides the final line, re-run without `-quiet` but keep the same `grep` filter.

## Step 3: run unit tests (when `Tests/` has tests)
Pick an available iPhone simulator once and reuse its name:
```bash
xcrun simctl list devices available | grep -m1 -oE "iPhone [0-9A-Za-z ]+" 
```
Then:
```bash
xcodebuild test \
  -project AppName.xcodeproj -scheme AppName \
  -destination 'platform=iOS Simulator,name=<that iPhone>' \
  CODE_SIGNING_ALLOWED=NO 2>&1 \
  | grep -E "error:|failed|passed|TEST (SUCCEEDED|FAILED)|Executed" | tail -n 60
```

## Pass criteria
- Step 2 shows `** BUILD SUCCEEDED **` with zero `error:` lines.
- Step 3 shows `** TEST SUCCEEDED **` (or there are no tests yet).
- New warnings introduced by this session are fixed.

If anything fails, follow `workflows/03-fix-compiler.md`, then run the loop again from Step 1.

## Token discipline
Always filter output as above. Never paste a full build log into the conversation. If a log is needed, save it to `build.log` and `grep` it.
