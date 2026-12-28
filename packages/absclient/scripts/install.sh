#!/bin/sh
set -e

HOST_PREFIX="api."
HOST_DOMAIN="github.com"
REPO_PATH="repos/josiahdunn97/absclient.koplugin/releases/latest"
API_URL="https://${HOST_PREFIX}${HOST_DOMAIN}/${REPO_PATH}"
ASSET_NAME="absclient.koplugin.zip"
PLUGINS_DIR="${1:-/mnt/us/koreader/plugins}"
PLUGIN_DIR="${PLUGINS_DIR}/absclient.koplugin"

ZIP_URL=$(curl -sL "$API_URL" \
  | grep -o "\"browser_download_url\": *\"[^\"]*${ASSET_NAME}\"" \
  | head -n 1 \
  | cut -d'"' -f4)

if [ -z "$ZIP_URL" ]; then
  echo "Error: Could not find ${ASSET_NAME} release asset."
  exit 1
fi

mkdir -p "$PLUGINS_DIR"
TMP_ZIP="${PLUGINS_DIR}/absclient.koplugin.tmp.zip"
curl -sL -o "$TMP_ZIP" "$ZIP_URL"

rm -rf "$PLUGIN_DIR"
unzip -o "$TMP_ZIP" -d "$PLUGINS_DIR"
rm -f "$TMP_ZIP"

if [ ! -d "$PLUGIN_DIR" ] && [ -f "${PLUGINS_DIR}/_meta.lua" ]; then
  mkdir -p "$PLUGIN_DIR"
  mv "${PLUGINS_DIR}"/*.lua "${PLUGINS_DIR}"/*.koplugin 2>/dev/null || true
fi
