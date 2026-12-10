"""Replays the evaluation phase at 5x and shows the scratch HOME as ~."""

import json
import sys

src, dst, home = sys.argv[1:4]
lines = open(src).read().splitlines()
out, prev, now, phase = [lines[0]], 0.0, 0.0, "pre"
for line in lines[1:]:
    t, kind, data = json.loads(line)
    if "Building Home-Manager" in data:
        phase = "build"
    if "Comparing changes" in data:
        phase = "post"
    now += (t - prev) / (5 if phase == "build" else 1)
    prev = t
    data = data.replace("/private" + home, "~").replace(home, "~")
    out.append(json.dumps([round(now, 6), kind, data]))
open(dst, "w").write("\n".join(out) + "\n")
