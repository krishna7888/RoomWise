#!/usr/bin/env bash
set -Eeuo pipefail

# RoomWise V1 and V2 rollback script
# Run on the Azure VM with root privileges.
# Usage: bash rollback.sh <previous-release-id>

BASE_DIR="/var/www/roomwise"
RELEASES_DIR="$BASE_DIR/releases"
CURRENT="$BASE_DIR/current"

RELEASE_ID="${1:-}"

# ======================================
# Step 1: Validate release ID
# ======================================

if [[ -z "$RELEASE_ID" ]]; then
    echo "ERROR: Previous release ID is required"
    echo "Usage: bash rollback.sh <previous-release-id>"
    exit 1
fi

if [[ ! "$RELEASE_ID" =~ ^roomwise-v(1|2)-[0-9]+$ ]]; then
    echo "ERROR: Invalid release ID"
    exit 1
fi

# Determine expected version from release ID.
if [[ "$RELEASE_ID" == roomwise-v1-* ]]; then
    EXPECTED_VERSION="1.0.0"
else
    EXPECTED_VERSION="2.0.0"
fi

TARGET="$RELEASES_DIR/$RELEASE_ID"

echo "======================================"
echo "Starting RoomWise Rollback"
echo "Target release: $RELEASE_ID"
echo "Expected version: $EXPECTED_VERSION"
echo "======================================"

# ======================================
# Step 2: Verify release directory
# ======================================

if [[ ! -d "$TARGET" || -L "$TARGET" ]]; then
    echo "ERROR: Valid release directory does not exist"
    exit 1
fi

# ======================================
# Step 3: Verify required website files
# ======================================

for file in \
    index.html \
    styles.css \
    app.js \
    logic.js \
    health.json \
    version.json
do
    if [[ ! -f "$TARGET/$file" ]]; then
        echo "ERROR: Missing required file: $file"
        exit 1
    fi
done

echo "Required website files verified"

# ======================================
# Step 4: Validate release metadata
# ======================================

echo "Validating release metadata..."

TARGET_COMMIT="$(
python3 - "$TARGET/version.json" "$EXPECTED_VERSION" <<'PY'
import json
import re
import sys

with open(sys.argv[1], encoding="utf-8") as file:
    data = json.load(file)

expected_version = sys.argv[2]

if data.get("version") != expected_version:
    raise SystemExit("Invalid release version")

commit = data.get("commit")

if not isinstance(commit, str):
    raise SystemExit("Invalid release commit")

if not re.fullmatch(r"[a-fA-F0-9]{40}", commit):
    raise SystemExit("Invalid release commit SHA")

print(commit)
PY
)"

echo "Release metadata verified"
echo "Target version: $EXPECTED_VERSION"
echo "Target commit: $TARGET_COMMIT"

# ======================================
# Step 5: Preserve current release
# ======================================

CURRENT_TARGET=""

if [[ -L "$CURRENT" ]]; then

    CURRENT_TARGET="$(readlink "$CURRENT")"

elif [[ -e "$CURRENT" ]]; then

    echo "ERROR: Current path is not a symbolic link"
    exit 1

fi

echo "Current release: ${CURRENT_TARGET:-none}"

# ======================================
# Step 6: Switch to target release
# ======================================

echo "Activating rollback release..."

TEMP_LINK="$BASE_DIR/current.rollback"

if [[ -e "$TEMP_LINK" || -L "$TEMP_LINK" ]]; then
    echo "ERROR: Temporary rollback path already exists"
    exit 1
fi

ln -s "$TARGET" "$TEMP_LINK"

mv -Tf "$TEMP_LINK" "$CURRENT"

echo "Rollback release activated"

# ======================================
# Step 7: Verify rollback through Nginx
# ======================================

verify_rollback() {

    curl --fail --silent --show-error \
        http://127.0.0.1/ \
        -o /dev/null || return 1

    curl --fail --silent --show-error \
        http://127.0.0.1/health.json \
        -o /dev/null || return 1

    curl --fail --silent --show-error \
        http://127.0.0.1/version.json \
        | python3 -c '
import json
import sys

data = json.load(sys.stdin)

expected_commit = sys.argv[1]
expected_version = sys.argv[2]

if data.get("version") != expected_version:
    raise SystemExit("Incorrect release version")

if data.get("commit") != expected_commit:
    raise SystemExit("Rollback commit mismatch")

print("HTTP rollback verification successful")
' "$TARGET_COMMIT" "$EXPECTED_VERSION"
}

echo "Verifying rollback..."

if ! verify_rollback; then

    echo "ERROR: Rollback verification failed"

    # Restore original release if available.
    if [[ -n "$CURRENT_TARGET" ]]; then

        echo "Restoring original release..."

        RESTORE_LINK="$BASE_DIR/current.restore"

        if [[ -e "$RESTORE_LINK" || -L "$RESTORE_LINK" ]]; then
            echo "ERROR: Temporary restore path already exists"
            exit 1
        fi

        ln -s "$CURRENT_TARGET" "$RESTORE_LINK"

        mv -Tf "$RESTORE_LINK" "$CURRENT"

        echo "Original release pointer restored"

    else

        echo "No original release available"

        rm -f "$CURRENT"

        echo "Failed rollback pointer removed"

    fi

    exit 1
fi

# ======================================
# Step 8: Rollback successful
# ======================================

echo "======================================"
echo "RoomWise Rollback Successful"
echo "======================================"

echo "Restored release: $RELEASE_ID"
echo "Version: $EXPECTED_VERSION"
echo "Commit: $TARGET_COMMIT"
echo "Completed UTC: $(date -u +%FT%TZ)"