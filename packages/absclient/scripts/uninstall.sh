#!/bin/sh
set -e

PLUGINS_DIR="${1:-/mnt/us/koreader/plugins}"
PLUGIN_DIR="${PLUGINS_DIR}/absclient.koplugin"
TMP_ZIP="${PLUGINS_DIR}/absclient.koplugin.tmp.zip"

rm -rf "$PLUGIN_DIR"
rm -f "$TMP_ZIP"
