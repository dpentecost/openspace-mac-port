#!/bin/bash
# The script inside "OpenSpace Desktop.app" and "OpenSpace Dome.app", at Contents/Resources/start.sh,
# run by their compiled executable (packaging/start-stub.c); packaging/make-bundle.sh fills in
# @PROFILE@ and @CONFIG@. Starts the show binary of OpenSpace.app with no launcher:
# the app beside this one, else /Applications/OpenSpace.app. The web UI opens in Safari once
# it is up (open-ui.sh, in a session of its own); then this script becomes the show (exec),
# so nothing stays between the Dock and OpenSpace.
# P7e: a build with the in-window GUI has no open-ui.sh, and Safari is left alone. Its Dome app
# uses dome-gui.json (the GUI on the main display, the clean dome on the second); with one
# display it uses dome-preview.json (the GUI over the dome, in one window).
HERE="$(cd "$(dirname "$0")/../../.." && pwd)"
APP=""
for a in "$HERE/OpenSpace.app" "/Applications/OpenSpace.app"; do
  [ -x "$a/Contents/MacOS/OpenSpace" ] && { APP="$a"; break; }
done
if [ -z "$APP" ]; then
  /usr/bin/osascript -e 'display alert "OpenSpace" message "OpenSpace.app was not found beside this app or in Applications." as critical' >/dev/null 2>&1
  exit 1
fi
if /usr/bin/pgrep -x OpenSpace >/dev/null; then  # already running: just show the UI
  [ -f "$APP/Contents/Resources/open-ui.sh" ] && exec /bin/bash "$APP/Contents/Resources/open-ui.sh"
  exit 0
fi
if [ -f "$APP/Contents/Resources/open-ui.sh" ]; then
  /usr/bin/nohup /bin/bash "$APP/Contents/Resources/open-ui.sh" >/dev/null 2>&1 &
  disown
fi
CONFIG="@CONFIG@"
if [ "$CONFIG" = dome-gui.json ]; then
  N=$(/usr/bin/osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSScreen.screens.count' 2>/dev/null)
  [ "${N:-1}" -ge 2 ] 2>/dev/null || CONFIG=dome-preview.json
fi
exec "$APP/Contents/MacOS/OpenSpace" --bypassLauncher --profile @PROFILE@ --config '${CONFIG}/'"$CONFIG"
