"""Parallax layers for the Wilds (moonlit glowing forest) and the Core (violet crystal void).

    python3 tools/paint/region_bg.py wilds|core

Same format as city_bg.py / depths_bg.py (1920x540 logical at 1.5x, wraps in x; sky one screen).
Parallax factors live in Background.PAINTED.
"""
import os
import sys
import numpy as np
from PIL import ImageDraw  # noqa: F401  (draw_mask callbacks receive ImageDraw)

sys.path.insert(0, os.path.dirname(__file__))
import pk  # noqa: E402
from pk import rgb, F  # noqa: E402
from depths_bg import S, W, H, _shade_mask, _paste, _poly  # noqa: E402
import city_bg  # noqa: E402  (its branching tree painter, recoloured for night)


def halo(lay, col, r, amt):
    """Soft glow behind everything painted on a layer."""
    g = pk.canvas(lay.shape[1], lay.shape[0])
    g[..., :3] = col[:3]
    g[..., 3] = np.clip(pk.blur(lay[..., 3], r) * amt, 0, 0.8)
    pk.over_layer(g, lay)
    return g

ART = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "art")


def stars(img, rng, n, col=rgb("ffffff"), ymax=0.7):
    h, w = img.shape[:2]
    for _ in range(n):
        x, y = int(rng.uniform(0, w)), int(rng.uniform(0, h * ymax) ** 1.0)
        r = rng.choice([1, 1, 1, 2])
        img[max(0, y - r // 2): y + r, max(0, x - r // 2): x + r, :3] = col[:3] * rng.uniform(0.5, 1.0)


def sky(top, mid, low, glow_col, glow_at, seed, n_stars, nebula=None):
    w, h = int(960 * S), H
    img = pk.canvas(w, h)
    img[..., :3] = pk.vgrad(h, w, [(0, top), (0.55, mid), (1, low)])
    img[..., 3] = 1
    rng = np.random.default_rng(seed)
    if nebula is not None:
        n = pk.fbm(w, h, 3, rng, 6)
        img[..., :3] = pk.fade_to(img[..., :3], nebula, np.clip((n - 0.5) * 2.2, 0, 0.6))
    stars(img, rng, n_stars)
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    d = np.sqrt((xx - glow_at[0] * w) ** 2 + (yy - glow_at[1] * h) ** 2)
    img[..., :3] = pk.fade_to(img[..., :3], glow_col, np.exp(-d / (140 * S)) * 0.5 + np.clip((26 * S - d) / 2, 0, 1))
    return img


def ridges(seed, base, height, col, rim, haze_col, haze):
    rng = np.random.default_rng(seed)
    top = H * base - pk.ridge1d(W, rng, 4) * H * height
    ys = np.arange(H, dtype=F)[:, None]
    m = np.clip(ys - top[None, :], 0, 1)
    lay = _shade_mask(m, col, rng, rim=rim, rim_amt=0.22, up=1)
    lay[..., :3] = pk.fade_to(lay[..., :3], haze_col, haze)
    return lay


def tree(w, h, rng, bark, leaf, rim, glow):
    """Ancient tree: tapering trunk with root flare, a canopy of leaf masses, glowing fungus on the trunk."""
    def fn(d, ss):
        _poly(d, [(w * 0.38, h), (w * 0.44, h * 0.35), (w * 0.56, h * 0.35), (w * 0.62, h), (w * 0.75, h), (w * 0.25, h)], ss)
        for _ in range(16):
            cx, cy = rng.uniform(0.12, 0.88) * w, rng.uniform(0.05, 0.42) * h
            r = rng.uniform(0.1, 0.2) * w
            d.ellipse([(cx - r) * ss, (cy - r * 0.7) * ss, (cx + r) * ss, (cy + r * 0.7) * ss], fill=255)
    m = pk.draw_mask(w, h, fn)
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    canopy = (yy < h * 0.5).astype(F)
    lay = _shade_mask(m, bark, rng, rim=rim, rim_amt=0.7, up=1)
    lay[..., :3] = pk.fade_to(lay[..., :3], leaf, (canopy * m * 0.75)[..., None])
    for _ in range(5):  # glowing shelf fungus
        fx, fy = w * rng.uniform(0.44, 0.56), h * rng.uniform(0.5, 0.92)
        dd = np.sqrt(((xx - fx) / 2.2) ** 2 + (yy - fy) ** 2)
        lay[..., :3] = pk.fade_to(lay[..., :3], glow, (np.clip(3 * S - dd, 0, 1) + np.exp(-dd / (8 * S)) * 0.4)[..., None] * m[..., None])
    return lay


def vines(layer, rng, n, col, bulb):
    """Vines hanging from the top of the layer with glowing seed pods."""
    def fn(d, ss):
        for _ in range(n):
            x = rng.uniform(0, W)
            ln = rng.uniform(0.1, 0.5) * H
            pts = [((x + np.sin(q * 0.5 + x) * 6 * S) * ss, (ln * q / 12) * ss) for q in range(13)]
            d.line(pts, fill=255, width=int(3 * S * ss))
            for q in range(3, 13, 3):  # leaves
                px, py = pts[q][0] / ss, pts[q][1] / ss
                d.ellipse([(px - 6 * S) * ss, (py - 3 * S) * ss, (px + 6 * S) * ss, (py + 3 * S) * ss], fill=255)
            bx, by = pts[-1][0] / ss, pts[-1][1] / ss
            d.ellipse([(bx - 4 * S) * ss, by * ss, (bx + 4 * S) * ss, (by + 8 * S) * ss], fill=128)
    m = pk.draw_mask(W, H, fn)
    pk.over(layer, col, np.clip(m * 1.2, 0, 1))
    pod = np.clip((m - 0.35) * 4, 0, 1) * (m < 0.6)
    pk.over(layer, bulb, pod)


def crystal(w, h, rng, base, light, glow):
    """A faceted crystal spire: dark left facet, bright right facet, glowing core seam."""
    tip = rng.uniform(0.35, 0.65) * w
    left = pk.poly_mask(w, h, [[(0, h), (0, h * 0.25), (tip, 0), (tip, h)]])
    right = pk.poly_mask(w, h, [[(tip, 0), (w, h * 0.3), (w, h), (tip, h)]])
    lay = pk.canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    g = (yy / h)[..., None]
    lay[..., :3] = pk.mixc(base[:3] * 0.7, base[:3] * 0.35, g)
    lay[..., :3] = np.where((right > 0.5)[..., None], pk.mixc(light[:3], base[:3], g), lay[..., :3])
    seam = np.clip(2.5 * S - np.abs(xx - tip), 0, 1) * np.clip(1 - yy / h, 0, 1)
    lay[..., :3] = pk.fade_to(lay[..., :3], glow, seam[..., None])
    lay[..., 3] = np.clip(left + right, 0, 1)
    return lay


def wilds():
    out = os.path.join(ART, "wilds")
    os.makedirs(out, exist_ok=True)
    moon = rgb("d8f4ff")
    pk.save(sky(rgb("050a1c"), rgb("12264a"), rgb("2c5a78"), moon, (0.72, 0.22), 5, 260), os.path.join(out, "bg_sky.png"))
    far = ridges(11, 0.72, 0.3, rgb("1f3654"), rgb("9fd8ff"), rgb("2c4a6a"), 0.35)
    pk.over_layer(far, ridges(12, 0.82, 0.22, rgb("182c48"), rgb("9fd8ff"), rgb("26405e"), 0.25))
    pk.save(far, os.path.join(out, "bg_far.png"))
    rng = np.random.default_rng(21)
    mid = ridges(22, 0.9, 0.08, rgb("122238"), rgb("8af4ff"), rgb("1e3550"), 0.2)
    x = 20 * S
    while x < W - 220 * S:
        tw = rng.uniform(170, 260) * S
        th = tw * rng.uniform(1.6, 2.1)
        t_ = city_bg.tree(int(tw), int(th), rng, dark=rgb("0e2028"), mid=rgb("1d4446"), light=rgb("6fc6b8"))
        _paste(mid, t_, x, 0.92 * H - t_.shape[0] * 0.97)
        x += tw + rng.uniform(60, 200) * S
    mid[..., :3] = pk.fade_to(mid[..., :3], rgb("16304a"), 0.42)  # moonlit night: the borrowed tree bark is warm
    pk.save(mid, os.path.join(out, "bg_mid.png"))
    rng = np.random.default_rng(31)
    canopy = pk.canvas(W, H)
    vines(canopy, rng, 40, rgb("0f2a2a"), rgb("c79bff"))
    pk.save(canopy, os.path.join(out, "bg_canopy.png"))
    rng = np.random.default_rng(41)
    near = pk.canvas(W, H)
    vines(near, rng, 14, rgb("081414"), rgb("8af4ff"))
    pk.save(near, os.path.join(out, "bg_near.png"))
    print("wilds layers done")


def core():
    out = os.path.join(ART, "core")
    os.makedirs(out, exist_ok=True)
    heart = rgb("ffb0f4")
    pk.save(sky(rgb("06030e"), rgb("1c0e36"), rgb("4a2270"), heart, (0.5, 0.55), 7, 320, nebula=rgb("7a3aa8")), os.path.join(out, "bg_sky.png"))
    base, light, glow = rgb("4a3a8a"), rgb("b8a8ff"), rgb("ff9af0")
    for name, seed, n, size, y0, y1, haze in (("far", 11, 22, (20, 56), 0.2, 0.8, 0.5), ("mid", 21, 6, (60, 120), 0.45, 1.0, 0.4)):
        rng = np.random.default_rng(seed)
        lay = pk.canvas(W, H)
        for _ in range(n):  # floating shards (far) / spires rising from below (mid)
            cw = rng.uniform(*size) * S
            ch = cw * rng.uniform(1.8, 3.2)
            cy = rng.uniform(y0, y1) * H - (ch if name == "mid" else 0)
            if name == "mid":
                cy = H * rng.uniform(0.86, 1.02) - ch
            _paste(lay, crystal(int(cw), int(ch), rng, base, light, glow), rng.uniform(0, W - cw), cy)
        lay[..., :3] = pk.fade_to(lay[..., :3], rgb("2a1648"), haze)
        pk.save(halo(lay, glow, 14 * S, 0.7), os.path.join(out, f"bg_{name}.png"))
    rng = np.random.default_rng(31)
    near = pk.canvas(W, H)
    x = 0.0
    while x < W - 120 * S:  # crystal clusters hanging from above
        cw = rng.uniform(50, 110) * S
        ch = cw * rng.uniform(1.6, 2.6)
        c = crystal(int(cw), int(ch), rng, base * 0.6, light * 0.55, glow)[::-1]
        _paste(near, c, x, -rng.uniform(0.1, 0.5) * ch)
        x += cw + rng.uniform(140, 420) * S
    pk.save(halo(near, glow, 10 * S, 0.5), os.path.join(out, "bg_near.png"))
    print("core layers done")


if __name__ == "__main__":
    {"wilds": wilds, "core": core}[sys.argv[1]]()
