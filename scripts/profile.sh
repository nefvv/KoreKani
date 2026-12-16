#!/bin/zsh
# Starts the app in the iPhone 17 simulator with a DEBUG test profile (docs/TEST_PROFILES.md).
#
# Usage: scripts/profile.sh list
#        scripts/profile.sh <id> [--no-build]
# Builds (Debug, through scripts/build.sh, so it queues on the build lock), boots the
# simulator, installs the app and launches it with `-profile <id>`. The profile lives in memory
# only; the app's real data in the simulator is not touched.
set -u
REPO="$(cd "$(dirname "$0")/.." && pwd)"
CACHE="${TMPDIR:-/tmp}/korekani-build"
DD="$CACHE/dd-$(print -n "$REPO" | shasum | cut -c1-12)"
APP="$DD/Build/Products/Debug-iphonesimulator/KoreKani.app"
BUNDLE_ID="de.steven.KoreKani"
DEVICE="iPhone 17"
SOURCE="$REPO/KoreKani/Features/TestProfiles"

# "<id>  <title>" per profile: ids from the enum (one `case` per line), titles from the catalog.
list_profiles() {
  python3 - "$SOURCE" <<'PY'
import json, re, sys
src = sys.argv[1]
ids = re.findall(r"^    case (\w+)$", open(src + "/TestProfile.swift").read(), re.M)
strings = json.load(open(src + "/TestProfiles.xcstrings"))["strings"]
for i in ids:
    title = strings[f"testprofiles.profile.{i}.title"]["localizations"]["de"]["stringUnit"]["value"]
    print(f"{i:<12} {title}")
PY
}

ID="${1:-}"
if [[ -z "$ID" || "$ID" == "-h" || "$ID" == "--help" ]]; then
  echo "usage: scripts/profile.sh list | <id> [--no-build]"; exit 2
fi
if [[ "$ID" == "list" ]]; then list_profiles; exit 0; fi
if ! list_profiles | awk '{print $1}' | grep -qx -- "$ID"; then
  echo "unknown profile '$ID'. Known:"; list_profiles; exit 2
fi

if [[ "${2:-}" != "--no-build" ]]; then
  "$REPO/scripts/build.sh" build || exit $?
fi
[[ -d "$APP" ]] || { echo "app not found: $APP (run without --no-build)"; exit 1; }

xcrun simctl boot "$DEVICE" 2>/dev/null   # already booted is fine
open -a Simulator
xcrun simctl bootstatus "$DEVICE" -b > /dev/null
xcrun simctl install booted "$APP" || exit $?
xcrun simctl launch --terminate-running-process booted "$BUNDLE_ID" -profile "$ID"
