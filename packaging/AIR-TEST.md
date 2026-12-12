# Air test of an ad hoc build (before the notary)

> **Optional since 7 Dec 2026.** The Air now tests the notarised build in the trip itself (`AIR-TRIP.md`, Dave's decision; `RELEASE.md` §1). Use this sheet only for a separate test of a risky build before a sitting.

Build **@BID@** (app @VER@, port commit @COMMIT@). From the P6b ruling: every build that goes to the notary has started on the Air first. **This is testing only:** no signing, no keychain, no credentials. Dave runs it, or an Air session with his OK.

`T=/Volumes/<SSD>/P6-transfer/air-test/@BID@`

1. **Checksums:** `cd "$T" && shasum -a 256 -c SHA256SUMS`: every line OK.
2. **Unzip into a test folder** (not `/Applications`, where the notarised trip-1 apps are):
   ```bash
   mkdir -p ~/osmac-airtest && ditto -x -k "$T/OpenSpace-adhoc.zip" ~/osmac-airtest
   ```
   Copies from the SSD are not quarantined, so Gatekeeper does not stop the ad hoc apps.
   If `~/osmac-airtest` is there from an earlier test, delete it first (`rm -rf ~/osmac-airtest`): it holds test copies only.
3. **Five starts, unattended (about 4 min; leave the Mac alone):**
   ```bash
   bash "$T/startcount.sh" ~/osmac-airtest/OpenSpace-apps/OpenSpace.app 5 "$T/results-startcount"
   ```
   Expect `starts=5 crashes=0 browser_reached=5 clean_exits=5`. (The first start may take longer: OpenSpace downloads its default data on a first start, D3.)
4. **Each start app once:** double-click `~/osmac-airtest/OpenSpace-apps/OpenSpace Desktop.app`, wait for the picture and Safari's page, Cmd-Q; then `OpenSpace Dome.app`, the same.
5. **The launcher, both ways:** double-click `OpenSpace.app`; desktop + authoring, Start, a minute, **Cmd-Q**; again with dome + dome-preview, a minute, **Control-Q**. Both quit cleanly, with no crash dialog. On the Air's one screen both windows open centred on it.
   - **Control-Q in the Dome start app too** *(P7c, 6 Dec)*: start `OpenSpace Dome.app` again, click its window, and press **Control-Q** without opening the console. It should quit within a few seconds. On the Mini it did nothing once, probably because the console was open (`reports/p7/handson-p7b.md`, finding 2).
6. **The desktop window on the Air's screen, measurable** *(P7a review, ruling 3)*: start desktop + authoring from the launcher. Once Earth is on screen:
   - **Set the view:** open the console with the key below Esc (§ or `), and **type** this line (the console takes no paste), then Return:
     ```lua
     dofile('/Volumes/<SSD>/P6-transfer/air-test/@BID@/view.lua')
     ```
     Press Return **once more** (the up arrow brings the line back first): the second run aims with the fixed time. Then close the console with the same key. Earth should be whole, lit and centred, with no orbits and no text on screen.
   - **Then the four stills, in turn:**
     - as it opened (the default window);
     - drag the window's right edge to make it wide; then drag its bottom edge to make it tall;
     - the green button (full screen); then the green button again (back).

     Earth should stay round each time (a brief stretch while the mouse is held is expected). Take each still with Cmd-Shift-4, then Space, then **Option-click** the window (Option leaves out the shadow); it lands on the Desktop. For full screen, Cmd-Shift-3 is fine. Name them `air-g1-default.png`, `air-g2-wide.png`, `air-g3-tall.png`, `air-g4-fullscreen.png` and copy them to `"$T/"`. Quit with Cmd-Q.
   - **The Mini measures them** with `roundness.py`: 1.00 ± 0.01. If the view can't be set, take the stills anyway and say so in `AIR-RESULT.txt`; the eye check then stands, as for P7a.
7. **Write back to the SSD:**
   - any new crash report: `cp ~/Library/Logs/DiagnosticReports/OpenSpace*.ips "$T/"` (only those from today);
   - the logs: `cp ~/Library/Application\ Support/OpenSpace/logs/log*.html "$T/"`;
   - `AIR-RESULT.txt`: one line per step (3–6): pass, or what happened.
8. Delete `~/osmac-airtest` afterwards if you like (the user folder `~/Library/Application Support/OpenSpace/` can stay).
