# OpenSpace for macOS (unofficial port): build sources

The scripts, patches and build settings for an unofficial port of
[OpenSpace](https://www.openspaceproject.com) to Apple silicon Macs. OpenSpace's OpenGL runs
through Mesa's Zink and KosmicKrisp on Vulkan, on Metal. This repository is the source offer
for the shared app (version 0.7.0.337, release tag `v0.7.0.337`, port commit `2b7d73b`). It is not the OpenSpace project.

Supported: macOS 26.4 or later, Apple silicon. Tested on macOS 26.6 (M2) and 27.0 (M5 Pro).

## What is here

| Folder | What |
|---|---|
| `pins.env` | the exact upstream sources: repositories and commits (OpenSpace, Mesa, GLFW, SGCT, mpv, libplacebo, Syphon, the Vulkan loader, vcpkg); CEF comes through OpenSpace's own build, Node from `vcpkg-assets.txt` |
| `patches/` | the port's changes to each upstream, applied in order by `scripts/build-all.sh` (`patches/dev/`: diagnostics for measured runs only, not in the app) |
| `ports/`, `triplets/`, `deps/` | vcpkg overlay ports, the macOS 26.4 floor triplet, and the manifests for libmpv's and the launcher's libraries |
| `vcpkg-assets.txt` | the source archives vcpkg fetches, with their hashes |
| `scripts/build-all.sh` | fetches the pinned sources, applies the patches, builds everything (`PRODUCT=1` for the shared app) |
| `scripts/p6/clean-build.sh`, `scripts/p3a/build-syphon.sh`, `scripts/p5b/build-qt.sh` | the whole build from a clean clone; Syphon; Qt |
| `packaging/` | the bundle: `build-launcher.sh`, `make-bundle.sh`, `check-bundle.sh`, `licences.sh`, `sign.sh`, `sign-and-notarise.sh`, entitlements, profiles, start apps |
| `configs/` | the window configs the app ships |
| `tools/` | two small helpers `build-all.sh` builds |

## Building (outline)

Needs the Xcode command-line tools (not Xcode), the build tools named at the top of
`scripts/build-all.sh`, and about 60 GB of disk. A clean build takes about 30 minutes on an M5 Pro.

```bash
scripts/p6/clean-build.sh <new folder>      # clones this repository there and runs every step below
```

The steps it runs, in order (all with `PRODUCT=1`):

```bash
scripts/build-all.sh fetch                  # pinned sources, patches, vcpkg, the asset cache
git clone <SYPHON_URL> work/src/syphon      # then check out SYPHON_REF (pins.env)
scripts/p3a/build-syphon.sh
scripts/p5b/build-qt.sh                     # Qt 6 as dynamic frameworks, before OpenSpace
scripts/build-all.sh mesa vkloader mpv openspace tools
packaging/build-launcher.sh
packaging/make-bundle.sh <out-folder>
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
  shipped in the app). OpenSpace itself is MIT.
