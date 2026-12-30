#!/bin/sh
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "[ShiCheng Xcode Cloud] post-clone"
echo "  Branch: ${CI_BRANCH:-unknown}"
echo "  Commit: ${CI_COMMIT:-unknown}"
echo "  Build Number: ${CI_BUILD_NUMBER:-local}"
echo "  Workflow: ${CI_WORKFLOW:-local}"
xcodebuild -version || true

python3 -B - "$PROJECT_DIR" <<'PY'
import json
import plistlib
import sys
from pathlib import Path

root = Path(sys.argv[1])
info = plistlib.loads((root / "App/Info.plist").read_bytes())
assert info.get("ITSAppUsesNonExemptEncryption") is False, "Expected ITSAppUsesNonExemptEncryption=false"
privacy = plistlib.loads((root / "App/PrivacyInfo.xcprivacy").read_bytes())
assert privacy.get("NSPrivacyTracking") is False, "Expected NSPrivacyTracking=false"
guide = json.loads((root / "Core/Guidebook.json").read_text(encoding="utf-8"))
city = json.loads((root / "Core/Beijing.json").read_text(encoding="utf-8"))
print(f"[ShiCheng Xcode Cloud] verified sources: {len(guide['trails'])} trails, {len(city['places'])} places, {len(city['plans'])} day plans")
PY
