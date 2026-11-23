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
pj = os.path.join(d, "..", "props", "props.json")
if os.path.exists(pj):  # painted props, bottom-centred; foreground ones drawn without their parallax shift
    pinfo = json.load(open(pj))
    k = sc * info["px"] / 32.0
    for pr in sorted(pinfo["props"], key=lambda p: p["z"]):
        if pr["z"] > 0:
            continue
        t = Image.open(os.path.join(d, "..", "props", pr["n"] + ".png"))
        t = t.resize((max(1, int(t.width * sc)), max(1, int(t.height * sc))), Image.LANCZOS)
        if pr["f"]:
            t = t.transpose(Image.FLIP_LEFT_RIGHT)
        x, y = int(pr["x"] * k - t.width / 2), int(pr["y"] * k - t.height)
        layer = Image.new("RGBA", im.size)
        layer.paste(t, (x, y))
        im = Image.alpha_composite(im, layer)
im.save(out)
print(out, im.size)
