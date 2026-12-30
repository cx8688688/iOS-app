#!/bin/sh
set -eu

echo "=== Vigor Xcode Cloud ci_post_clone ==="
xcodebuild -version || true

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Installing xcodegen via Homebrew..."
  HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen
fi

cd "$CI_PRIMARY_REPOSITORY_PATH/ios"
xcodegen generate
echo "Generated TrainLog.xcodeproj from project.yml successfully."
