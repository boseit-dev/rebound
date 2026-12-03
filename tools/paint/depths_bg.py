"""Iron Depths parallax layers: an underground foundry cavern lit from below by molten iron.

    python3 tools/paint/depths_bg.py [layer ...]

Output: assets/art/depths/bg_*.png. Same format as city_bg.py: 1920x540 logical, painted at 1.5x,
wrapping in x; the sky is one screen. Parallax factors live in Background.PAINTED["depths"].
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
import pk  # noqa: E402
from pk import rgb, F  # noqa: E402

S = 1.5
W, H = int(1920 * S), int(540 * S)
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "art", "depths")

GLOW, GLOW_HOT = rgb("ff8a3a"), rgb("ffd08a")
HAZE = rgb("5a2e22")
IRON, IRON_DARK, IRON_LIGHT = rgb("4a3f44"), rgb("1f1a20"), rgb("7d6d70")
ROCK, ROCK_DARK = rgb("3c2c2c"), rgb("170f12")


def sky():
    w, h = int(960 * S), H
    img = pk.canvas(w, h)
    img[..., :3] = pk.vgrad(h, w, [(0, rgb("0b0709")), (0.45, rgb("24120f")), (0.8, rgb("5a2414")), (1, rgb("a8461c"))])
    img[..., 3] = 1
    rng = np.random.default_rng(1)
    smoke = pk.fbm(w, h, 3, rng, 5, wrap_x=True)
    img[..., :3] = pk.fade_to(img[..., :3], rgb("3a2420"), np.clip((smoke - 0.45) * 1.6, 0, 0.5) * np.linspace(0.2, 1, h)[:, None])
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    for gx in (0.3, 0.78):  # two distant furnace glows on the horizon
        d = np.sqrt(((xx - gx * w) / 1.8) ** 2 + (yy - h) ** 2)
        img[..., :3] = pk.fade_to(img[..., :3], GLOW, np.exp(-d / (160 * S)) * 0.55)
    return img


def _shade_mask(mask, base, rng, rim=GLOW, rim_amt=0.9, tex=0.25, up=-1):
    """Fill a silhouette: vertical darkening, noise texture, hot rim light along edges facing the glow below."""
    h, w = mask.shape
    lay = pk.canvas(w, h)
    grad = np.linspace(0.55, 1.0, h, dtype=F)[:, None] * np.ones((1, w), F)
    col = np.broadcast_to(base[:3], (h, w, 3)) * grad[..., None]
    n = pk.fbm(w, h, 6, rng, 4)
    col = pk.shade(col.copy(), (n - 0.5) * tex)
    lit = pk.edge_light(mask, 0, up, 5 * S)
    col = pk.fade_to(col, rim, np.clip(lit * rim_amt, 0, 1))
    lay[..., :3] = col
    lay[..., 3] = mask
    return lay


def cavern(seed, top_frac, bot_frac, rough, base, haze_amt):
    """Rock walls: stalactites hanging from the ceiling and rubble ridges rising from below."""
    rng = np.random.default_rng(seed)
    top = pk.ridge1d(W, rng, 5) * rough * H + top_frac * H
    drip = pk.ridge1d(W, rng, 40, sharp=True) ** 3 * rough * 0.8 * H
    bot = H * bot_frac - pk.ridge1d(W, rng, 4) * rough * H
    ys = np.arange(H, dtype=F)[:, None]
    m = np.clip(top[None, :] + drip[None, :] - ys, 0, 1) + np.clip(ys - bot[None, :], 0, 1)
    lay = _shade_mask(np.clip(m, 0, 1), base, rng, rim_amt=0.55)
    lay[..., :3] = pk.fade_to(lay[..., :3], HAZE, haze_amt)
    return lay


def _poly(d, pts, ss):
    d.polygon([(x * ss, y * ss) for x, y in pts], fill=255)


def furnace(w, h, rng):
    """Blast furnace: tapered tower, banding, a glowing mouth, a chimney."""
    def fn(d, ss):
        _poly(d, [(w * 0.18, h), (w * 0.24, h * 0.35), (w * 0.38, h * 0.22), (w * 0.62, h * 0.22), (w * 0.76, h * 0.35), (w * 0.82, h)], ss)
        d.rectangle([w * 0.44 * ss, 0, w * 0.56 * ss, h * 0.3 * ss], fill=255)
    m = pk.draw_mask(w, h, fn)
    lay = _shade_mask(m, IRON, rng)
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    for by in np.linspace(0.38, 0.9, 5):  # riveted bands
        band = (np.abs(yy - by * h) < 2.2 * S) * m
        lay[..., :3] = pk.fade_to(lay[..., :3], IRON_LIGHT, band[..., None] * 0.6)
    # arched furnace mouth: white-hot core fading to orange at the rim
    ax, ay, aw = w * 0.5, h * 0.74, w * 0.13
    arch = ((np.abs(xx - ax) < aw) & (yy > ay) & (yy < h * 0.9)) | (((xx - ax) ** 2 + (yy - ay) ** 2) < aw ** 2)
    mouth = arch.astype(F) * m
    lay[..., :3] = pk.fade_to(lay[..., :3], GLOW, mouth[..., None])
    mouth = mouth * np.clip(1 - np.abs(xx - ax) / aw, 0, 1) ** 0.7
    lay[..., :3] = pk.fade_to(lay[..., :3], GLOW_HOT, mouth[..., None])
    glow = np.exp(-np.sqrt((xx - w * 0.5) ** 2 + (yy - h * 0.78) ** 2) / (w * 0.18)) * m
    lay[..., :3] = pk.fade_to(lay[..., :3], GLOW, (glow * 0.6)[..., None])
    return lay


def gear(r, rng, teeth=None):
    teeth = teeth or int(10 + r / (10 * S))
    size = int(r * 2 + 4)
    c = size / 2

    def fn(d, ss):
        pts = []
        for i in range(teeth * 4):
            a = i * np.pi * 2 / (teeth * 4)
            rr = r if (i % 4) in (1, 2) else r * 0.86
            pts.append((c + np.cos(a) * rr, c + np.sin(a) * rr))
        _poly(d, pts, ss)
    m = pk.draw_mask(size, size, fn)
    yy, xx = np.mgrid[0:size, 0:size].astype(F)
    d = np.sqrt((xx - c) ** 2 + (yy - c) ** 2)
    holes = sum(np.clip(r * 0.13 - np.sqrt((xx - c - np.cos(a) * r * 0.5) ** 2 + (yy - c - np.sin(a) * r * 0.5) ** 2), 0, 1) for a in np.linspace(0, np.pi * 2, 6, endpoint=False))
    m = np.clip(m - holes, 0, 1)
    lay = _shade_mask(m, IRON, rng, tex=0.3)
    hub = np.clip(r * 0.16 - d, 0, 1)
    lay[..., :3] = pk.fade_to(lay[..., :3], IRON_LIGHT, hub[..., None] * 0.7)
    return lay


def girders(layer, rng, y, x0, x1, depth=34 * S, color=IRON_DARK):
    """A lattice truss between x0 and x1 with its top at y."""
    w = int(x1 - x0)
    hh = int(depth + 8)

    def fn(d, ss):
        d.rectangle([0, 0, w * ss, 5 * S * ss], fill=255)
        d.rectangle([0, (depth - 5 * S) * ss, w * ss, depth * ss], fill=255)
        step = depth
        x = 0.0
        while x < w:
            d.line([(x * ss, 4 * S * ss), ((x + step) * ss, (depth - 4 * S) * ss)], fill=255, width=int(3 * S * ss))
            d.line([((x + step) * ss, 4 * S * ss), ((x + 2 * step) * ss, (depth - 4 * S) * ss)], fill=255, width=int(3 * S * ss))
            x += 2 * step
    m = pk.draw_mask(w, hh, fn)
    _paste(layer, _shade_mask(m, color, rng, rim_amt=0.6), x0, y)


def pipe(layer, rng, y, r, color=IRON):
    """A full-width horizontal pipe with flanges (wraps in x)."""
    ys = np.arange(H, dtype=F)
    prof = np.clip(r - np.abs(ys - y), 0, 1)
    m = np.repeat(prof[:, None], W, axis=1)
    flange = np.zeros(W, F)
    for fx in np.arange(rng.uniform(0, 200 * S), W, rng.uniform(260, 420) * S):
        flange[int(fx): int(fx + 9 * S)] = 1
    m = np.maximum(m, np.clip(r * 1.25 - np.abs(ys - y), 0, 1)[:, None] * flange[None, :])
    lay = pk.canvas(W, H)
    shade_y = np.clip((ys - (y - r)) / (2 * r), 0, 1)  # cylinder: lit band on top, hot reflection underneath
    col = pk.mixc(color[:3] * 1.35, color[:3] * 0.45, shade_y[:, None, None] * np.ones((1, W, 1), F))
    col = pk.fade_to(col, GLOW, (np.clip((shade_y - 0.82) * 5, 0, 1) * 0.7)[:, None, None] * np.ones((1, W, 1), F))
    lay[..., :3] = col
    lay[..., 3] = m
    pk.over_layer(layer, lay)


def chains(layer, rng, n, y_top, len_range, color=IRON_DARK):
    m = Image.new("L", (W * 2, H * 2), 0)
    d = ImageDraw.Draw(m)
    for _ in range(n):
        x = rng.uniform(0, W)
        ln = rng.uniform(*len_range)
        y = y_top
        while y < y_top + ln:  # alternating links
            d.ellipse([(x - 3 * S) * 2, y * 2, (x + 3 * S) * 2, (y + 9 * S) * 2], outline=255, width=int(2 * S * 2))
            y += 7 * S
        if rng.random() < 0.6:  # hook
            d.arc([(x - 7 * S) * 2, (y - 2 * S) * 2, (x + 7 * S) * 2, (y + 12 * S) * 2], 0, 200, fill=255, width=int(3 * S * 2))
    mm = np.asarray(m.resize((W, H), Image.LANCZOS), dtype=F) / 255.0
    pk.over(layer, color, mm)


def _paste(dst, src, x, y):
    x, y = int(x), int(y)
    h, w = src.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(dst.shape[1], x + w), min(dst.shape[0], y + h)
    if x1 <= x0 or y1 <= y0:
        return
    sub = src[y0 - y: y1 - y, x0 - x: x1 - x]
    pk.over_layer(dst[y0:y1, x0:x1], sub)


def haze(layer, amount):
    layer[..., :3] = pk.fade_to(layer[..., :3], HAZE, amount)


def floor_glow(layer, y_frac, amount=0.7):
    """Molten light pooling at the bottom of each layer."""
    ys = np.arange(H, dtype=F)
    g = np.clip((ys - y_frac * H) / ((1 - y_frac) * H), 0, 1) ** 1.5
    layer[..., :3] = pk.fade_to(layer[..., :3], GLOW, (g * amount)[:, None, None] * layer[..., 3:4])


def main():
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:] or ["sky", "far", "mid", "works", "near"]
    if "sky" in only:
        pk.save(sky(), os.path.join(OUT, "bg_sky.png"))
    if "far" in only:
        l = cavern(11, 0.02, 0.86, 0.22, ROCK, 0.45)
        floor_glow(l, 0.6, 0.5)
        pk.save(l, os.path.join(OUT, "bg_far.png"))
    if "mid" in only:
        rng = np.random.default_rng(21)
        l = cavern(22, -0.06, 0.95, 0.18, ROCK_DARK.copy() * 1.6, 0.25)
        x = 60 * S
        while x < W - 260 * S:
            fw = rng.uniform(150, 230) * S
            fh = fw * rng.uniform(1.4, 1.9)
            _paste(l, furnace(int(fw), int(fh), rng), x, 0.82 * H - fh)
            x += fw + rng.uniform(160, 380) * S
        haze(l, 0.12)
        floor_glow(l, 0.55, 0.35)
        pk.save(l, os.path.join(OUT, "bg_mid.png"))
    if "works" in only:
        rng = np.random.default_rng(31)
        l = pk.canvas(W, H)
        for gx, gy, r in ((0.12, 0.42, 90), (0.2, 0.62, 52), (0.55, 0.32, 118), (0.83, 0.56, 76)):
            g = gear(r * S, rng)
            g[..., :3] *= 0.62  # gears sit in shadow behind the play space
            _paste(l, g, gx * W - g.shape[1] / 2, gy * H - g.shape[0] / 2)
        girders(l, rng, 0.2 * H, 0, W)
        girders(l, rng, 0.62 * H, 0.3 * W, 0.72 * W, 26 * S)
        chains(l, rng, 9, 0.2 * H + 30 * S, (60 * S, 180 * S))
        haze(l, 0.2)
        floor_glow(l, 0.5, 0.35)
        pk.save(l, os.path.join(OUT, "bg_works.png"))
    if "near" in only:
        rng = np.random.default_rng(41)
        l = pk.canvas(W, H)
        pipe(l, rng, 0.05 * H, 18 * S)
        pipe(l, rng, 0.12 * H, 9 * S, IRON_DARK * 1.4)
        chains(l, rng, 6, 0.08 * H + 20 * S, (120 * S, 300 * S), rgb("120d10"))
        pk.save(l, os.path.join(OUT, "bg_near.png"))
    print("depths layers:", ", ".join(only))


if __name__ == "__main__":
    main()
