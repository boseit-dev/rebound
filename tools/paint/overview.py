"""Stitch a region's painted terrain chunks into one small overview PNG.
Usage: python3 tools/paint/overview.py city out.png [scale]"""
import json, os, sys
from PIL import Image
rid, out = sys.argv[1], sys.argv[2]
sc = float(sys.argv[3]) if len(sys.argv) > 3 else 0.125
d = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "art", rid, "terrain")
info = json.load(open(os.path.join(d, "terrain.json")))
cs = int(info["px"] * info["chunk"] * sc)
allc = info["paint"] + info["deep"]
W = (max(c[0] for c in allc) + 1) * cs
H = (max(c[1] for c in allc) + 1) * cs
im = Image.new("RGBA", (W, H), (120, 140, 175, 255))
for cx, cy in info["deep"]:
    im.paste(Image.new("RGBA", (cs, cs), info["deep_color"]), (cx * cs, cy * cs))
for cx, cy in info["paint"]:
    t = Image.open(os.path.join(d, f"t_{cx}_{cy}.png")).resize((cs, cs), Image.LANCZOS)
    im.alpha_composite(t, (cx * cs, cy * cs))
im.save(out)
print(out, im.size)
