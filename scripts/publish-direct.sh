#!/bin/zsh
# Publishes the DMG that `scripts/release.sh direct` built: the GitHub release (if it doesn't exist yet),
# then the Homebrew cask in onlyoneaman/homebrew-tap, through the GitHub API with your gh login.
#   NOTES="What changed" scripts/publish-direct.sh
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=build/release
TAP=onlyoneaman/homebrew-tap
CASK_PATH=Casks/wideawake.rb
VERSION=$(defaults read "$PWD/$OUT/Wide Awake.app/Contents/Info" CFBundleShortVersionString)
DMG="$OUT/WideAwake-$VERSION.dmg"
[[ -f $DMG && -f $OUT/WideAwake.dmg ]] || { echo "Run scripts/release.sh direct first."; exit 1; }

if ! gh release view "v$VERSION" >/dev/null 2>&1; then
  gh release create "v$VERSION" "$DMG" "$OUT/WideAwake.dmg" --title "Wide Awake $VERSION" --notes "${NOTES:?set NOTES to the release notes}"
fi

SHA=$(shasum -a 256 "$DMG" | cut -d' ' -f1)
CASK=$(sed -e "s/@VERSION@/$VERSION/" -e "s/@SHA256@/$SHA/" packaging/wideawake.rb)
EXISTING=$(gh api "repos/$TAP/contents/$CASK_PATH" -q .sha 2>/dev/null || true)
ARGS=(-f message="wideawake $VERSION" -f content="$(print -r -- "$CASK" | base64)")
[[ -n $EXISTING ]] && ARGS+=(-f sha="$EXISTING")
gh api -X PUT "repos/$TAP/contents/$CASK_PATH" "${ARGS[@]}" >/dev/null
echo "Published $VERSION: brew install --cask onlyoneaman/tap/wideawake"
