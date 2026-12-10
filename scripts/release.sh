#!/bin/zsh
# Builds a release of either edition.
#   scripts/release.sh direct     Developer ID signed, notarized, stapled DMG in build/release/
#   scripts/release.sh appstore   App Store package uploaded to App Store Connect
# Needs an "Apple Distribution" (appstore) or "Developer ID Application" (direct) certificate for
# DEVELOPMENT_TEAM in Config/Local.xcconfig. Direct also needs a notarytool keychain profile:
#   xcrun notarytool store-credentials pilotlight-notary --apple-id <id> --team-id <team>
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
  direct)   SCHEME=PilotLight;         METHOD=developer-id;       NEEDS="Developer ID Application" ;;
  appstore) SCHEME=PilotLightAppStore; METHOD=app-store-connect;  NEEDS="Apple Distribution" ;;
  *) echo "usage: scripts/release.sh direct|appstore"; exit 1 ;;
esac
security find-identity -v -p codesigning | grep -q "$NEEDS" || { echo "No \"$NEEDS\" certificate in the keychain."; exit 1; }

xcodebuild -project PilotLight.xcodeproj -scheme "$SCHEME" -configuration Release \
  -archivePath "$OUT/$SCHEME.xcarchive" archive \
  CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="$NEEDS" -allowProvisioningUpdates

cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>$METHOD</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>automatic</string>
  $([[ $EDITION == appstore ]] && echo '<key>destination</key><string>upload</string>')
</dict></plist>
PLIST

xcodebuild -exportArchive -archivePath "$OUT/$SCHEME.xcarchive" -exportPath "$OUT" \
  -exportOptionsPlist "$OUT/ExportOptions.plist" -allowProvisioningUpdates

if [[ $EDITION == direct ]]; then
  APP="$OUT/Pilot Light.app"
  codesign --verify --deep --strict "$APP"
  VERSION=$(defaults read "$PWD/$APP/Contents/Info" CFBundleShortVersionString)
  DMG="$OUT/PilotLight-$VERSION.dmg"
  hdiutil create -volname "Pilot Light" -srcfolder "$APP" -ov -format UDZO "$DMG"
  codesign --sign "Developer ID Application" --timestamp "$DMG"
  xcrun notarytool submit "$DMG" --keychain-profile pilotlight-notary --wait
  xcrun stapler staple "$DMG"
  spctl --assess --type open --context context:primary-signature -v "$DMG"
  echo "Ready: $DMG"
else
  echo "Uploaded to App Store Connect. Finish the version in App Store Connect."
fi
