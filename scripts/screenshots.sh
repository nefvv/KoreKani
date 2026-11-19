#!/bin/zsh
# Export the screenshots a UI test attached (XCTAttachment) and make 900 px copies to look at.
#
# Usage: scripts/screenshots.sh <path.xcresult> <out-dir>
# Writes <out-dir>/full/*.png and <out-dir>/small/*.png (named after the attachment names).
set -eu
RESULT="$1"; OUT="$2"
rm -rf "$OUT"; mkdir -p "$OUT/raw" "$OUT/full" "$OUT/small"
xcrun xcresulttool export attachments --path "$RESULT" --output-path "$OUT/raw" >/dev/null
# manifest.json maps exported file names to the attachment names given in the test.
python3 - "$OUT" <<'EOF'
import json, os, shutil, sys
out = sys.argv[1]
for test in json.load(open(os.path.join(out, "raw", "manifest.json"))):
    for a in test.get("attachments", []):
        name = (a.get("suggestedHumanReadableName") or a["exportedFileName"]).split("_0_")[0]
        if not name.endswith(".png"):
            name += ".png"
        shutil.copy(os.path.join(out, "raw", a["exportedFileName"]), os.path.join(out, "full", name))
EOF
for f in "$OUT"/full/*.png; do sips -Z 900 "$f" --out "$OUT/small/$(basename "$f")" >/dev/null; done
rm -rf "$OUT/raw"
ls "$OUT/small"
