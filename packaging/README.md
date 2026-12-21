# OpenSpace for macOS (unofficial port)

This is an **unofficial port** of [OpenSpace](https://www.openspaceproject.com), the open-source astrovisualisation program, to Macs with Apple silicon. It is not made or supported by the OpenSpace project. It is built from OpenSpace's own source (the upstream commit is in **About** and in `LICENSES.md`), with patches for macOS. OpenSpace draws through Mesa's KosmicKrisp and Zink drivers on top of Metal.

## What you need

- **A Mac with Apple silicon** (M1 or later). Intel Macs are not supported.
- **macOS 26.4 or later.** Tested on macOS 26.6 on a MacBook Air (M2) and on macOS 27.0 on a Mac mini (M5 Pro). @AIR_LINE@
- Disk space for OpenSpace's data. It downloads what a scene needs the first time you open it, so the first start of a profile takes longer and needs an internet connection.

## The three apps

| App | What it does |
|---|---|
| **OpenSpace** | Opens the launcher: choose a profile and a window configuration, then Start. |
| **OpenSpace Desktop** | Starts the desktop profile in a window, no launcher. |
| **OpenSpace Dome** | Starts the dome profile, no launcher. With a second display attached, the dome is full screen there, with no menus or text, and the main display shows the controls over a copy of it. With one display, the controls and the dome share a window. |

Keep the three apps together (for example, all in **Applications**). The two start apps look for `OpenSpace.app` beside them, then in **Applications**.

The controls are in the OpenSpace window. The same controls are also at http://localhost:4680 in a browser on this Mac while OpenSpace runs (**Help ▸ Open GUI in Browser**).

For the dome, **attach the second display before you start OpenSpace.**

**Quit** with Cmd-Q or Control-Q in the OpenSpace window. With two windows, the red button closes only the window it is on, and OpenSpace keeps running.

**Before an audience, run each show once.** On a new Mac, in a new user account, or after installing a new version, the graphics driver compiles each shader the first time it is needed and keeps it (`~/.cache/mesa_shader_cache`). So a view seen for the first time can hitch briefly (about 0.2 s). The second run is smooth.

## Profiles and window configurations shipped

| Profile | For |
|---|---|
| `desktop` | A desktop window; line widths for a flat screen. |
| `dome` | A fisheye dome; wider lines; the dashboard off. |
| `dome-show` | The dome profile with every on-screen overlay off, for clean dome and Syphon pictures. |
| `dome-nightsky` | The Night Sky profile for a dome, with the ground dark at night. |

| Window configuration | For |
|---|---|
| `authoring.json` | A desktop window that opens centred at about 80% of the screen. Resize it, move it to another display or make it full screen with the green button: the picture keeps its shape. |
| `dome-preview.json` | A 2048×2048 fisheye master shown in a square window, on a second display when one is attached, otherwise on the main display. |
| `dome-gui.json` | The live dome on two displays: a 2048×2048 dome, tilted 20°, full screen and clean on the second display; the controls over a copy of it on the main display. Needs two displays. |
| `dome-gui-syphon.json` | The same, with the clean dome also sent to Syphon ("OpenSpace dome master"). |
| `render-4096-gui.json` | Offline renders at 4096×4096. The controls have their own window and are not in the saved frames, which are named `Dome_000000.png` and so on. |

The shipped files are read-only. To change one, copy it into your own folder (below) under a new name.

**Two assumptions of the line drawing** (see `SWITCHES.txt`): lines are drawn as quads that assume **a 180° fisheye** and **a square master the size of the framebuffer**. Every shipped dome configuration meets both. A dome with another field of view, or a non-square master, would draw lines at the wrong width.

## Frame rate and vsync

The desktop and dome-preview windows wait for the screen's refresh (vsync on, `"vsync": true`), so OpenSpace shows at most the screen's refresh rate, usually 60 fps. That is smooth, and keeps the Mac cool and quiet.

To see how fast your Mac can draw, turn vsync off in a copy of the window configuration:

1. copy `authoring.json` from `OpenSpace.app/Contents/Resources/OpenSpace/config/` (in the Finder: Control-click `OpenSpace.app` ▸ Show Package Contents) to `~/Library/Application Support/OpenSpace/user/config/`, under a new name such as `authoring-novsync.json`;
2. in the copy, change `"vsync": true` to `false`;
3. in the launcher, choose the copy under **User Configurations**.

The frame counter then rises above the refresh rate. The screen still shows only its refresh rate, the GPU works harder, and full screen may tear.

Don't edit files inside the app. Edit the copy by hand: saving it from the launcher's window editor drops some of the port's settings.

### Window configurations made for 0.6

OpenSpace 0.7 uses a newer SGCT, whose window configurations differ in two places. A configuration you made for 0.6 stops OpenSpace at start ("Cannot find server address") until it is changed:

1. `"masteraddress"` becomes `"serveraddress"`;
2. the `"settings": { "display": { "swapinterval": N } }` block is removed, and each entry under `"nodes"` gets `"vsync": true` (N was 1 or more) or `"vsync": false` (N was 0).

`tools/p7/sgct-config-server.py` in the port's source repository makes both changes: `python3 sgct-config-server.py <file.json>`. The configurations inside the app are already converted.

## Dates before 1962 and after 2099

OpenSpace shows the sky of any date from 3114 BCE to 5000 CE: the Earth turns, tilts and wobbles as it did then, and the planets are where they were.

**The clock.** From 1962 to August 2099 the clock is as before. Outside those years it shows **universal time**, the time of a sundial at Greenwich, which is what history books and almanacs give. Before this version it showed a uniform time that drifts from universal time by about an hour in 692 and more than 20 hours in 3114 BCE. **So a profile, recording or script made with an earlier version and an old date now shows a slightly different moment.** Check its sky before a show.

**Typing an old date.** In the controls' Time panel, type the year with a minus sign for BCE: **−3114 is 3114 BCE**, as the clock shows it. There is no year 0: the year before 1 is −1. (Astronomers and ISO count differently, and call 3114 BCE −3113.) In Lua, write `openspace.time.setTime("3114 B.C. AUG 11 12:00:00")` or `openspace.time.setTime(openspace.time.jd(584283))`. A date written `-3113-08-11` is refused with a warning, so that it can't be read a year off. All dates are in the Gregorian calendar, carried back before 1582; history books use the Julian calendar there, which differs by 3 days in 690 and 26 days in 3114 BCE.

**The planet files, for dates before 1550 or after 2650.** OpenSpace's standard planet files cover 1550 to 2650. Outside them the planets are drawn in the wrong places, **with no warning.** NASA's DE441 files cover 13,200 BCE to 17,191 CE. They are 3.3 GB, from OpenSpace's own server. To get them, with OpenSpace running and connected to the internet, open the console (the key below Esc) and type:

    openspace.asset.add("spice/extended")

The download takes a few minutes, and then the planets move to their places. The files are kept, so this downloads only once, but the line must be typed again at each start. To have them every time, add the asset `spice/extended` to a profile of your own in the launcher.

**How far to trust the hour.** The Earth's spin has slowed irregularly, and nobody knows exactly by how much before the telescope. OpenSpace uses the model that astronomers' software uses (ΔT, from Skyfield). One standard error of the hour is about 2 minutes in 692, about 10 minutes in 1000 BCE and 2 to 3 hours in 3114 BCE. **Where the Sun, Moon and planets rise and set, and their places among the stars, are safe at any date.** The hour at which the sky looks a given way, and which part of the Earth saw an old eclipse, carry that uncertainty. The property `TimeManager.DeltaTOffset` (seconds, 0 by default) adds an offset of your own outside 1962 to 2099, for trying another value.

**New in the Night Sky panel:** the celestial equator, the ecliptic and the ecliptic band **of date** (Coordinate Systems), which follow the Earth's slow wobble. The year-2000 lines are still there; in 3114 BCE they are 27° from the sky of that date.

**The Maya Long Count.** `openspace.time.longCount()` gives the Long Count of the date shown, and `openspace.time.fromLongCount("9.12.18.5.16")` goes to one. Both use the correlation 584283 unless given another as a second argument; many published dates use 584285, two days later.

**Satellites** are switched off when the date is more than a year from the date of their data, since their places are then guesses. They come back when you return.

## Gaussian splats (experimental)

This version can show **Gaussian splats**, 3D captures of real places made from photographs (with Scaniverse, Polycam, Luma, Postshot and others), at their place on the Earth. The module is KCollins's (OpenSpace pull request 4402), with fixes for this port.

- **What loads:** a binary (little-endian) `.ply` with the standard 3D Gaussian splat properties, as most splat tools export. Text `.ply` files, point clouds without those properties and other formats are refused, with a message in the log.
- **A template:** the app's example asset, `examples/renderable/renderablegaussiansplat/gaussian_splat`, shows the parts to copy: an anchor at a latitude, longitude and height, and the splat with its `.ply` and a turn. Copy it into your own assets folder and change those. Its own capture (a garden table from a public research set, put outside the American Museum of Natural History) keeps large background splats around the table, so it looks poor close in, and worse in a dome: copy it, don't show it.
- **Only the base colour** is used. Shading that changes with the view is left out, and the light is the light of the day of the capture.
- **Size:** about 500,000 splats is the most we recommend for a dome, on a Mac like the Mac mini (M5 Pro). On a smaller Mac, start with fewer; the release notes say how one splat ran on a MacBook Air (M2).
- **A splat is slow to draw from far away.** Held still at 600 m, 1.5 km and 6 km from a splat of about 500,000, on a Mac mini (M5 Pro) with a 2048 × 2048 dome master, frames took 44, 54 and 67 ms (23, 19 and 15 frames a second); close in, a flight stays under 27 ms. **Turn a splat off before flying away from it** (its Enabled box in the Scene panel), and on again when you come back. A fix is planned.
- Two splats that overlap blend wrongly.
- **A guide** to making and placing your own splats is coming in the next version.

## Add-ons from OpenSpace Hub

[OpenSpace Hub](https://hub.openspaceproject.com) has add-ons made by other users. **Assets are scripts, and run with the same access to your Mac as OpenSpace itself.** Use only those from people you trust.

**The site's Connect to OpenSpace button doesn't work in Safari:** Safari doesn't let the site reach OpenSpace, and the button keeps spinning. Bring an asset in by hand. You don't need an account:

1. on the item's page, click **Download**, and unzip the file if Safari hasn't;
2. move the whole folder to `~/Library/Application Support/OpenSpace/user/data/assets/`;
3. with OpenSpace running, drag the `.asset` file from that folder onto the OpenSpace window.

It stays loaded until you quit. To have it every time, add it to a profile of your own in the launcher.

## Where your data lives

Everything OpenSpace writes goes to **`~/Library/Application Support/OpenSpace/`**, never into the app: your profiles, window configurations, recordings and screenshots (`user/`), downloaded data (`sync/`), the map tile cache, caches, logs and settings. A `README.txt` there lists the folders. To start afresh, quit OpenSpace and move that folder to the Trash.

## Switches

`SWITCHES.txt` (in the app, `Contents/Resources/`) lists the environment variables the port reads, for testing, offline renders and support questions. You do not need any of them.

## Known issues

- **The Time panel's year arrows step in uniform time,** so before 1962 they can land a few seconds off the hour shown (9 seconds in 691). Type the date for an exact time.
- **Saturn's, Uranus's and Neptune's orbit lines as seen from the Earth** (not shown by default) are missing for early dates. Mars's line, missing outside 1900 to 2100 in earlier versions, is fixed.
- **OpenSpace Hub doesn't open in a tab of the controls.** Its site doesn't allow it. In **User Panels**, use the button that opens it in the browser.

## Not included

- **NDI** output (the dome master can be sent over Syphon).
- OpenSpace's update check is off.

## Licences

See `LICENSES.md` and the `LICENSES` folder in the app (`Contents/Resources/`). Qt, mpv, libplacebo and FFmpeg are used under the LGPL; you may replace them with your own builds (`LICENSES.md` says how, and where the sources are).

## Reporting a problem

@REPORT_LINE@ Please include the log: `~/Library/Application Support/OpenSpace/logs/log.html`, your Mac's model and macOS version, and what you did just before the problem.
