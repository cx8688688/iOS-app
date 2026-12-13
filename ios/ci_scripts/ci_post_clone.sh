#!/bin/sh
set -e

echo "Running Xcode Cloud ci_post_clone.sh..."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Installing xcodegen via Homebrew..."
  brew install xcodegen
fi

cd "$CI_PRIMARY_REPOSITORY_PATH/ios"
xcodegen generate
echo "Generated TrainLog.xcodeproj successfully."
