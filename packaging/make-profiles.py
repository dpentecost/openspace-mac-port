"""Writes the profiles the app ships (P6 step 7) into packaging/profiles/, from the port's own
profiles and OpenSpace's Night Sky profile. Run with the product tree's data for nightsky:

    python3 -I packaging/make-profiles.py <repo> <OpenSpace tree>

- desktop.profile     profiles/desktop.profile (default + flat-window widths 5/3/3)
- dome.profile        profiles/dome.profile (widths 8/5/2), dashboard off (D5)
- dome-show.profile   profiles/dome-show.profile (dashboard and overlays already off)
- dome-nightsky.profile  data/profiles/nightsky.profile + the dome's line widths +
                      Earth's PerformShading on (P5b decision 2: dark ground at night),
                      dashboard off; satellites as in the Night Sky profile
North up at start (the start apps' Lua, until now run through Python) goes into the
profiles' additional_scripts for desktop, dome and dome-show; the Night Sky profile starts
on the ground and keeps its own view.
"""
import json
import os
import sys

repo, tree = sys.argv[1], sys.argv[2]
out = os.path.join(repo, "packaging", "profiles")
os.makedirs(out, exist_ok=True)

NORTH_UP = ("local ns = openspace.navigation.getNavigationState(); "
            "if ns.Anchor == 'Earth' then ns.Up = {0.0, 0.0, 1.0}; ns.Timestamp = nil; "
            "openspace.navigation.setNavigationState(ns) end")
DASH_OFF = {"name": "Dashboard.IsEnabled", "type": "setPropertyValueSingle", "value": "false"}
# The on-screen log also draws as flat text in the dome master (Dave, 1 Dec: off in the dome
# profiles; the log file and the web UI still show every message)
LOG_OFF = {"name": "RenderEngine.ShowLog", "type": "setPropertyValueSingle", "value": "false"}


def load(p):
    return json.load(open(p))


def setprop(profile, prop):
    props = [p for p in profile.get("properties", []) if p["name"] != prop["name"]]
    props.append(prop)
    profile["properties"] = props


def add_script(profile, script):
    s = profile.get("additional_scripts", [])
    if script not in s:
        s.append(script)
    profile["additional_scripts"] = s


def note(profile, name, text):
    m = profile.setdefault("meta", {})
    m["name"] = name
    m["description"] = text + " (OpenSpace for macOS, unofficial port.)"


def write(name, profile):
    with open(os.path.join(out, name + ".profile"), "w") as f:
        json.dump(profile, f, indent=2)
        f.write("\n")
    print("wrote", name)


d = load(os.path.join(repo, "profiles", "desktop.profile"))
add_script(d, NORTH_UP)
note(d, "Desktop", "OpenSpace's default profile with line widths for flat windows "
     "(planet trails 5, constellation lines 3, boundaries 3, grids 3), north up at start")
write("desktop", d)

dome = load(os.path.join(repo, "profiles", "dome.profile"))
setprop(dome, DASH_OFF)
setprop(dome, LOG_OFF)
add_script(dome, NORTH_UP)
note(dome, "Dome", "The default profile for a fisheye dome: line widths 8/5/2 on a "
     "2048 master, the dashboard and the on-screen log off (they draw as flat text in the master), north up at start")
write("dome", dome)

show = load(os.path.join(repo, "profiles", "dome-show.profile"))
setprop(show, DASH_OFF)
add_script(show, NORTH_UP)
note(show, "Dome show", "The dome profile with the on-screen overlays off (dashboard, "
     "log, version, camera) for clean dome, Syphon and recorded pictures, north up at start")
write("dome-show", show)

ns = load(os.path.join(tree, "data", "profiles", "nightsky.profile"))
for p in dome["properties"]:
    if p["name"].endswith("LineWidth"):
        setprop(ns, p)
setprop(ns, {"name": "Scene.Earth.Renderable.PerformShading", "type": "setPropertyValueSingle",
             "value": "true"})
setprop(ns, DASH_OFF)
setprop(ns, LOG_OFF)
note(ns, "Dome night sky", "OpenSpace's Night Sky profile for a fisheye dome: the dome's "
     "line widths, the ground dark at night (Earth's PerformShading on), the dashboard off")
write("dome-nightsky", ns)
