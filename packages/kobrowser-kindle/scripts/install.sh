#!/bin/sh
set -e

HOST_PREFIX="api."
HOST_DOMAIN="github.com"
REPO_PATH="repos/theoneand33/KOBrowser/releases/latest"
API_URL="https://${HOST_PREFIX}${HOST_DOMAIN}/${REPO_PATH}"

ZIP_URL=$(curl -sL "$API_URL" \
  | grep -o '"browser_download_url": *"[^"]*kobrowser-kindle-[^"]*\.zip"' \
  | head -n 1 \
  | cut -d'"' -f4)

if [ -z "$ZIP_URL" ]; then
  echo "Error: Could not find kobrowser-kindle release asset."
  exit 1
fi

TMP_ZIP="/mnt/us/kobrowser-kindle.tmp.zip"
curl -sL -o "$TMP_ZIP" "$ZIP_URL"
unzip -o "$TMP_ZIP" -d /mnt/us/
rm -f "$TMP_ZIP"
