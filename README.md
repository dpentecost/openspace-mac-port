# OpenSpace for macOS (unofficial port)

![OpenSpace on a Mac: the solar system in the OpenSpace window, with the controls](images/openspace-mac.png)

## Welcome to OpenSpace Mac!

This is an Apple Silicon version of OpenSpace, which was created under a NASA grant at the American Museum of Natural History's Hayden Planetarium.

https://www.openspaceproject.com

It was ported from the Windows version starting in November of 2026. It requires macOS 26.4+ and has been tested on M1, M2, M4, and M5 machines. You can find the built app release (DMG) at https://github.com/dpentecost/openspace-mac-port/releases/latest

Download the DMG and double-click on it. The DMG contains 3 apps. OpenSpace is the launcher, which lets you choose a profile and a window configuration and then launch that. OpenSpace Desktop opens a standard rectangular view. OpenSpace Dome opens the circular fisheye view for planetarium projection. Drag all three into the application folder icon and open one of them from your applications folder.

The UI of this Mac version reflects as much as possible the Windows version, and the tutorials at openspaceproject.com will help new users get up to speed.

Any questions concerning this release should be directed to Dave Pentecost (dave.pentecost@gmail.com) or posted to the OpenSpace Slack channel under macOS. Bugs and other issues should be added to the issues page of this repository.

## Build sources

This repository is the source offer for the shared app (version 0.8.0.490, release tag `v0.8.0.490`, port commit `ccba390`). It is not the OpenSpace project.

## What is here

| Folder | What |
|---|---|
| `pins.env` | the exact upstream sources: repositories and commits (OpenSpace, Mesa, GLFW, SGCT, mpv, libplacebo, Syphon, the Vulkan loader, vcpkg); CEF comes through OpenSpace's own build, Node from `vcpkg-assets.txt` |
| `patches/` | the port's changes to each upstream, applied in order by `scripts/build-all.sh` (`patches/dev/`: diagnostics for measured runs only, not in the app) |
| `ports/`, `triplets/`, `deps/` | vcpkg overlay ports (ERFA, for the Earth's orientation since 0.8.0, among them), the macOS 26.4 floor triplet, and the manifests for libmpv's and the launcher's libraries |
| `vcpkg-assets.txt` | the source archives vcpkg fetches, with their hashes |
| `scripts/build-all.sh` | fetches the pinned sources, applies the patches, builds everything (`PRODUCT=1` for the shared app) |
| `scripts/p6/clean-build.sh`, `scripts/p3a/build-syphon.sh`, `scripts/p5b/build-qt.sh` | the whole build from a clean clone (without the in-window controls); Syphon; Qt |
| `scripts/p7d/build-gui.sh` | OpenSpace with the controls in its window (the CefWebGui module), as the app is built since 0.7.1 |
| `packaging/` | the bundle: `build-launcher.sh`, `make-bundle.sh`, `check-bundle.sh`, `licences.sh`, `sign.sh`, `sign-and-notarise.sh`, entitlements, profiles, start apps |
| `configs/` | the window configs the app ships |
| `tools/` | two small helpers `build-all.sh` builds |

## Building (outline)

Needs the Xcode command-line tools (not Xcode), the build tools named at the top of
`scripts/build-all.sh`, and about 60 GB of disk. A clean build takes about 30 minutes on an M5 Pro.

```bash
scripts/p6/clean-build.sh <new folder>      # clones this repository there and runs the steps below,
                                            # without the in-window controls (0.7.0's form)
```

The steps, in order (all with `PRODUCT=1`). The shared app since 0.7.1 has the controls in
its window; for it, run the two lines marked *0.7.1* as well (`build-gui.sh` needs the plain
`openspace` stage first: it reuses its CEF download). The script's header still calls it a
measurement build; it is the build the app uses.

```bash
scripts/build-all.sh fetch                  # pinned sources, patches, vcpkg, the asset cache
git clone <SYPHON_URL> work/src/syphon      # then check out SYPHON_REF (pins.env)
scripts/p3a/build-syphon.sh
scripts/p5b/build-qt.sh                     # Qt 6 as dynamic frameworks, before OpenSpace
scripts/build-all.sh mesa vkloader mpv openspace tools
scripts/p7d/build-gui.sh                    # 0.7.1: OpenSpace with the in-window controls
packaging/build-launcher.sh
SRC=work/src/OpenSpace-gui packaging/make-bundle.sh <out-folder>   # 0.7.1 (without SRC=: 0.7.0's form)
packaging/sign.sh <out-folder> -            # ad hoc
```

`sign.sh -` signs ad hoc. To replace an LGPL library in the app (Qt, libmpv, libplacebo), build
your own, copy it over the one in `OpenSpace.app/Contents/Frameworks`, and re-sign with `sign.sh <folder> -`.

## Licences

- **The port's own code** (scripts, tools, packaging, and the patches to MIT, BSD and zlib
  components): MIT, see `LICENSE`.
- **Patches to other projects** stay under that project's licence. The port does not patch
  mpv, libplacebo or Qt.
- **The exact sources of the app's LGPL libraries** (Qt, mpv, libplacebo, FFmpeg and the
  libraries built into libmpv) are attached to each release as `lgpl-sources-<version>.tar`.
- **The app's components and their licences:** `THIRD-PARTY-LICENSES.md` (the `LICENSES.md`
  shipped in the app). OpenSpace itself is MIT. ERFA is BSD-3-Clause.
