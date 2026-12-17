#!/bin/bash
# Builds build/WindRunner.app.
#
#   SIGN_IDENTITY   Code signing identity (default "-", ad-hoc). With a fixed identity macOS keeps
#                   the permissions you granted when you rebuild; with ad-hoc signing it may not.
#   ARCHS           Architectures to build, e.g. "arm64 x86_64" (default: this Mac's).
set -euo pipefail
cd "$(dirname "$0")/.."

identity="${SIGN_IDENTITY:--}"
flags=(-c release)
for arch in ${ARCHS:-}; do flags+=(--arch "$arch"); done

swift build "${flags[@]}" --product WindRunner
binary="$(swift build "${flags[@]}" --show-bin-path)/WindRunner"

# Assemble elsewhere and swap in at the end, so a running copy is never modified in place.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
app="$work/WindRunner.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/WindRunner"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp LICENSE "$app/Contents/Resources/LICENSE"
cp Resources/Logo/MenuBarIcon.svg "$app/Contents/Resources/MenuBarIcon.svg"
swift scripts/make-icon.swift Resources/Logo/AppIcon.svg "$work/AppIcon.iconset"
iconutil --convert icns --output "$app/Contents/Resources/AppIcon.icns" "$work/AppIcon.iconset"

codesign --force --sign "$identity" "$app"
codesign --verify --strict "$app"

mkdir -p build
rm -rf build/WindRunner.app
mv "$app" build/WindRunner.app
echo "Built build/WindRunner.app"
