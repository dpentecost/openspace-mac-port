# OpenSpace for macOS (unofficial port): switches

These are environment variables that the macOS port reads. **You don't need any of them** to use the app. They exist for testing, offline renders and support questions. Set one in Terminal before starting the show binary, for example:

```
OSMAC_LINE_QUADS=0 /Applications/OpenSpace.app/Contents/MacOS/OpenSpace --bypassLauncher --profile default
```

Each is read once, at start. A switch that is not set costs nothing beyond that check: no file is written, and nothing extra is drawn or measured.

## Drawing

| Switch | Default | Meaning |
|---|---|---|
| `OSMAC_LINE_QUADS` | on (`1`) | Draw trails, orbits, grids, constellation lines and similar lines as quads, so line widths work on this graphics stack. `0` gives the stock 1-pixel lines. |
| `OSMAC_LINE_FLAT_ANGLE` | unset | `1`: in a flat (non-dome) window, keep the dome's angular width instead of the width in window pixels. |
| `OSMAC_LINE_FEATHER` | `1` (pixel) | The soft edge of a line quad. |
| `OSMAC_LINE_BLUR` | `1.2` | The extra blur matching a dome face pixel to a master pixel. |
| `OSMAC_POINTS_CULL` | on | Point clouds draw only the groups of points a view can reach. `0` turns this off. |
| `OSMAC_POINTS_GRID_BITS`, `OSMAC_POINTS_GAP`, `OSMAC_POINTS_MAX_RUNS` | 6, 16384, 64 | The point-cloud grid's tuning. |
| `NO_GPU_DOUBLE`, `MESA_KK_SAFE_MATH` | `1`, `1` | The emulated double precision this port needs. Leave them alone. |

### The line helper's two assumptions

The line quads assume:

1. **a 180° fisheye field of view**, and
2. **a square master the size of the framebuffer.**

Every window configuration shipped in the app meets both (the list and each one's size and field of view are in `README.md`). A dome with another field of view, or a non-square master, would draw lines at the wrong width. Making these two settings comes before the 30 ft dome (the port's stage P13).

## Dates outside 1962 to 2099

| Switch | Default | Meaning |
|---|---|---|
| `OSMAC_HISTORICAL_TIME` | on (`1`) | Before 1962 and after 24 August 2099, the Earth turns with its long-term precession and Delta T, and the clock shows universal time. `0` gives OpenSpace's own Earth (`IAU_EARTH`) and clock (a uniform time) for those dates. From 1962 to 2099 the switch changes nothing. |

## Offline renders (frame output)

Set by the port's render script, not by hand.

| Switch | Default | Meaning |
|---|---|---|
| `OSMAC_STRICT_TILE_WAIT` | off; **on in the render path** | While frames are saved, each frame waits until the globe in view has all its map tiles at that frame's pose. |
| `OSMAC_STRICT_TILE_WAIT_MAX` | `30` (seconds) | The longest wait per frame. A frame that times out is saved anyway and the missing layers are logged. |
| `OSMAC_PLAYBACK_START_FRAME` | unset | The first frame of a recording to save. |
| `OSMAC_PLAYBACK_END_FRAME` | unset | Stop the playback after this frame is saved. |
| `OSMAC_PLAYBACK_HOLD` | unset | Seconds to hold the camera at the first frame's pose before saving starts. |
| `OSMAC_RENDER_LOG` | unset (no log) | A file for one line per rendered tick. |

## Logs for support questions

| Switch | Default | Meaning |
|---|---|---|
| `OSMAC_FRAME_LOG` | unset (no log, no timing) | A file for per-frame timing (frame interval and GPU time). Also adds a once-a-second `[spike]` summary to OpenSpace's log. Used for every measured run. |
| `OSMAC_POINTS_CULL_LOG` | unset | `1`: points drawn per second, in the log. |
| `OSMAC_RENDER_LOG` | unset | See above. |

The per-second `[lines]` count from the line quads is written at debug level only.

## Where data goes

| Switch | Default | Meaning |
|---|---|---|
| `OSMAC_SYNC` | `~/Library/Application Support/OpenSpace/sync` | OpenSpace's downloaded data. |
| `OSMAC_MRF_CACHE` | `~/Library/Application Support/OpenSpace/mrf-cache` | The map tile cache. |
| `OSMAC_CEF_DEBUG` | unset | `1`: remote debugging for the embedded browser on localhost:8088. |

(This section is final once step 4 of P6 moves user data out of the app.)
