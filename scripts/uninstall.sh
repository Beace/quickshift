#!/usr/bin/env bash
set -euo pipefail

APP_DEST="/Applications/Quickshift.app"
LAUNCH_AGENT="$HOME/Library/LaunchAgents/com.local.quickshift.plist"

echo "Stopping Quickshift..."
pkill -x Quickshift 2>/dev/null || true

if [[ -x "$APP_DEST/Contents/MacOS/Quickshift" ]]; then
  echo "Restoring native Spotlight ⌘Space shortcut..."
  "$APP_DEST/Contents/MacOS/Quickshift" --restore-spotlight || true
fi

if [[ -f "$LAUNCH_AGENT" ]]; then
  rm -f "$LAUNCH_AGENT"
  echo "Removed LaunchAgent $LAUNCH_AGENT"
fi

if [[ -d "$APP_DEST" ]]; then
  rm -rf "$APP_DEST"
  echo "Removed $APP_DEST"
fi

echo "Uninstalled Quickshift and restored native Spotlight shortcut."
