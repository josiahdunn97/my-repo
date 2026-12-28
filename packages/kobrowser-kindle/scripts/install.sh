#!/bin/sh
set -e

ZIP_URL=$(curl -sL "https://github.com" \
  | grep -o '"browser_download_url": *"[^"]*kobrowser-kindle-[^"]*\.zip"' \
  | head -n 1 \
  | cut -d'"' -f4)

if [ -z "$ZIP_URL" ]; then
  echo "Error: Could not find kobrowser-kindle release asset."
  exit 1
fi

TMP_ZIP="/tmp/kobrowser-kindle.zip"
curl -sL -o "$TMP_ZIP" "$ZIP_URL"
unzip -o "$TMP_ZIP" -d /mnt/us/
rm -f "$TMP_ZIP"
