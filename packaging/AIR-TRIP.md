# One sitting on the Air: sign, notarise, then test the notarised build

Build **@BID@** (app @VER@, port commit @COMMIT@). Dave decided this on 7 Dec 2026 (`PROCESS-NEXT.md`, A and B). It replaces the two sittings of P6–P7: the ad hoc test first (`packaging/AIR-TEST.md`), then a trip to sign and notarise. **Notarising isn't publishing:** if the test fails, this build is simply not released, and the Mini fixes it.

For the Air session, or Dave. About 45 minutes: 10 to sign and notarise, then about 30 for the test (and 10 more, unattended, if the folder has `air-points.py`, step 4f). The test needs Dave for steps 4a and 4c–4e.

## The rules (as `P6-AIR-NOTARISE.md`)

- **No key exported, no password read or typed by the session.** No `notarytool store-credentials`.
- **A keychain dialog** ("codesign wants to use the key…") is Dave's to answer.
- **Nothing secret goes in the shared folder.** It lives on the Mini.
- **Don't change the bundle or the scripts.** A fix goes back to the Mini.
- **The identity comes from the Air's own `~/osmac-identity.txt`,** never from the Mini.

## Where things are

- **The shared folder:** the Mini's `osmac-transfer`, mounted on the Air at `@T@`. If it isn't mounted: in the Finder, Go ▸ Connect to Server, `smb://@MINI@.local/osmac-transfer`. The Air's keychain keeps the Mini's password after the first time.
- **In:** `@T@/to-air/@BID@/`. **Out:** `@T@/from-air/@BID@/`.
- **The identity (once):** if `~/osmac-identity.txt` isn't on the Air, copy it from the SSD's `P6-transfer/from-air/first-run/identity.txt`. It holds the identity's and the profile's names, not a key.

## Steps

### 1. Check what came from the Mini

```bash
T=@T@; B=@BID@; IN="$T/to-air/$B"; OUT="$T/from-air/$B"; mkdir -p "$OUT"
cd "$IN" && shasum -a 256 -c SHA256SUMS | tee "$OUT/checksums-in.txt"
find "$IN" \( -name '*.p12' -o -name '*.p8' -o -name '*.pem' -o -name '*.key' \) -print
```

Every line should say OK, and `find` should print nothing. Otherwise **stop** and tell Dave.

### 2. Sign, notarise and staple

As `P6-AIR-NOTARISE.md` B2: read the script first, then run it.

```bash
source ~/osmac-identity.txt
WORKDIR="$HOME/osmac-notarise/$B"   # scratch on the Air's own disk
bash "$IN/packaging/sign-and-notarise.sh" --in "$IN" --out "$OUT" --work "$WORKDIR" \
     --identity "$IDENTITY" --profile "$PROFILE" 2>&1 | tee "$OUT/script-output.txt"
```

- **Accepted:** go on to step 4.
- **Anything else:** go to step 3.

### 3. If notarisation fails

As `P6-AIR-NOTARISE.md` B3:
- the notary's log is in `$OUT`;
- write `$OUT/TRIP.txt` (the trip number, and one line on what the log says);
- stop, and tell Dave.

After three failed trips on the same build line, Dave asks the consultant.

### 4. Test the notarised build (the shipped DMG, as a user gets it)

**a. A user's first open (Gatekeeper).** Copy the DMG to Downloads, and mark it as downloaded:
```bash
DMG=$(ls "$OUT"/*.dmg); cp "$DMG" ~/Downloads/
xattr -w com.apple.quarantine "0083;$(printf %x $(date +%s));Safari;$(uuidgen)" ~/Downloads/"$(basename "$DMG")"
mkdir -p "$OUT/airtest"
```
Dave then:
1. opens the DMG in Downloads;
2. drags the three apps into **Applications**, choosing Replace;
3. ejects the DMG;
4. opens **OpenSpace** from Applications.

The prompt should say "downloaded from the Internet… Apple checked it for malicious software and none was detected". Screenshot it, click **Open**, then Cmd-Q. The screenshot goes into `$OUT/airtest/`, named `gatekeeper.png`.

**b. Five starts, unattended** (about 8 minutes; leave the Mac alone):
```bash
bash "$IN/startcount.sh" /Applications/OpenSpace.app 5 "$OUT/airtest/startcount"
```
Expect `starts=5 crashes=0 browser_reached=5 clean_exits=5`.

**c. Each start app once** (Dave):
- **OpenSpace Desktop:** wait for the picture and the controls in the window (0.7.1 and later: no Safari page), then Cmd-Q.
- **OpenSpace Dome:** wait for the picture, click its window, then **Control-Q**, with the console not opened. You should see the countdown, then it quits.

**d. The launcher, both ways** (Dave):
- desktop + authoring, Start, a minute, **Cmd-Q**;
- dome + dome-preview, a minute, **Control-Q**.

Both should quit cleanly, with no crash dialog.

**e. The window still(s)** (Dave), as `AIR-TEST.md` step 6:
1. Start desktop + authoring from the launcher. Open the console (the key below Esc) and type this line, then press Return twice:
   ```lua
   dofile('@T@/to-air/@BID@/view.lua')
   ```
2. Close the console.
3. Close any panel of the controls, so the Earth is clear.
4. Take the still with Cmd-Shift-4, Space, then **Option-click** the window, as it opened. Name it `air-g1-default.png` and copy it into `$OUT/airtest/`.

5. **The window by mouse** (0.7.1.413 and later; before that it couldn't be resized): drag a corner to make the window wide, and take a still the same way, `air-g2-wide.png`; make it tall, `air-g3-tall.png`; click the green button for full screen and take it with Cmd-Shift-3, `air-g4-fullscreen.png`. The Earth must stay round, and the controls must keep working. Leave full screen, try the yellow button and bring the window back from the Dock, then quit with the red button.

**f. Points and the Asteroids Companion's buttons, unattended** (only if the folder has `air-points.py`; about 10 minutes, longer if the asteroid data has to be downloaded; leave the Mac alone, with OpenSpace not running):
```bash
/usr/bin/python3 -I "$IN/air-points.py" /Applications/OpenSpace.app "$IN/companion-buttons.json" "$OUT/airtest/points"
```
Expect `points: pass`, 23 lines with `ok`, and `RESULT: PASS`. The frame times are recorded, not judged: the Air is slower than the Mini. **A driver error, a crash or a FAIL fails the test.**

**g. An old date** (P8r, 0.8.0 and later; Dave or the session). Start desktop + authoring from the launcher. Open the console and type:
```lua
openspace.time.setTime("0692-12-21T12:37:42")
```
The clock at the bottom should read 21 Dec 0692 12:37:42. Then type `openspace.time.setTime("2026-12-21T12:00:00")`: it should read that, as typed. Leave OpenSpace open for h.

**h. A splat** (P8r, 0.8.0 and later; about 10 minutes; only if the folder has `air-splat.lua`). In the console:
```lua
dofile('@T@/to-air/@BID@/air-splat.lua')
```
It loads the Temple of the Sun test splat (Dave's own capture: not to be shared), adds a frame-rate line at the top left and goes to about 60 m above the temple. Wait 30 seconds, look at it, and write down the **Avg. FPS** and **Avg. Frametime**. Then type `far()` (about 300 m above it) and write them down again. **There is no mark:** the Air is slower than the Mini. Quit with Cmd-Q, then check for crash reports (step i's `find` line). **If it crashes or the picture breaks up, write that down: the splat module then comes out of the release.**

**i. Write it back:**
```bash
cp ~/Library/Application\ Support/OpenSpace/logs/log*.html "$OUT/airtest/"
find ~/Library/Logs/DiagnosticReports -name 'OpenSpace*.ips' -newer "$OUT/checksums-in.txt" -exec cp {} "$OUT/airtest/" \;
```
Then write `$OUT/airtest/AIR-RESULT.txt`, one line per step (4a–4h): pass, or what happened, with the two frame rates of 4h.

### 5. Finish

```bash
( cd "$OUT" && find . -type f ! -name SHA256SUMS ! -name .DS_Store -print0 | sort -z | xargs -0 shasum -a 256 > SHA256SUMS )
bash "$IN/packaging/check-no-secrets.sh" "$OUT"
```

- Delete `$WORKDIR` if you like. It holds signed copies only.
- Tell Dave:
  - the notary's result (Accepted);
  - the start count;
  - AIR-RESULT's lines.

The Mini reads everything from the shared folder; no SSD.

**The Air keeps the tested build in Applications.** If the build isn't released, the next sitting replaces it.
