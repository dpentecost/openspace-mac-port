#!/bin/bash
# Checks an OpenSpace.app (or a folder of apps) for P6 step 5's rules, after every bundle build
# and again after signing.
#
# usage: packaging/check-bundle.sh <app or folder> [<id>] [<report dir>]
#   writes <report dir>/check-bundle-<id>.txt (id defaults to the app's folder name) and prints
#   its summary; exits 1 if any rule fails. The report folder is the third argument, else
#   $REPORT_DIR, else the current stage's: the highest reports/p<N>[a-z] (P7b; it was always
#   reports/p6 before).
#
# For every Mach-O file in it (found with `file`, not by name):
#   - no load command or rpath naming /Users/, /opt/homebrew, /usr/local or the port's folder;
#   - every @rpath, @loader_path and @executable_path library resolves to a file inside it
#     (rpaths: the file's own, and those of the executables that load it);
#   - other absolute libraries only from /usr/lib or /System;
#   - architecture arm64 only (lipo -archs);
#   - minimum macOS (LC_BUILD_VERSION minos) not above MACOS_FLOOR (pins.env), so the app
#     starts on every macOS it claims to support;
#   - no NDI library (D1).
set -u
REPO="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO/pins.env"
APP=${1:?usage: check-bundle.sh <app or folder> [id]}
ID=${2:-$(basename "$APP" .app)}
REPORT_DIR=${3:-${REPORT_DIR:-$(ls -d "$REPO"/reports/p[0-9]* | grep -E '/p[0-9]+[a-z]?$' | sort -V | tail -1)}}
mkdir -p "$REPORT_DIR"
OUT="$REPORT_DIR/check-bundle-$ID.txt"
/usr/bin/python3 -I - "$APP" "$OUT" "$MACOS_FLOOR" "$REPO" <<'PY'
import os, re, subprocess, sys
app, out, floor, repo = sys.argv[1:5]
app = os.path.realpath(app)
bad_prefixes = ["/Users/", "/opt/homebrew", "/usr/local", os.path.realpath(repo)]

import tempfile
_tmp = tempfile.mkdtemp(prefix="check-bundle-")
def run(*a):
    # otool reads "name(member)" as an archive member, so a file whose name ends in ")"
    # (the CEF helpers) is read through a link without parentheses
    a = list(a)
    if a[0].endswith("otool") and a[-1].endswith(")"):
        link = os.path.join(_tmp, "f%d" % len(os.listdir(_tmp)))
        os.symlink(a[-1], link)
        a[-1] = link
    return subprocess.run(a, capture_output=True, text=True, errors="replace").stdout

def vtuple(v):
    return tuple(int(x) for x in v.split("."))

machos = []
for root, dirs, files in os.walk(app):
    for f in files:
        p = os.path.join(root, f)
        if os.path.islink(p):
            continue
        if "Mach-O" in run("/usr/bin/file", "-b", p):
            machos.append(p)
machos.sort()

def exe_dirs_for(p):
    # the MacOS folders of the app(s) holding p: @executable_path for code they load
    out, d = [], os.path.dirname(p)
    while d.startswith(app) and d != os.path.dirname(app):
        if d.endswith(".app"):
            out.append(os.path.join(d, "Contents", "MacOS"))
        d = os.path.dirname(d)
    return out or [os.path.join(app, "Contents", "MacOS")]

info = {}
for p in machos:
    L = run("/usr/bin/otool", "-L", p).splitlines()[1:]
    deps = [l.strip().split(" (compatibility")[0] for l in L if l.strip()]
    lc = run("/usr/bin/otool", "-l", p)
    rpaths = re.findall(r"cmd LC_RPATH\n\s+cmdsize \d+\n\s+path (.+?) \(offset", lc)
    ids = re.findall(r"cmd LC_ID_DYLIB\n\s+cmdsize \d+\n\s+name (.+?) \(offset", lc)
    minos = re.findall(r"cmd LC_BUILD_VERSION\n\s+cmdsize \d+\n\s+platform \d+\n\s+minos (\S+)", lc)
    minos += re.findall(r"cmd LC_VERSION_MIN_MACOSX\n\s+cmdsize \d+\n\s+version (\S+)", lc)
    archs = run("/usr/bin/lipo", "-archs", p).split()
    if ids and deps and deps[0] == ids[0]:
        deps = deps[1:]  # otool -L lists a dylib's own id first
    info[p] = dict(deps=deps, rpaths=rpaths, ids=ids, minos=minos, archs=archs)

# rpaths of the executables (Contents/MacOS/*) apply to what they load
exe_rpaths = {}
for p, i in info.items():
    if os.path.basename(os.path.dirname(p)) == "MacOS":
        exe_rpaths.setdefault(os.path.dirname(p), []).extend(
            r.replace("@executable_path", os.path.dirname(p)).replace("@loader_path", os.path.dirname(p))
            for r in i["rpaths"])

def resolve(dep, p, i):
    here = os.path.dirname(p)
    if dep.startswith("@loader_path/"):
        return [os.path.normpath(os.path.join(here, dep[len("@loader_path/"):]))]
    if dep.startswith("@executable_path/"):
        return [os.path.normpath(os.path.join(e, dep[len("@executable_path/"):])) for e in exe_dirs_for(p)]
    if dep.startswith("@rpath/"):
        cands = []
        rp = [r.replace("@loader_path", here) for r in i["rpaths"]]
        for e in exe_dirs_for(p):
            rp += [r.replace("@executable_path", e) for r in i["rpaths"]] + exe_rpaths.get(e, [])
        for r in rp:
            cands.append(os.path.normpath(os.path.join(r, dep[len("@rpath/"):])))
        return cands
    return [dep]

problems, rows = [], []
for p, i in info.items():
    rel = os.path.relpath(p, app)
    mine = []
    for s in i["deps"] + i["rpaths"] + i["ids"]:
        if any(s.startswith(b) or b in s for b in bad_prefixes):
            mine.append(f"names {s}")
    for dep in i["deps"]:
        if re.match(r"(lib)?ndi[._]", os.path.basename(dep).lower()):
            mine.append(f"NDI library {dep}")
        if dep.startswith("@"):
            c = resolve(dep, p, i)
            if not any(os.path.realpath(x).startswith(app) and os.path.exists(x) for x in c):
                mine.append(f"unresolved {dep}")
        elif not (dep.startswith("/usr/lib/") or dep.startswith("/System/")):
            mine.append(f"outside library {dep}")
    if i["archs"] != ["arm64"]:
        mine.append(f"archs {' '.join(i['archs']) or '?'}")
    for m in i["minos"]:
        if vtuple(m) > vtuple(floor):
            mine.append(f"minos {m} > {floor}")
    mine = list(dict.fromkeys(mine))
    problems += [f"{rel}: {m}" for m in mine]
    rows.append(f"{'FAIL' if mine else 'ok  '} {rel}  archs={','.join(i['archs'])} minos={','.join(sorted(set(i['minos']))) or '-'} "
                f"deps={len(i['deps'])} rpaths={';'.join(i['rpaths']) or '-'}")

with open(out, "w") as f:
    f.write(f"check-bundle: {app}\nfloor {floor}; {len(machos)} Mach-O files; {len(problems)} problems\n\n")
    f.write("## Problems\n" + ("\n".join(problems) if problems else "none") + "\n\n## Every Mach-O\n")
    f.write("\n".join(rows) + "\n")
print(f"check-bundle: {len(machos)} Mach-O files, {len(problems)} problems -> {out}")
for x in problems[:40]:
    print("  " + x)
sys.exit(1 if problems else 0)
PY
