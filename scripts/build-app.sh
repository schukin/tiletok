#!/bin/bash
# Builds build/TileTok.app from the Swift package.
#
# Signs with the "Apple Development" certificate for DEVELOPMENT_TEAM (from the
# environment), or with CODESIGN_IDENTITY if set
# (use "-" for ad hoc). A stable signing identity keeps the Accessibility
# permission valid across rebuilds; with ad hoc signing you have to re-grant it
# after every build.
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
APP="build/TileTok.app"
DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-YOUR_TEAM_ID}"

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

# Find the team's Apple Development identity: the certificate's OU is the team ID.
IDENTITY=""
while IFS=$'\t' read -r hash name; do
    [[ -z "$hash" ]] && continue
    subject="$(security find-certificate -c "$name" -p 2>/dev/null \
        | openssl x509 -noout -subject 2>/dev/null || true)"
    if [[ "$subject" =~ OU[[:space:]]*=[[:space:]]*${DEVELOPMENT_TEAM}([,/]|$) ]]; then
        IDENTITY="$hash"
        IDENTITY_NAME="$name"
        break
    fi
done < <(security find-identity -v -p codesigning 2>/dev/null \
    | awk -F'"' '/Apple Development/ { split($1, a, " "); print a[2] "\t" $2 }')

if [[ -z "$IDENTITY" ]]; then
    echo "error: no Apple Development certificate for team $DEVELOPMENT_TEAM in the keychain." >&2
    echo "Create one in Xcode (Settings > Accounts > Manage Certificates), or build with" >&2
    echo "CODESIGN_IDENTITY=- for ad hoc signing." >&2
    exit 1
fi

sign "$IDENTITY"

# macOS kills apps signed with a revoked certificate at launch. ("rejected" from
# spctl is expected for development-signed apps and fine for local use.)
assessment="$(spctl --assess -vv "$APP" 2>&1 || true)"
if [[ "$assessment" == *REVOKED* ]]; then
    echo "error: $IDENTITY_NAME has been revoked; create a new one in Xcode." >&2
    exit 1
fi

echo "Built $APP (signed with: $IDENTITY_NAME)"
