#!/usr/bin/env bash
set -Eeuo pipefail

# RoomWise V1 and V2 deployment script
# Intended to run on the Azure VM through Azure Run Command.

: "${STORAGE_ACCOUNT:?STORAGE_ACCOUNT is required}"
: "${BLOB_CONTAINER:?BLOB_CONTAINER is required}"
: "${RELEASE_ZIP:?RELEASE_ZIP is required}"
: "${RELEASE_SHA:?RELEASE_SHA is required}"
: "${VM_IDENTITY_CLIENT_ID:?VM_IDENTITY_CLIENT_ID is required}"

# ======================================
# Validate release ZIP name
# ======================================

if [[ ! "$RELEASE_ZIP" =~ ^roomwise-v(1|2)-[0-9]+\.zip$ ]]; then
    echo "Invalid release ZIP name"
    exit 1
fi

# ======================================
# Validate commit SHA
# ======================================

if [[ ! "$RELEASE_SHA" =~ ^[a-fA-F0-9]{40}$ ]]; then
    echo "Invalid commit SHA"
    exit 1
fi

# ======================================
# Release configuration
# ======================================

BASE_DIR="/var/www/roomwise"

RELEASE_ID="${RELEASE_ZIP%.zip}"
RELEASE_DIR="$BASE_DIR/releases/$RELEASE_ID"

# Determine expected version from release name.
if [[ "$RELEASE_ID" == roomwise-v1-* ]]; then
    EXPECTED_VERSION="1.0.0"
else
    EXPECTED_VERSION="2.0.0"
fi

CURRENT="$BASE_DIR/current"
NEXT="$BASE_DIR/current.next"

WORK_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "$WORK_DIR"
}

trap cleanup EXIT

echo "======================================"
echo "Starting RoomWise Deployment"
echo "Release: $RELEASE_ID"
echo "Version: $EXPECTED_VERSION"
echo "======================================"

# ======================================
# Step 1: Authenticate with Azure
# ======================================

echo "Authenticating with Azure Managed Identity..."

az login \
    --identity \
    --client-id "$VM_IDENTITY_CLIENT_ID" \
    --allow-no-subscriptions \
    --output none

echo "Azure authentication successful"

# ======================================
# Step 2: Download release artifact
# ======================================

echo "Downloading release ZIP..."

az storage blob download \
    --account-name "$STORAGE_ACCOUNT" \
    --container-name "$BLOB_CONTAINER" \
    --name "$RELEASE_ZIP" \
    --file "$WORK_DIR/$RELEASE_ZIP" \
    --auth-mode login \
    --overwrite true \
    --output none

echo "Downloading SHA-256 checksum..."

az storage blob download \
    --account-name "$STORAGE_ACCOUNT" \
    --container-name "$BLOB_CONTAINER" \
    --name "$RELEASE_ZIP.sha256" \
    --file "$WORK_DIR/$RELEASE_ZIP.sha256" \
    --auth-mode login \
    --overwrite true \
    --output none

echo "Artifact download completed"

# ======================================
# Step 3: Verify SHA-256 checksum
# ======================================

cd "$WORK_DIR"

echo "Verifying artifact checksum..."

sha256sum --check "$RELEASE_ZIP.sha256"

echo "Checksum verification successful"

# ======================================
# Step 4: Validate ZIP contents
# ======================================

echo "Validating ZIP contents..."

python3 - "$RELEASE_ZIP" <<'PY'
import sys
import zipfile

expected = {
    "index.html",
    "styles.css",
    "app.js",
    "logic.js",
    "health.json",
    "version.json",
}

with zipfile.ZipFile(sys.argv[1]) as archive:

    names = archive.namelist()

    if len(names) != len(expected):
        raise SystemExit("Unexpected number of ZIP files")

    if set(names) != expected:
        raise SystemExit("Unexpected ZIP contents")

    if archive.testzip() is not None:
        raise SystemExit("ZIP integrity check failed")

print("ZIP validation successful")
PY

# ======================================
# Step 5: Prepare release directory
# ======================================

echo "Preparing release directory..."

mkdir -p "$BASE_DIR/releases"

if [[ -e "$RELEASE_DIR" || -L "$RELEASE_DIR" ]]; then
    echo "Release directory already exists"
    exit 1
fi

mkdir "$RELEASE_DIR"

unzip -q "$RELEASE_ZIP" -d "$RELEASE_DIR"

echo "Release files extracted"

# ======================================
# Step 6: Verify release identity
# ======================================

echo "Verifying release version and commit..."

python3 - \
    "$RELEASE_DIR/version.json" \
    "$RELEASE_SHA" \
    "$EXPECTED_VERSION" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as file:
    release = json.load(file)

expected_sha = sys.argv[2]
expected_version = sys.argv[3]

if release.get("version") != expected_version:
    raise SystemExit("Unexpected release version")

if release.get("commit") != expected_sha:
    raise SystemExit("Commit SHA mismatch")

print("Release identity verified")
PY

# ======================================
# Step 7: Remember previous release
# ======================================

PREVIOUS=""

if [[ -L "$CURRENT" ]]; then

    PREVIOUS="$(readlink "$CURRENT")"

elif [[ -e "$CURRENT" ]]; then

    echo "Current path exists but is not a symbolic link"
    exit 1

fi

echo "Previous release: ${PREVIOUS:-none}"

# ======================================
# Step 8: Activate new release
# ======================================

echo "Activating new release..."

ln -sfn "$RELEASE_DIR" "$NEXT"

mv -Tf "$NEXT" "$CURRENT"

echo "Activated release: $RELEASE_ID"

# ======================================
# Step 9: Verify deployment
# ======================================

echo "Verifying RoomWise through Nginx..."

verify_deployment() {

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

expected_sha = sys.argv[1]
expected_version = sys.argv[2]

assert data["version"] == expected_version
assert data["commit"] == expected_sha

print("HTTP version verification successful")
' "$RELEASE_SHA" "$EXPECTED_VERSION"
}

if ! verify_deployment; then

    echo "Deployment verification failed"

    # Restore previous release.
    if [[ -n "$PREVIOUS" ]]; then

        echo "Restoring previous release..."

        ln -sfn \
            "$PREVIOUS" \
            "$BASE_DIR/current.rollback"

        mv -Tf \
            "$BASE_DIR/current.rollback" \
            "$CURRENT"

        echo "Previous release restored"

    else

        echo "No previous release available"

        rm -f "$CURRENT"

    fi

    exit 1
fi

# ======================================
# Step 10: Deployment successful
# ======================================

echo "======================================"
echo "RoomWise Deployment Successful"
echo "======================================"

echo "Release: $RELEASE_ID"
echo "Version: $EXPECTED_VERSION"
echo "Commit: $RELEASE_SHA"
echo "Completed UTC: $(date -u +%FT%TZ)"