#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DEST="/Applications/Quickshift.app"
LAUNCH_AGENT="$HOME/Library/LaunchAgents/com.local.quickshift.plist"

"$ROOT_DIR/scripts/build_app.sh"

# Stop any running instance cleanly before replacing bundle.
pkill -x Quickshift 2>/dev/null || true
sleep 0.3

rm -rf "$APP_DEST"
cp -R "$ROOT_DIR/dist/Quickshift.app" "$APP_DEST"

# Install LaunchAgent so Quickshift starts automatically on login.
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$LAUNCH_AGENT" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.local.quickshift</string>
  <key>ProgramArguments</key>
  <array>
    <string>$APP_DEST/Contents/MacOS/Quickshift</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <false/>
  <key>ProcessType</key>
  <string>Interactive</string>
  <key>LimitLoadToSessionType</key>
  <string>Aqua</string>
</dict>
</plist>
EOF

echo "Disabling native Spotlight ⌘Space shortcut and launching Quickshift..."
open -a "$APP_DEST"

echo "Done! Installed at $APP_DEST"
