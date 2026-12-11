#!/bin/sh
# Post-install helper: bootstrap the Waydroid Android subsystem.
set -e
command -v waydroid >/dev/null 2>&1 || { echo "waydroid not installed" >&2; exit 1; }
sudo waydroid init -s GAPPS
sudo systemctl enable --now waydroid-container
echo "Waydroid initialized. Launch with: waydroid show-full-ui"
