#!/bin/bash
# The script inside "OpenSpace Desktop.app" and "OpenSpace Dome.app", at Contents/Resources/start.sh,
# run by their compiled executable (packaging/start-stub.c); packaging/make-bundle.sh fills in
# @PROFILE@ and @CONFIG@. Starts the show binary of OpenSpace.app with no launcher:
# the app beside this one, else /Applications/OpenSpace.app. The web UI opens in Safari once
# it is up (open-ui.sh, in a session of its own); then this script becomes the show (exec),
# so nothing stays between the Dock and OpenSpace.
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
  exec /bin/bash "$APP/Contents/Resources/open-ui.sh"
fi
/usr/bin/nohup /bin/bash "$APP/Contents/Resources/open-ui.sh" >/dev/null 2>&1 &
disown
exec "$APP/Contents/MacOS/OpenSpace" --bypassLauncher --profile @PROFILE@ --config '${CONFIG}/@CONFIG@'
