#!/bin/sh
set -eu

if [ "${CI_XCODEBUILD_ACTION:-}" != "archive" ]; then
    echo "[ShiCheng Xcode Cloud] skip archive audit for action: ${CI_XCODEBUILD_ACTION:-none}"
    exit 0
fi

if [ -z "${CI_ARCHIVE_PATH:-}" ] || [ ! -d "$CI_ARCHIVE_PATH" ]; then
    echo "[ShiCheng Xcode Cloud] missing CI_ARCHIVE_PATH" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_PATH="$CI_ARCHIVE_PATH/Products/Applications/ShiCheng.app"

if [ ! -d "$APP_PATH" ]; then
    echo "[ShiCheng Xcode Cloud] missing archived app: $APP_PATH" >&2
    exit 1
fi

echo "[ShiCheng Xcode Cloud] auditing archived ShiCheng.app"
python3 -B "$PROJECT_DIR/Release/ci.py" audit iphoneos "$APP_PATH" --allow-profile
