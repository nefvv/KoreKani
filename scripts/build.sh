#!/bin/zsh
# Build or test the KoreKani app in the iPhone 17 simulator, with quiet output.
#
# Usage: scripts/build.sh build|release|test|uitest [extra xcodebuild args]
#   build    Debug build
#   release  Release build (proves no DEBUG-only code is needed)
#   test     unit tests (KoreKaniTests)
#   uitest   UI tests (KoreKaniUITests); prints the .xcresult path for screenshots
#
# The machine has 8 GB RAM: builds share one lock so parallel agents queue instead of
# starting several xcodebuilds at once. Derived data lives outside the repo.
set -u
ACTION="${1:-}"; shift 2>/dev/null
REPO="$(cd "$(dirname "$0")/.." && pwd)"
CACHE="${TMPDIR:-/tmp}/korekani-build"
DD="$CACHE/dd-$(print -n "$REPO" | shasum | cut -c1-12)"
LOCK="$CACHE/build.lock"
mkdir -p "$CACHE"
case "$ACTION" in
  build)   ARGS=(build -configuration Debug) ;;
  release) ARGS=(build -configuration Release) ;;
  test)    ARGS=(test -only-testing:KoreKaniTests) ;;
  uitest)  ARGS=(test -only-testing:KoreKaniUITests) ;;
  *) echo "usage: scripts/build.sh build|release|test|uitest"; exit 2 ;;
esac
LOG=$(mktemp "$CACHE/log-XXXXXX")
cd "$REPO" || exit 2
lockf -t 3600 "$LOCK" xcodebuild "${ARGS[@]}" -project KoreKani.xcodeproj -scheme KoreKani \
  -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath "$DD" "$@" > "$LOG" 2>&1
CODE=$?
grep -E ": (error|warning): |✘|Test run with|\*\* (BUILD|TEST) (SUCCEEDED|FAILED)|Failing tests:|Expectation failed" "$LOG" \
  | grep -v -E "appintentsmetadataprocessor|Metadata extraction skipped" | awk '!seen[$0]++' | head -n 150
if [[ "$ACTION" == uitest ]]; then
  RESULT=$(ls -td "$DD"/Logs/Test/*.xcresult 2>/dev/null | head -1)
  echo "xcresult: $RESULT  (screenshots: scripts/screenshots.sh \"$RESULT\" <out-dir>)"
fi
echo "exit $CODE  (full log: $LOG)"
exit $CODE
