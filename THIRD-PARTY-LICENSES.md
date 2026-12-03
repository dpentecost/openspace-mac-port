# OpenSpace for macOS (unofficial port): licences and notices

This app is an **unofficial macOS port** of OpenSpace (https://www.openspaceproject.com),
upstream commit `034819b8c046c93c72e3eb5122e652dbf56c3e09`, port commit `bd1e933`. The full texts are in the
`LICENSES` folder beside this file, one folder per component.

| Component | Version | Licence | Texts |
|---|---|---|---|
| OpenSpace | upstream `034819b8c0` + the port's patches | MIT (and its own third-party notices) | `openspace/` |
| hn-88's OpenSpace-compat (fp64 emulation) | `5db46ffa4b` | MIT (OpenSpace's licence header in the files it adds) | `openspace/` |
| The libraries built into OpenSpace (vcpkg ports: GDAL, curl, OpenSSL, PROJ, …) | per port | per port | `openspace-vcpkg-ports/` |
| GLFW | `92dcf4ce74` | zlib | `glfw/` |
| SGCT | `3c46280480` | BSD-3-Clause | `sgct/` |
| Mesa (KosmicKrisp, Zink, EGL) | `b9a4007c72` | MIT and others per file | `mesa/` |
| Vulkan loader | 1.4.363 | Apache-2.0 | `vulkan-loader/` |
| Syphon | `f4761677a4` | BSD-2-Clause | `syphon/` |
| Chromium Embedded Framework / Chromium | CEF 127.3.5, Chromium 127.0.6533.120 | BSD-3-Clause, plus Chromium's credits | `cef/` |
| Qt (launcher only) | 6.11.1 | **LGPL-3.0** (dynamic frameworks) | `qt/`, `qt-libraries/` |
| Node.js (web UI server) | 22.15.0 | MIT, plus its bundled dependencies | `nodejs/` |
| mpv (libmpv, video) | 0.42.0, built `-Dgpl=false` | **LGPL-2.1+** | `mpv/` |
| libplacebo | 7.387.0 | **LGPL-2.1+** | `libplacebo/` |
| FFmpeg (LGPL features only), libass, FreeType, FriBidi, HarfBuzz, … (inside libmpv) | per port | **LGPL-2.1+** and permissive | `mpv-libraries/` |

## Data

OpenSpace downloads its data when a scene needs it, from the OpenSpace project's servers and
from the original providers. That data keeps its own terms:

- **SPICE kernels** (NASA/NAIF, JPL ephemerides): public. https://naif.jpl.nasa.gov
- **Digital Universe** (American Museum of Natural History): see https://www.amnh.org/research/hayden-planetarium/digital-universe
- **Esri** basemaps and imagery: Esri's terms of use, https://www.esri.com/en-us/legal/terms/full-master-agreement
- **NASA Trek** (Moon, Mars and other bodies): NASA's terms, https://trek.nasa.gov
- Other layers name their provider in OpenSpace's layer descriptions.

## The LGPL libraries (Qt, mpv, libplacebo, FFmpeg and FriBidi)

- They are used under the GNU Lesser General Public License (Qt: version 3; the others:
  version 2.1 or later). The licence texts are in `LICENSES/qt` and `LICENSES/mpv`.
- Qt is in `Contents/Frameworks/Qt*.framework` and `Contents/PlugIns`; mpv, libplacebo,
  FFmpeg and FriBidi are in `Contents/Frameworks/libmpv.2.dylib`.
- FFmpeg, libass, FreeType, FriBidi, HarfBuzz and libplacebo are built into libmpv (there are
  no separate FFmpeg libraries in the app), so libmpv is replaced as a whole: build it from the
  offered sources, with your changes, and put it in place of `libmpv.2.dylib`.
- **You may replace these libraries with your own builds.** Replace the file in the app, then
  re-sign the app ad hoc so macOS runs it: `codesign --force --deep --sign - OpenSpace.app`.
- **The exact sources:** the pinned commits (`pins.env`), the vcpkg port versions, and the
  port's own patches and build scripts are at **https://github.com/dpentecost/openspace-mac-port**,
  in the release for this build (port commit `bd1e933`), with an archive of the exact
  sources of the LGPL libraries attached to that release.
  Qt 6.11.1's source is also at https://download.qt.io/archive/qt/6.11/6.11.1/.

## NDI

This build does **not** include NDI. (The port's own developer builds can send NDI; the NDI
runtime is not redistributed here.)
