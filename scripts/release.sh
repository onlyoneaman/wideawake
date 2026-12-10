#!/bin/zsh
# Builds a release of either edition.
#   scripts/release.sh direct     Developer ID signed, notarized, stapled DMG in build/release/
#   scripts/release.sh appstore   signed App Store .pkg in build/release/, ready for `asc builds upload`
# Needs an "Apple Distribution" (appstore) or "Developer ID Application" (direct) certificate for
# DEVELOPMENT_TEAM in Config/Local.xcconfig. Direct notarizes with an App Store Connect API key
# (ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY_PATH) or a notarytool keychain profile named wideawake-notary.
set -euo pipefail
cd "$(dirname "$0")/.."

EDITION=${1:?usage: scripts/release.sh direct|appstore}
TEAM=$(sed -n 's/^DEVELOPMENT_TEAM *= *//p' Config/Local.xcconfig 2>/dev/null | tail -1)
[[ -n "$TEAM" ]] || { echo "Set DEVELOPMENT_TEAM in Config/Local.xcconfig first."; exit 1; }
OUT=build/release
rm -rf "$OUT" && mkdir -p "$OUT"
xcodegen generate -q
swift test

case "$EDITION" in
  direct)   SCHEME=WideAwake;         METHOD=developer-id;       NEEDS="Developer ID Application" ;;
  appstore) SCHEME=WideAwakeAppStore; METHOD=app-store-connect;  NEEDS="Apple Distribution" ;;
  *) echo "usage: scripts/release.sh direct|appstore"; exit 1 ;;
esac
security find-identity -v -p codesigning | grep -q "$NEEDS" || { echo "No \"$NEEDS\" certificate in the keychain."; exit 1; }

if [[ $EDITION == appstore ]]; then
  # Signing comes from project.yml (Release): Apple Distribution + the "Wide Awake Mac App Store" profile.
  xcodebuild -project WideAwake.xcodeproj -scheme "$SCHEME" -configuration Release -archivePath "$OUT/$SCHEME.xcarchive" archive
  cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>export</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Apple Distribution</string>
  <key>installerSigningCertificate</key><string>3rd Party Mac Developer Installer</string>
  <key>provisioningProfiles</key><dict><key>ai.amankumar.wideawake</key><string>Wide Awake Mac App Store</string></dict>
</dict></plist>
PLIST
else
  # Signing comes from project.yml (Release): Developer ID Application, no provisioning profile.
  xcodebuild -project WideAwake.xcodeproj -scheme "$SCHEME" -configuration Release -archivePath "$OUT/$SCHEME.xcarchive" archive
  cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>developer-id</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Developer ID Application</string>
</dict></plist>
PLIST
fi

xcodebuild -exportArchive -archivePath "$OUT/$SCHEME.xcarchive" -exportPath "$OUT" -exportOptionsPlist "$OUT/ExportOptions.plist"

if [[ $EDITION == direct ]]; then
  APP="$OUT/Wide Awake.app"
  codesign --verify --deep --strict "$APP"
  VERSION=$(defaults read "$PWD/$APP/Contents/Info" CFBundleShortVersionString)
  DMG="$OUT/WideAwake-$VERSION.dmg"
  hdiutil create -volname "Wide Awake" -srcfolder "$APP" -ov -format UDZO "$DMG"
  codesign --sign "Developer ID Application" --timestamp "$DMG"
  if [[ -n "${ASC_KEY_ID:-}" && -n "${ASC_ISSUER_ID:-}" && -n "${ASC_PRIVATE_KEY_PATH:-}" ]]; then
    xcrun notarytool submit "$DMG" --key "$ASC_PRIVATE_KEY_PATH" --key-id "$ASC_KEY_ID" --issuer "$ASC_ISSUER_ID" --wait
  else
    xcrun notarytool submit "$DMG" --keychain-profile wideawake-notary --wait
  fi
  xcrun stapler staple "$DMG"
  spctl --assess --type open --context context:primary-signature -v "$DMG"
  # The website links to releases/latest/download/WideAwake.dmg, so attach this copy to every release too.
  cp "$DMG" "$OUT/WideAwake.dmg"
  echo "Ready: $DMG"
  echo "  Publish it: NOTES=\"What changed\" scripts/publish-direct.sh"
else
  PKG=$(ls "$OUT"/*.pkg)
  pkgutil --check-signature "$PKG" | head -3
  echo "Ready to upload: $PKG"
  echo "  asc builds upload --app <APP_ID> --pkg \"$PKG\" --version <version> --build-number <build>"
fi
