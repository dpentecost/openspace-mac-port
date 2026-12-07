#!/usr/bin/env python3
"""P7b pin 6: move SGCT window configurations to the SGCT that OpenSpace 51491084 uses (4355a3f3).

SGCT 115b428b renamed "masteraddress" to "serveraddress"; 9ca7c29f replaced the cluster-wide
"settings": {"display": {"swapinterval": N}} by a per-node "vsync": true|false (absent means
false). This edits the files as text, so the rest of each file stays as it was:
  - "masteraddress" -> "serveraddress";
  - the "settings" block, when it holds only display.swapinterval, is removed;
  - every node gets "vsync": (swapinterval >= 1) after its "port" line.
Refuses a file whose settings hold anything else, or that has no swapinterval.

usage: tools/p7/sgct-config-server.py <config.json> ...   (edits in place; prints each file)
"""
import json
import re
import sys


def convert(path):
    text = open(path).read()
    j = json.loads(text)
    if "serveraddress" in j:
        return "already converted"
    settings = j.get("settings")
    if settings != {"display": {"swapinterval": settings.get("display", {}).get("swapinterval")}} \
            or settings["display"]["swapinterval"] is None:
        raise SystemExit(f"{path}: settings are not just display.swapinterval: {settings}")
    vsync = settings["display"]["swapinterval"] >= 1
    text, n = re.subn(r'"masteraddress"', '"serveraddress"', text)
    assert n == 1, path
    # the settings block, with the comma before or after it
    block = r'\s*"settings":\s*\{\s*"display":\s*\{\s*"swapinterval":\s*\d+\s*\}\s*\}'
    text, n = re.subn(r',' + block + r'(?=\s*[}\]])', '', text)  # last member: comma before
    if n == 0:
        text, n = re.subn(block + r'\s*,', '', text)  # otherwise: comma after
    assert n == 1, f"{path}: settings block not found"
    # "vsync" after each node's "port"
    text, n = re.subn(r'(\n(\s*)"port":\s*\d+,)', r'\1\n\2"vsync": ' + ("true" if vsync else "false") + ',',
                      text)
    assert n == len(j["nodes"]), f"{path}: {n} port lines for {len(j['nodes'])} nodes"
    k = json.loads(text)
    assert "settings" not in k and all(nd["vsync"] == vsync for nd in k["nodes"])
    open(path, "w").write(text)
    return f"vsync {str(vsync).lower()}"


for p in sys.argv[1:]:
    print(f"{p}: {convert(p)}")
