#!/usr/bin/env bash
# scripts/autobuild.sh — runs NuMacro phases back to back, one fresh session per phase.
#
# Usage (from the project folder on the Mac):
#   ./scripts/autobuild.sh            run phases until a phone-test STOP point (waits out usage limits and network errors)
#   ./scripts/autobuild.sh --go       same, but first continue past a STOP point (after you tested on the phone)
#   ./scripts/autobuild.sh --deepseek-only   stop when the next phase is a [Claude] phase
#   MAX=3 ./scripts/autobuild.sh      limit the number of phases this run
#   CLAUDE_MODEL=opus ./scripts/autobuild.sh   use Opus for [Claude] phases (default: sonnet,
#                                     which uses the weekly and 5-hour limits more slowly)
#   ./scripts/autobuild.sh --nonstop  also skips phone-test stops (logs them to
#                                     state/phone-tests.md), no phase cap, and when a session
#                                     fails (Claude usage limit, network) waits 30 min and retries
#
# It picks `cds` for [DeepSeek] phases and `claude --model sonnet` for [Claude] phases, reading the
# next unticked phase from state/plan.md. Your shell aliases are loaded, so `cds` works
# the same way it does in your terminal. No keys or secrets are passed or stored here.

set -u
cd "$(dirname "$0")/.." || exit 1

MAX="${MAX:-999}"
CLAUDE_MODEL="${CLAUDE_MODEL:-sonnet}"
GO=0
DS_ONLY=0
NONSTOP=0
for arg in "$@"; do
  case "$arg" in
    --go) GO=1 ;;
    --deepseek-only) DS_ONLY=1 ;;
    --nonstop) NONSTOP=1; MAX=999 ;;
    *) echo "Unknown option: $arg"; exit 2 ;;
  esac
done

PROMPT="Read AGENTS.md and do the next phase. You are running unattended: never ask questions. If state/feedback.md has notes from an earlier try of this phase, read them first and avoid that mistake. If something blocks you, write it to state/feedback.md and stop."
TOOLS="Bash Edit Write Read Glob Grep"

next_phase() {
  grep -m1 -E '^(#### |- )\[ \] P[0-9]+' state/plan.md | sed -E 's/^(#### |- )\[ \] //' | cut -c1-120
}

runs=0
EXTRA=""
last=""
tries=0

while [ "$runs" -lt "$MAX" ]; do
  git pull -q --rebase || { echo "git pull failed. Fix git, then run again."; exit 1; }

  phase="$(next_phase)"
  if [ -z "$phase" ]; then
    echo "All phases are ticked. NuMacro plan complete."
    exit 0
  fi

  case "$phase" in
    *"[DeepSeek]"*) cmd="cds" ;;
    *"[Claude]"*)
      if [ "$DS_ONLY" -eq 1 ]; then
        echo "Next is a Claude phase: $phase"
        echo "Run ./scripts/autobuild.sh without --deepseek-only when your Claude limit allows."
        exit 0
      fi
      cmd="claude --model $CLAUDE_MODEL" ;;
    *) echo "Can't read the tag of: $phase"; exit 1 ;;
  esac

  case "$phase" in
    *"STOP: phone test first"*)
      if [ "$NONSTOP" -eq 1 ]; then
        printf -- '- [ ] Milestone check before %s (autopilot did not stop here)\n' "$phase" >> state/phone-tests.md
        git add state/phone-tests.md && git commit -qm "Log phone test point" && git push -q || true
      elif [ "$GO" -eq 1 ] || [ "$phase" = "${GO_PHASE:-}" ]; then
        GO=0
        GO_PHASE="$phase"
        EXTRA=" Kal has finished the phone test for this STOP point and said go: start this phase now. Phone checks still unticked in state/phone-tests.md are not a reason to stop."
      else
        echo "STOP point: $phase"
        echo "Test the app on your iPhone, write notes in state/feedback.md, then run: ./scripts/autobuild.sh --go"
        exit 0
      fi ;;
  esac

  case "$phase" in *"STOP: phone test first"*) ;; *) EXTRA="" ;; esac

  if [ "$phase" = "$last" ]; then tries=$((tries + 1)); else tries=1; last="$phase"; fi
  if [ "$tries" -gt 3 ]; then
    echo "This phase did not finish after 3 sessions: $phase"
    echo "See state/feedback.md. Next step: run ./scripts/autobuild.sh again after it is retagged [Claude], or fix it with claude."
    exit 1
  fi

  echo ""
  echo "=== $(date '+%H:%M') running $cmd for: $phase"
  "${SHELL:-/bin/zsh}" -ic "$cmd -p \"$PROMPT$EXTRA\" --permission-mode acceptEdits --allowedTools \"$TOOLS\"" \
    || {
      if [ "${waits:-0}" -lt 16 ]; then
        waits=$(( ${waits:-0} + 1 ))
        echo "$cmd stopped with an error (usage limit or network?). Waiting 30 minutes, then retrying ($waits/16)."
        sleep 1800
        last=""
        continue
      fi
      echo "$cmd stopped with an error (usage limit or network?). Run again later."; exit 1; }
  waits=0

  runs=$((runs + 1))
done

echo "Ran $runs phases. Run ./scripts/autobuild.sh again to continue."
