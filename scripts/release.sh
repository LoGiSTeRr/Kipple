#!/bin/bash
# Build, sign (Developer ID), notarize, staple and package Kipple as a DMG.
# Runs the same way on your Mac and in .github/workflows/release.yml.
#
# Usage:
#   scripts/release.sh 1.2.0 [build-number]
#
# Required environment:
#   DEVELOPER_ID_APPLICATION   e.g. "Developer ID Application: Jane Doe (ABCDE12345)"
#   APPLE_TEAM_ID              e.g. ABCDE12345
#   NOTARY_KEYCHAIN_PROFILE    name used with `xcrun notarytool store-credentials`
# Optional:
#   NOTARY_KEYCHAIN            keychain that holds the notary profile (CI uses a temporary one)
#   SPARKLE_ED_PRIVATE_KEY     Sparkle EdDSA private key; if set, prints the appcast signature
#   SKIP_NOTARIZE=1            sign only (for a quick local check)
set -euo pipefail

VERSION="${1:?Usage: scripts/release.sh <version> [build-number]}"
# The build number comes from the version (1.2.3 -> 10203), so it only ever goes up with the version, wherever
# the release is built. Sparkle compares it: a bigger number from a one-off build would block every later update.
IFS=. read -r V_MAJOR V_MINOR V_PATCH <<< "$VERSION"
BUILD_NUMBER="${2:-$(( ${V_MAJOR:-0} * 10000 + ${V_MINOR:-0} * 100 + ${V_PATCH:-0} ))}"
: "${DEVELOPER_ID_APPLICATION:?Set DEVELOPER_ID_APPLICATION}"
: "${APPLE_TEAM_ID:?Set APPLE_TEAM_ID}"
if [ "${SKIP_NOTARIZE:-0}" != "1" ]; then
  : "${NOTARY_KEYCHAIN_PROFILE:?Set NOTARY_KEYCHAIN_PROFILE (see docs/development.md)}"
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
BUILD="$ROOT/build"
ARCHIVE="$BUILD/Kipple.xcarchive"
EXPORT="$BUILD/export"
APP="$EXPORT/Kipple.app"
DMG="$BUILD/Kipple-$VERSION.dmg"

NOTARY_ARGS=(--keychain-profile "${NOTARY_KEYCHAIN_PROFILE:-}")
if [ -n "${NOTARY_KEYCHAIN:-}" ]; then NOTARY_ARGS+=(--keychain "$NOTARY_KEYCHAIN"); fi

step() { echo; echo "==> $*"; }

notarize() {
  local file="$1"
  step "Notarizing $(basename "$file") (this takes a few minutes)"
  local out="$BUILD/notary-$(basename "$file").json"
  xcrun notarytool submit "$file" "${NOTARY_ARGS[@]}" --wait --output-format json | tee "$out"
  local status id
  status=$(plutil -extract status raw -o - "$out")
  id=$(plutil -extract id raw -o - "$out")
  if [ "$status" != "Accepted" ]; then
    echo "Notarization failed ($status). Apple's log:"
    xcrun notarytool log "$id" "${NOTARY_ARGS[@]}" || true
    exit 1
  fi
}

step "Cleaning"
rm -rf "$BUILD"
mkdir -p "$BUILD"

step "Generating project"
command -v xcodegen >/dev/null || { echo "Install XcodeGen: brew install xcodegen"; exit 1; }
xcodegen generate

step "Archiving $VERSION ($BUILD_NUMBER), universal"
xcodebuild \
  -project Kipple.xcodeproj \
  -scheme Kipple \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -archivePath "$ARCHIVE" \
  -derivedDataPath "$BUILD/DerivedData" \
  -clonedSourcePackagesDirPath "$BUILD/SourcePackages" \
  MARKETING_VERSION="$VERSION" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="$DEVELOPER_ID_APPLICATION" \
  DEVELOPMENT_TEAM="$APPLE_TEAM_ID" \
  OTHER_CODE_SIGN_FLAGS="--timestamp" \
  archive

step "Exporting with Developer ID"
cat > "$BUILD/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>developer-id</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Developer ID Application</string>
  <key>teamID</key><string>$APPLE_TEAM_ID</string>
</dict>
</plist>
PLIST
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT" -exportOptionsPlist "$BUILD/ExportOptions.plist"

step "Verifying signature"
codesign --verify --deep --strict --verbose=2 "$APP"
codesign -dv --verbose=4 "$APP" 2>&1 | grep -E "Authority|TeamIdentifier|flags|Runtime" || true
lipo -info "$APP/Contents/MacOS/Kipple"
ARCHS=$(lipo -archs "$APP/Contents/MacOS/Kipple")
case "$ARCHS" in *arm64*x86_64*|*x86_64*arm64*) ;; *) echo "error: Kipple must run on Apple silicon and Intel, got: $ARCHS"; exit 1 ;; esac
du -sh "$APP"

if [ "${SKIP_NOTARIZE:-0}" != "1" ]; then
  ditto -c -k --keepParent "$APP" "$BUILD/Kipple.zip"
  notarize "$BUILD/Kipple.zip"
  step "Stapling app"
  xcrun stapler staple "$APP"
fi

step "Creating DMG"
STAGE="$BUILD/dmg"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
# A window that says what to do: Kipple on the left, Applications on the right, an arrow and one line between
# (scripts/make-dmg-background.py draws it; the positions here match its arrow). If the pretty version can't be
# made (create-dmg drives Finder, which a CI Mac sometimes refuses), the plain one still ships.
BG="$BUILD/dmg-background.tiff"
tiffutil -cathidpicheck scripts/dmg/background.png scripts/dmg/background@2x.png -out "$BG" >/dev/null 2>&1 || BG=""
rm -f "$DMG"
if command -v create-dmg >/dev/null && [ -n "$BG" ] && create-dmg      --volname "Kipple" --background "$BG" --window-pos 200 120 --window-size 600 400      --icon-size 112 --icon "Kipple.app" 150 190 --hide-extension "Kipple.app"      --app-drop-link 450 190 --no-internet-enable "$DMG" "$STAGE"; then
  echo "DMG with the drag-to-Applications window"
else
  echo "warning: plain DMG (create-dmg unavailable or failed)"
  rm -f "$DMG"
  ln -sfn /Applications "$STAGE/Applications"
  hdiutil create -volname "Kipple" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
fi
codesign --sign "$DEVELOPER_ID_APPLICATION" --timestamp "$DMG"

if [ "${SKIP_NOTARIZE:-0}" != "1" ]; then
  notarize "$DMG"
  step "Stapling DMG"
  xcrun stapler staple "$DMG"
  step "Gatekeeper check"
  spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG"
fi

if [ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]; then
  step "Sparkle signature"
  SIGN_UPDATE=$(find "$BUILD/SourcePackages/artifacts" -type f -name sign_update -perm -u+x | head -1)
  KEYFILE=$(mktemp)
  trap 'rm -f "$KEYFILE"' EXIT
  printf '%s' "$SPARKLE_ED_PRIVATE_KEY" > "$KEYFILE"
  "$SIGN_UPDATE" --ed-key-file "$KEYFILE" "$DMG" | tee "$DMG.sparkle.txt"
  # The update must verify with the public key built into the app, or every installed copy would refuse it.
  PUB=$(/usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" Kipple/Info.plist)
  SIG=$(sed -E 's/.*edSignature="([^"]+)".*/\1/' "$DMG.sparkle.txt")
  node scripts/sparkle-keys.mjs --verify "$PUB" "$DMG" "$SIG" | grep -q "verifies" \
    || { echo "error: SPARKLE_ED_PRIVATE_KEY doesn't match Info.plist › SUPublicEDKey: installed apps would reject this update"; exit 1; }
fi

step "Done: $DMG"
