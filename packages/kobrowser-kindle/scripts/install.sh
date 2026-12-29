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

TMP_DIR=$(mktemp -d "$ROOT/.kobrowser-install.XXXXXX")
VERSIONS_URL="https://josiahdunn97.github.io/my-repo/packages/kobrowser-kindle/versions.json"

# ZenPM treats packages with a source repository as source packages and does
# not export the selected release URL. Resolve the newest Kindle ZIP from the
# repository's versions.json when those asset variables are absent.
if [ -z "$ASSET_URL" ] || [ -z "$ASSET_NAME" ]; then
  echo "Resolving the KOBrowser Kindle release asset"
  curl -fLsS --retry 2 --connect-timeout 20 -o "$TMP_DIR/versions.json" "$VERSIONS_URL"

  ASSET_RECORD=$(awk -v wanted="$ASSET_NAME" '
    function unquote(line) {
      sub(/^.*:[[:space:]]*"/, "", line)
      sub(/".*$/, "", line)
      return line
    }
    /"name"[[:space:]]*:/ {
      value=unquote($0)
      if (value ~ /^kobrowser-kindle-[^"]+\.zip$/) {
        candidate=value
        url=""
        size=""
        digest=""
      }
    }
    candidate != "" && /"url"[[:space:]]*:/ {
      url=unquote($0)
    }
    candidate != "" && /"size"[[:space:]]*:/ {
      value=$0
      sub(/^.*:[[:space:]]*/, "", value)
      sub(/[,[:space:]]*$/, "", value)
      size=value
    }
    candidate != "" && /"digest"[[:space:]]*:/ {
      digest=unquote($0)
      sub(/^sha256:/, "", digest)
      if ((wanted == "" || wanted == candidate) && url != "" && size != "" && digest != "") {
        printf "%s\t%s\t%s\t%s\n", candidate, url, size, digest
        exit
      }
      candidate=""
    }
  ' "$TMP_DIR/versions.json")

  if [ -z "$ASSET_RECORD" ]; then
    echo "Error: no matching KOBrowser Kindle ZIP was found in versions.json."
    exit 1
  fi

  set -- $ASSET_RECORD
  ASSET_NAME=$1
  ASSET_URL=$2
  EXPECTED_SIZE=$3
  EXPECTED_SHA=$4
else
  EXPECTED_SHA=""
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

# Resolve the published checksum if ZenPM supplied the URL directly.
if [ -z "$EXPECTED_SHA" ]; then
  curl -fLsS --retry 2 --connect-timeout 20 -o "$TMP_DIR/versions.json" "$VERSIONS_URL"
  EXPECTED_SHA=$(awk -v wanted="$ASSET_NAME" '
    function unquote(line) {
      sub(/^.*:[[:space:]]*"/, "", line)
      sub(/".*$/, "", line)
      return line
    }
    /"name"[[:space:]]*:/ {
      value=unquote($0)
      in_asset=(value == wanted)
    }
    in_asset && /"digest"[[:space:]]*:/ {
      value=unquote($0)
      sub(/^sha256:/, "", value)
      print value
      exit
    }
  ' "$TMP_DIR/versions.json")
fi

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
