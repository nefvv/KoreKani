#!/bin/zsh
# One command for "is everything still green?". Safe to run from several agents at once:
# everything that compiles shares the lock of scripts/build.sh (8 GB machine, one build at a time).
#
# Usage: scripts/check.sh [quick|full|ui]
#   quick  strings, content lint, KoreanCore tests (no simulator)        ~1–2 min
#   full   quick + app unit tests in the simulator (default)            ~5 min
#   ui     full + UI tests (coordinator only; drives the simulator)      ~15 min
# Exit code 0 only when every step passed. Each step prints one line; details are in the logs.
set -u
MODE="${1:-full}"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
CACHE="${TMPDIR:-/tmp}/korekani-build"
LOCK="$CACHE/build.lock"
mkdir -p "$CACHE"
cd "$REPO" || exit 2
case "$MODE" in quick|full|ui) ;; *) echo "usage: scripts/check.sh [quick|full|ui]"; exit 2 ;; esac

FAILED=0
step() {  # step <name> <command…>: runs quietly, prints ok/FAILED and the log path on failure
  local name=$1; shift
  local log; log=$(mktemp "$CACHE/check-XXXXXX")
  if "$@" > "$log" 2>&1; then
    echo "ok      $name"
  else
    echo "FAILED  $name  (log: $log)"
    grep -E "error|✘|FAILED|problem|V[0-9]+ " "$log" | grep -v " 0 problem" | head -n 15 | sed 's/^/        /'
    FAILED=1
  fi
}

step "strings (check-strings.py)" python3 scripts/check-strings.py
step "content drafts (lint_draft.py all)" zsh -c 'python3 scripts/content/lint_draft.py all | grep -v " 0 problem(s)$" | grep -q "^  " && exit 1 || exit 0'
step "KoreanCore tests (swift test)" lockf -t 3600 "$LOCK" zsh -c "cd Packages/KoreanCore && swift test"
if [[ "$MODE" != quick ]]; then
  step "app unit tests (build.sh test)" scripts/build.sh test
fi
if [[ "$MODE" == ui ]]; then
  step "UI tests (build.sh uitest)" scripts/build.sh uitest
fi
exit $FAILED
