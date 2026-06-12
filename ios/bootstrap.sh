#!/usr/bin/env bash
# Generates TripSuggest.xcodeproj from project.yml (XcodeGen).
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen not found — installing via Homebrew..."
  brew install xcodegen
fi

xcodegen generate
echo "✅ TripSuggest.xcodeproj generated. Open it with: open TripSuggest.xcodeproj"
