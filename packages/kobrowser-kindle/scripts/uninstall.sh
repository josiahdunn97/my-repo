#!/bin/sh
set -eu

# Remove the correctly installed release layout.
rm -rf /mnt/us/kobrowser \
       /mnt/us/koreader/plugins/kobrowser.koplugin \
       /mnt/us/extensions/kobrowser \
       /mnt/us/documents/KOBrowser.sh

# Remove the legacy ZenPM generic-plugin extraction layout from v0.1.7.
rm -rf /mnt/us/koreader/plugins/kobrowser-kindle.koplugin
