#!/bin/sh
set -eu

ROOT="/mnt/us"
TMP_DIR=""
cleanup() {
  if [ -n "$TMP_DIR" ] && [ -d "$TMP_DIR" ]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT HUP INT TERM

ASSET_URL="${ZENPM_PACKAGE_ASSET_URL:-}"
ASSET_NAME="${ZENPM_PACKAGE_SOURCE_ASSET:-}"
EXPECTED_SIZE="${ZENPM_PACKAGE_ASSET_SIZE:-}"

if [ -z "$ASSET_URL" ] || [ -z "$ASSET_NAME" ]; then
  echo "Error: ZenPM did not provide the selected KOBrowser release asset."
  echo "Asset URL: $ASSET_URL"
  echo "Asset name: $ASSET_NAME"
  exit 1
fi

case "$ASSET_NAME" in
  kobrowser-kindle-*.zip) ;;
  *)
    echo "Error: unexpected Kindle release asset: $ASSET_NAME"
    exit 1
    ;;
esac

case "$ASSET_URL" in
  https://github.com/theoneand33/KOBrowser/releases/download/*/"$ASSET_NAME") ;;
  *)
    echo "Error: release URL does not match the expected KOBrowser asset."
    exit 1
    ;;
esac

TMP_DIR=$(mktemp -d "$ROOT/.kobrowser-install.XXXXXX")
ZIP="$TMP_DIR/$ASSET_NAME"
STAGE="$TMP_DIR/extracted"

echo "Downloading $ASSET_NAME"
curl -fLsS --retry 2 --connect-timeout 20 -o "$ZIP" "$ASSET_URL"

if [ ! -s "$ZIP" ]; then
  echo "Error: downloaded archive is empty."
  exit 1
fi

if [ -n "$EXPECTED_SIZE" ]; then
  ACTUAL_SIZE=$(wc -c < "$ZIP" | tr -d ' ')
  if [ "$ACTUAL_SIZE" != "$EXPECTED_SIZE" ]; then
    echo "Error: archive size mismatch (expected $EXPECTED_SIZE, got $ACTUAL_SIZE)."
    exit 1
  fi
fi

# Verify the archive against the SHA-256 published in this repository's
# versions.json for the exact asset selected by ZenPM.
VERSIONS_URL="https://josiahdunn97.github.io/my-repo/packages/kobrowser-kindle/versions.json"
curl -fLsS --retry 2 --connect-timeout 20 -o "$TMP_DIR/versions.json" "$VERSIONS_URL"
EXPECTED_SHA=$(awk -v wanted="$ASSET_NAME" '
  /"name"[[:space:]]*:/ {
    line=$0
    sub(/^.*"name"[[:space:]]*:[[:space:]]*"/, "", line)
    sub(/".*$/, "", line)
    in_asset=(line == wanted)
  }
  in_asset && /"digest"[[:space:]]*:/ {
    line=$0
    sub(/^.*"sha256:/, "", line)
    sub(/".*$/, "", line)
    print line
    exit
  }
' "$TMP_DIR/versions.json")

if [ -z "$EXPECTED_SHA" ]; then
  echo "Error: no SHA-256 digest found for $ASSET_NAME in versions.json."
  exit 1
fi

if command -v sha256sum >/dev/null 2>&1; then
  ACTUAL_SHA=$(sha256sum "$ZIP" | awk '{print $1}')
elif command -v shasum >/dev/null 2>&1; then
  ACTUAL_SHA=$(shasum -a 256 "$ZIP" | awk '{print $1}')
elif command -v openssl >/dev/null 2>&1; then
  ACTUAL_SHA=$(openssl dgst -sha256 "$ZIP" | awk '{print $NF}')
else
  echo "Error: no SHA-256 utility is available on this Kindle."
  exit 1
fi

if [ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]; then
  echo "Error: SHA-256 verification failed for $ASSET_NAME."
  exit 1
fi

echo "SHA-256 verified."
echo "Checking ZIP integrity"
unzip -tq "$ZIP"

mkdir "$STAGE"
unzip -q "$ZIP" -d "$STAGE"

# Validate the upstream release layout before touching the live installation.
for required in \
  kobrowser/run.sh \
  koreader/plugins/kobrowser.koplugin/main.lua \
  koreader/plugins/kobrowser.koplugin/_meta.lua \
  extensions/kobrowser \
  documents/KOBrowser.sh
do
  if [ ! -e "$STAGE/$required" ]; then
    echo "Error: release archive is missing $required"
    exit 1
  fi
done

# Refuse to overwrite an unrelated or pre-existing installation.
for destination in \
  "$ROOT/kobrowser" \
  "$ROOT/koreader/plugins/kobrowser.koplugin" \
  "$ROOT/extensions/kobrowser" \
  "$ROOT/documents/KOBrowser.sh"
do
  if [ -e "$destination" ]; then
    echo "Error: destination already exists: $destination"
    echo "Remove the existing KOBrowser installation before retrying."
    exit 1
  fi
done

mkdir -p "$ROOT/koreader/plugins" "$ROOT/extensions" "$ROOT/documents"

# Install each validated component at the Kindle USB-storage root.
mv "$STAGE/kobrowser" "$ROOT/"
mv "$STAGE/koreader/plugins/kobrowser.koplugin" "$ROOT/koreader/plugins/"
mv "$STAGE/extensions/kobrowser" "$ROOT/extensions/"
mv "$STAGE/documents/KOBrowser.sh" "$ROOT/documents/"

echo "KOBrowser for Kindle installed successfully."
