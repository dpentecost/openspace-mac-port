#!/bin/bash
# Counts starts of the app, for the browser engine's start-up crash (P6 step 8.6). Self-contained
# (no Python, no repository): copy it anywhere, for example /Users/Shared/p6/ for a clean account.
#
# usage: startcount.sh <OpenSpace.app> <n> [<results folder>]
# Each start: the show binary, --bypassLauncher, profile "default", the dome-preview window;
# wait for the Lua API (port 4681) and 20 s more; add a ScreenSpaceBrowser with a local page
# (the sky browser's engine, CEF); wait 10 s; quit through OpenSpace's shutdown. For each start
# it records how far it got, the exit status, any crash report (copied), and the log.
# Results: <results>/result.txt (one line per start, then the totals), run-<i>.log, crash-<i>.ips.
# Leave the Mac alone while it runs (about 1.5 min per start). Data: the app's own user folder,
# unless OSMAC_SYNC / OSMAC_MRF_CACHE point elsewhere.
set -u
APP=$(cd "${1:?usage: startcount.sh <OpenSpace.app> <n> [results]}" && pwd); N=${2:?n}
OUT=${3:-"$PWD/startcount-$(date +%Y%m%d-%H%M%S)"}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
CR="$HOME/Library/Logs/DiagnosticReports"
PAGE="$OUT/probe.html"
cat > "$PAGE" <<'HTML'
<!doctype html><html><body style="background:#123;color:#fff;font:40px sans-serif">
<p>OpenSpace browser probe</p><p id="t"></p>
<script>setInterval(function(){document.getElementById('t').textContent=new Date().toISOString()},200)</script>
</body></html>
HTML
lua() {  # lua <script>: one Lua call through the API (newline-separated JSON), no reply read
  local s=${1//\\/\\\\}; s=${s//\"/\\\"}
  { printf '{"type":"apiHandshake","apiVersion":{"major":1,"minor":0,"patch":0}}\n'
    printf '{"topic":1,"type":"luascript","payload":{"script":"%s","return":false,"shouldBeSynchronized":false}}\n' "$s"
    sleep 1; } | /usr/bin/nc -w 3 127.0.0.1 4681 >/dev/null 2>&1
}
{ echo "startcount: $APP, $N starts, $(date '+%F %T'), macOS $(sw_vers -productVersion), user $(id -un)"
  echo "bundle $(/usr/bin/plutil -extract CFBundleVersion raw "$APP/Contents/Info.plist" 2>/dev/null)"; } > "$OUT/result.txt"
for i in $(seq 1 "$N"); do
  touch "$OUT/.mark"; t0=$(date +%s)
  "$APP/Contents/MacOS/OpenSpace" --bypassLauncher --profile default \
    --config '${CONFIG}/dome-preview.json' > "$OUT/run-$i.log" 2>&1 &
  pid=$!; phase=start
  for _ in $(seq 1 600); do  # a first start may download data: up to 10 min
    /usr/sbin/lsof -nP -iTCP:4681 -sTCP:LISTEN >/dev/null 2>&1 && { phase=api; break; }
    kill -0 $pid 2>/dev/null || break; sleep 1
  done
  if [ $phase = api ]; then
    sleep 20; kill -0 $pid 2>/dev/null && phase=loaded
    lua "openspace.addScreenSpaceRenderable({Type='ScreenSpaceBrowser', Identifier='CefProbe', Url='file://$PAGE', Dimensions={800, 600}})"
    sleep 10; kill -0 $pid 2>/dev/null && phase=browser
    lua "openspace.toggleShutdown()"
  fi
  for _ in $(seq 1 60); do kill -0 $pid 2>/dev/null || break; sleep 1; done
  kill -0 $pid 2>/dev/null && { kill -9 $pid; phase="$phase-hung"; }
  wait $pid 2>/dev/null; rc=$?
  crash=$(find "$CR" -name 'OpenSpace*.ips' -newer "$OUT/.mark" 2>/dev/null | head -1)
  [ -n "$crash" ] && cp "$crash" "$OUT/crash-$i.ips"
  shut=$(grep -c 'Finished destroying modules' "$OUT/run-$i.log" 2>/dev/null); shut=${shut:-0}
  echo "start $i: reached=$phase exit=$rc crash=${crash:+yes}${crash:-no} shutdown_line=$shut seconds=$(( $(date +%s) - t0 ))" | tee -a "$OUT/result.txt"
  sleep 3
done
{ echo "starts=$N crashes=$(grep -c 'crash=yes' "$OUT/result.txt") browser_reached=$(grep -c 'reached=browser' "$OUT/result.txt") clean_exits=$(grep -c 'exit=0 ' "$OUT/result.txt")"; } | tee -a "$OUT/result.txt"
rm -f "$OUT/.mark"
