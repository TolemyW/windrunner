#!/bin/bash
# Builds the files for a GitHub release in dist/: make-release.sh <version>
# Fails if Info.plist or CHANGELOG.md does not match the version.
set -euo pipefail
cd "$(dirname "$0")/.."

version="${1:?usage: make-release.sh <version>}"
plist_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
if [ "$plist_version" != "$version" ]; then
  echo "error: Resources/Info.plist has version $plist_version, not $version" >&2
  exit 1
fi

# The changelog section between this version's heading and the next one.
notes="$(awk -v heading="## [$version]" 'index($0, heading) == 1 { on = 1; next } /^## \[/ { on = 0 } on' CHANGELOG.md)"
if [ -z "${notes//[[:space:]]/}" ]; then
  echo "error: CHANGELOG.md has no section for $version" >&2
  exit 1
fi

ARCHS="arm64 x86_64" ./scripts/package-app.sh

rm -rf dist
mkdir dist
archive="WindRunner-$version.zip"
ditto -c -k --keepParent build/WindRunner.app "dist/$archive"

# A disk image that opens to the app and a link to Applications, to drag it there.
image="WindRunner-$version.dmg"
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
ditto build/WindRunner.app "$staging/WindRunner.app"
ln -s /Applications "$staging/Applications"
# hdiutil sometimes fails with "Resource busy" on build machines, so try again.
for attempt in 1 2 3; do
  hdiutil create -quiet -volname WindRunner -srcfolder "$staging" -format UDZO -ov "dist/$image" && break
  [ "$attempt" = 3 ] && exit 1
  sleep 5
done

(cd dist && for file in "$archive" "$image"; do shasum -a 256 "$file" > "$file.sha256"; done)
{
  echo "$notes"
  echo
  echo "### Installing"
  echo
  echo "Requires macOS 14 or later, on Apple silicon or Intel. Open the \`.dmg\` and drag WindRunner to Applications,"
  echo "or unzip the \`.zip\` and move WindRunner to Applications."
  echo "The app is not notarized by Apple, so macOS blocks it the first time. To allow it, open"
  echo "**System Settings › Privacy & Security** and click **Open Anyway**, or build it from source."
} > dist/notes.md
echo "Built dist/$image and dist/$archive"
