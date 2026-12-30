#!/bin/bash
# store.sh build: the customers' version for real iPhones, without any key.
# store.sh send: Apple signs it and it goes to TestFlight. Needs the three ASC secrets. Never submits to App Review.
set -euo pipefail
ARCHIVE="$PWD/out/VerseArchway.xcarchive"; APP="$ARCHIVE/Products/Applications/VerseArchway.app"; WIDGETS="$APP/PlugIns/VerseArchwayWidgets.appex"
case "$1" in
build)
  mkdir -p out
  xcodebuild archive -project VerseArchway.xcodeproj -scheme VerseArchway -configuration Release -destination "generic/platform=iOS" \
    -archivePath "$ARCHIVE" CURRENT_PROJECT_VERSION="$BUILD" CODE_SIGNING_ALLOWED=NO > out/store.log 2>&1 || { grep error: out/store.log; exit 1; }
  # Writes the right to the shared app group into both programs, so that Apple's signing keeps it. The widgets come first.
  sign() {
    codesign --force --sign - --entitlements "$2" --generate-entitlement-der "$1"
    codesign -d --entitlements - --xml "$1" 2>/dev/null | grep -q group.app.versearchway || { echo "No app group in $1"; exit 1; }
  }
  sign "$WIDGETS" Widgets/VerseArchwayWidgets.entitlements
  sign "$APP" App/VerseArchway.entitlements
  # Nothing made for testing may be inside.
  for binary in "$APP/VerseArchway" "$WIDGETS/VerseArchwayWidgets"; do
    if strings -a "$binary" | grep -E -- '^-(reset|skipWelcome|newUser|hasWidget|date|topic|style|bible|plus|wasPlus|deaf|kept|followsDay|ownPhoto|learningDays)$'; then echo "Test switches in $binary"; exit 1; fi
  done
  if strings -a "$APP/VerseArchway" "$WIDGETS/VerseArchwayWidgets" | grep -E '^(Lagoon|Garnet|Daybreak|Meadow|Iris|Summer)$'; then echo "Next month is inside"; exit 1; fi
  if find "$APP" | grep -E 'storekit|xctest'; then echo "Test files inside"; exit 1; fi
  if find "$APP" -name '*.lproj' | grep -vE '/(en|Base)\.lproj$'; then echo "A language that waits is inside"; exit 1; fi
  [ -f "$APP/PrivacyInfo.xcprivacy" ] && [ -f "$WIDGETS/PrivacyInfo.xcprivacy" ] || { echo "A privacy file is missing"; exit 1; }
  for part in "$APP" "$WIDGETS"; do /usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" -c "Print CFBundleShortVersionString" -c "Print CFBundleVersion" "$part/Info.plist"; done ;;
send)
  for name in ASC_KEY ASC_KEY_ID ASC_ISSUER_ID; do [ -n "${!name:-}" ] || { echo "The secret $name is missing"; exit 1; }; done
  KEYS=$(mktemp -d); trap 'rm -rf "$KEYS"' EXIT; umask 077
  printf '%s\n' "$ASC_KEY" > "$KEYS/key.p8"
  grep -q "BEGIN PRIVATE KEY" "$KEYS/key.p8" || { echo "ASC_KEY is not the whole text of Apple's file"; exit 1; }
  xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$KEYS/sent" -exportOptionsPlist Tools/store.plist -allowProvisioningUpdates \
    -authenticationKeyPath "$KEYS/key.p8" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID" ;;
esac
