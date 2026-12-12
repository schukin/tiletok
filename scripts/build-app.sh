#!/bin/bash
# Builds build/TileTok.app from the Swift package.
#
# Signs with CODESIGN_IDENTITY if set, otherwise the first "Apple Development"
# identity in the keychain, otherwise ad hoc. A stable signing identity keeps
# the Accessibility permission valid across rebuilds; with ad hoc signing you
# have to re-grant it after every build.
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
APP="build/TileTok.app"

swift build -c "$CONFIG"
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/TileTok" "$APP/Contents/MacOS/TileTok"
cp Resources/Info.plist "$APP/Contents/Info.plist"

sign() {
    codesign --force --options runtime --timestamp=none --sign "$1" "$APP"
}

if [[ -n "${CODESIGN_IDENTITY:-}" ]]; then
    sign "$CODESIGN_IDENTITY"
    echo "Built $APP (signed with: $CODESIGN_IDENTITY)"
    exit 0
fi

# Try each Apple Development identity, skipping revoked certificates (macOS
# kills apps signed with one at launch). "rejected" from spctl is expected for
# development-signed apps and is fine for local use.
while IFS=$'\t' read -r hash name; do
    [[ -z "$hash" ]] && continue
    sign "$hash" 2>/dev/null || continue
    assessment="$(spctl --assess -vv "$APP" 2>&1 || true)"
    if [[ "$assessment" != *REVOKED* ]]; then
        echo "Built $APP (signed with: $name)"
        exit 0
    fi
done < <(security find-identity -v -p codesigning 2>/dev/null \
    | awk -F'"' '/Apple Development/ { split($1, a, " "); print a[2] "\t" $2 }')

sign -
echo "Built $APP (signed ad hoc; re-grant Accessibility after each rebuild)"
