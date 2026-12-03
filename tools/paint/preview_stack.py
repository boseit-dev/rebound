"""Composite a region's parallax layers into one screen preview: python3 tools/paint/preview_stack.py city [offset_px] out.png"""
import os, sys
from PIL import Image
region, off, out = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 0, sys.argv[3] if len(sys.argv) > 3 else "/tmp/stack.png"
d = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "art", region)
LAYERS = {  # must match Background.PAINTED
    "city": (["sky", "clouds", "mountains", "islands", "skyline", "near"], [0, 0.015, 0.04, 0.10, 0.22, 0.40]),
    "depths": (["sky", "far", "mid", "works", "near"], [0, 0.04, 0.12, 0.24, 0.42]),
    "wilds": (["sky", "far", "mid", "canopy", "near"], [0, 0.04, 0.12, 0.24, 0.42]),
    "core": (["sky", "far", "mid", "near"], [0, 0.05, 0.14, 0.4]),
}
names, factors = LAYERS[region]
base = None
for n, f in zip(names, factors):
    p = os.path.join(d, f"bg_{n}.png")
    if not os.path.exists(p):
        continue
    im = Image.open(p).convert("RGBA")
    if base is None:
        base = Image.new("RGBA", (1440, 810))
    x = int(off * f) % im.width
    strip = Image.new("RGBA", (1440, im.height))
    strip.paste(im.crop((x, 0, min(im.width, x + 1440), im.height)), (0, 0))
    if im.width - x < 1440:
        strip.paste(im.crop((0, 0, 1440 - (im.width - x), im.height)), (im.width - x, 0))
    base.alpha_composite(strip.crop((0, 0, 1440, 810)))
base.convert("RGB").save(out)
