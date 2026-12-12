#!/bin/bash
# Installed as OpenSpace.app/Contents/Resources/open-ui.sh. Waits (up to 15 min) for
# OpenSpace's web UI on port 4680, then shows it in Safari: a tab that already shows it is
# reused (reloaded), else a new tab. Controlling Safari asks the user once; without that
# permission the URL is opened with `open`, which needs none. Started by the launcher
# (patch 0036) in a session of its own just before the show starts, and by the start apps.
# It is never part of the show's process group, and exits once the UI is shown.
# Safari is never brought to the front (P7d step 3): no `activate`, and `open -g` for the
# fallback. Measured on macOS 27: Safari launched by AppleScript's `tell` stays behind
# too, so no focus is handed back (reports/p7d/safari.md).
URL="http://localhost:4680/"
show_ui() {
  /usr/bin/osascript - "$URL" >/dev/null 2>&1 <<'APPLESCRIPT' || /usr/bin/open -g -a Safari "$URL"
on run argv
  set theURL to item 1 of argv
  tell application "Safari"
    repeat with w in windows
      repeat with t in tabs of w
        if (URL of t) starts with theURL then
          set URL of t to theURL
          set current tab of w to t
          set index of w to 1
          return
        end if
      end repeat
    end repeat
    if (count of windows) is 0 then make new document
    tell window 1 to set current tab to (make new tab with properties {URL:theURL})
  end tell
end run
APPLESCRIPT
}
for _ in $(seq 1 900); do
  if /usr/sbin/lsof -nP -iTCP:4680 -sTCP:LISTEN >/dev/null 2>&1; then
    sleep 2; show_ui; exit 0
  fi
  sleep 1
done
exit 1
