#!/bin/sh
set -eu

echo "Running Xcode Cloud ci_post_clone.sh for Poise..."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Installing xcodegen via Homebrew..."
  brew install xcodegen
fi

cd "${CI_PRIMARY_REPOSITORY_PATH}/LightDay"
xcodegen generate --spec project.yml
echo "Generated LightDay.xcodeproj successfully."
