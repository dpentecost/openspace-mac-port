# Air test of an ad hoc build (before the notary)

Build **@BID@** (app @VER@, port commit @COMMIT@). From the P6b ruling: every build that goes to the notary has started on the Air first. **This is testing only:** no signing, no keychain, no credentials. Dave runs it, or an Air session with his OK.

`T=/Volumes/<SSD>/P6-transfer/air-test/@BID@`

1. **Checksums:** `cd "$T" && shasum -a 256 -c SHA256SUMS`: every line OK.
2. **Unzip into a test folder** (not `/Applications`, where the notarised trip-1 apps are):
   ```bash
   mkdir -p ~/osmac-airtest && ditto -x -k "$T/OpenSpace-adhoc.zip" ~/osmac-airtest
   ```
   Copies from the SSD are not quarantined, so Gatekeeper does not stop the ad hoc apps.
3. **Five starts, unattended (about 4 min; leave the Mac alone):**
   ```bash
   bash "$T/startcount.sh" ~/osmac-airtest/OpenSpace-apps/OpenSpace.app 5 "$T/results-startcount"
   ```
   Expect `starts=5 crashes=0 browser_reached=5 clean_exits=5`. (The first start may take longer: OpenSpace downloads its default data on a first start, D3.)
4. **Each start app once:** double-click `~/osmac-airtest/OpenSpace-apps/OpenSpace Desktop.app`, wait for the picture and Safari's page, Cmd-Q; then `OpenSpace Dome.app`, the same.
5. **The launcher, both ways:** double-click `OpenSpace.app`; desktop + authoring, Start, a minute, **Cmd-Q**; again with dome + dome-preview, a minute, **Control-Q**. Both quit cleanly, with no crash dialog. On the Air's one screen both windows open centred on it.
6. **The desktop window on the Air's screen:** start desktop + authoring from the launcher. Once Earth is on screen, scroll out until the whole of Earth shows, then in turn:
   - as it opened (the default window);
   - drag the window's right edge to make it wide, then its bottom edge to make it tall;
   - the green button (full screen), then the green button again (back);

   Earth should stay round each time (a brief stretch while the mouse is held is expected). Take a still of the window at each: Cmd-Shift-4, then Space, then click the window; it lands on the Desktop. Name them `air-g1-default.png`, `air-g2-wide.png`, `air-g3-tall.png`, `air-g4-fullscreen.png` and copy them to `"$T/"`. Quit with Cmd-Q.
7. **Write back to the SSD:**
   - any new crash report: `cp ~/Library/Logs/DiagnosticReports/OpenSpace*.ips "$T/"` (only those from today);
   - the logs: `cp ~/Library/Application\ Support/OpenSpace/logs/log*.html "$T/"`;
   - `AIR-RESULT.txt`: one line per step (3–6): pass, or what happened.
8. Delete `~/osmac-airtest` afterwards if you like (the user folder `~/Library/Application Support/OpenSpace/` can stay).
