"""Fallen City parallax layers. Output: assets/art/city/bg_*.png (see LAYERS for parallax factors).

Logical layer size is 1920x540 (two screens wide, wraps in x); painted at 1.5x = 2880x810.
The sky is a single screen (960x540 -> 1440x810) because it never scrolls.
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
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "art", "city")

SKY_TOP, SKY_MID, SKY_LOW, SKY_HORIZON = rgb("6c6aa8"), rgb("b993b4"), rgb("f0bf98"), rgb("fbe0b8")
HAZE = rgb("e9c4a8")
SUN = (0.70, 0.40)  # fraction of the screen
STONE, STONE_DARK, STONE_LIGHT = rgb("d6c2a2"), rgb("8a7768"), rgb("f2e2c4")
COPPER, COPPER_DARK = rgb("5f9c8a"), rgb("3e6c64")
GRASS, GRASS_DARK, GRASS_LIGHT = rgb("8fb862"), rgb("4f7a48"), rgb("cde58e")
SHADOW = rgb("6a5a86")  # cool lilac shadow
CLOUD_LIT, CLOUD_SH = rgb("fff1dc"), rgb("b49ac2")


def sky():
    w, h = int(960 * S), H
    img = pk.canvas(w, h)
    img[..., :3] = pk.vgrad(h, w, [(0, SKY_TOP), (0.38, SKY_MID), (0.68, SKY_LOW), (1, SKY_HORIZON)])
    img[..., 3] = 1
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    sx, sy = SUN[0] * w, SUN[1] * h
    d = np.sqrt((xx - sx) ** 2 + (yy - sy) ** 2)
    glow = np.exp(-d / (200 * S)) * 0.55 + np.exp(-d / (60 * S)) * 0.5
    img[..., :3] = pk.fade_to(img[..., :3], rgb("fff4dc"), glow)
    disc = np.clip((34 * S - d) / 2.0, 0, 1)
    img[..., :3] = pk.fade_to(img[..., :3], rgb("fffaf0"), disc)
    # faint high cirrus streaks
    rng = np.random.default_rng(11)
    n = pk.fbm(w, h, 3, rng, 5, aspect=0.25, wrap_x=False)
    streak = np.clip((n - 0.55) * 4, 0, 1) * np.clip(1 - yy / (h * 0.5), 0, 1) * 0.35
    img[..., :3] = pk.fade_to(img[..., :3], rgb("fde9d6"), streak)
    return img


def clouds(seed, y0, y1, density, scale, lit=CLOUD_LIT, sh=CLOUD_SH, alpha=1.0):
    """Painted cumulus band between y0..y1 (fractions), lit from the sun side (upper right)."""
    rng = np.random.default_rng(seed)
    n = pk.fbm(W, H, scale, rng, 6, gain=0.55, aspect=0.6)
    yy = np.linspace(0, 1, H, dtype=F)[:, None]
    band = np.clip(1 - np.abs((yy - (y0 + y1) / 2) / ((y1 - y0) / 2)), 0, 1) ** 0.6
    dens = np.clip((n * band - (1 - density)) * 5.0, 0, 1)
    dens = pk.blur(dens, 1.2)
    # self shadow: compare with density offset toward the sun
    toward = pk.blur(np.roll(np.roll(dens, -int(14 * S), axis=1), int(10 * S), axis=0), 6)
    light = np.clip(dens - toward * 0.9 + 0.35, 0, 1)
    img = pk.canvas(W, H)
    img[..., :3] = pk.mixc(sh[:3], lit[:3], light[..., None])
    img[..., 3] = dens * alpha
    return img


def mountains(seed, base_y, height, far):
    rng = np.random.default_rng(seed)
    line = pk.ridge1d(W, rng, 5, 7, 0.55)
    top = (base_y - line * height) * H
    mask = pk.heightline_mask(W, H, top)
    rough = pk.fbm(W, H, 10, rng, 6, aspect=1.0)
    hmap = pk.blur(mask, 3) * 0.6 + rough * 0.4
    gy, gx = np.gradient(hmap)
    lam = np.clip((gx * 1.0 - gy * 0.6) * 60, -1, 1)  # sun from the right and above
    base = pk.mixc(rgb("9b8aa8")[:3], rgb("c7a7a4")[:3], np.clip(lam * 0.5 + 0.5, 0, 1)[..., None])
    depth = np.clip((np.arange(H, dtype=F)[:, None] - top[None, :]) / (height * H + 1), 0, 1)
    col = pk.fade_to(base, HAZE, far + depth * 0.35)
    # snow/light on the sunlit crest
    crest = pk.edge_light(mask, -1, 1, 4) * np.clip(lam + 0.3, 0, 1)
    col = pk.fade_to(col, rgb("fbe6cf"), crest * (1 - far) * 0.8)
    img = pk.canvas(W, H)
    img[..., :3] = col
    img[..., 3] = mask
    return img


def island(w, h, rng, buildings=True, waterfall=False):
    """A floating island sprite: grassy top, eroded rock underside with strata, roots, optional ruins."""
    img = pk.canvas(w, h)
    top_y = h * 0.32
    xs = np.arange(w, dtype=F)
    u = (xs / w) * 2 - 1
    lip = top_y + (pk.ridge1d(w, rng, 3, 4, 0.5, sharp=False) - 0.5) * h * 0.06
    depth = (h - top_y) * 0.92 * np.clip(1 - np.abs(u) ** 1.6, 0, 1) ** 0.55
    jag = pk.ridge1d(w, rng, 9, 5, 0.6)
    bottom = lip + depth * (0.55 + 0.45 * jag)
    taper = np.clip(1 - np.abs(u) ** 6, 0, 1)
    yy = np.arange(h, dtype=F)[:, None]
    mask = np.clip(yy - lip[None, :] + 0.5, 0, 1) * np.clip(bottom[None, :] - yy + 0.5, 0, 1) * (taper[None, :] > 0.02)
    mask = pk.blur(mask, 0.7)
    rough = pk.fbm(w, h, 8, rng, 5, wrap_x=False)
    streaks = pk.fbm(w, h, 14, rng, 4, wrap_x=False, aspect=0.15)
    strata = (np.sin(yy * 0.07 + rough * 9.0) * 0.5 + 0.5) * 0.6 + streaks * 0.4
    rel = np.clip((yy - lip[None, :]) / (bottom[None, :] - lip[None, :] + 1), 0, 1)
    rock = pk.mixc(rgb("b49b86")[:3], rgb("5d4c5e")[:3], (rel ** 0.8)[..., None])
    rock = pk.shade(rock, (strata - 0.5) * 0.3 + (rough - 0.5) * 0.45)
    rock = pk.fade_to(rock, rgb("3a2f40"), pk.edge_light(np.clip(mask, 0, 1), 0, -1, 10 * S) * 0.0 + np.clip(1 - (yy - lip[None, :]) / (h * 0.12), 0, 1) * 0.35)
    lit = pk.edge_light(mask, -1, 0, 6 * S)  # sun from the right lights the right face
    rock = pk.fade_to(rock, rgb("f2d2aa"), lit * 0.55)
    img[..., :3] = rock
    img[..., 3] = mask
    # grass cap with a lit edge and soft overhang
    gth = h * 0.022 + rough * h * 0.03
    cap = np.clip(yy - lip[None, :] + 0.5, 0, 1) * np.clip(lip[None, :] + gth - yy, 0, 1) * (mask > 0.1)
    def blades(d, ss):
        for k in range(int(w / (2.2 * S))):
            x = rng.uniform(0.02, 0.98) * w
            b = float(np.interp(x, xs, lip)) + 1
            if float(np.interp(x, xs, taper)) < 0.2:
                continue
            ln = rng.uniform(2, 6) * S
            d.line([(x * ss, b * ss), ((x + rng.uniform(-2, 2) * S) * ss, (b - ln) * ss)], fill=255, width=max(1, int(1.1 * S * ss)))
    cap = np.clip(cap + pk.draw_mask(w, h, blades), 0, 1)
    gcol = pk.mixc(GRASS_DARK[:3], GRASS[:3], np.clip(1 - (yy - lip[None, :]) / (gth + 1), 0, 1)[..., None])
    pk.over(img, gcol, cap)
    pk.over(img, GRASS_LIGHT, pk.edge_light(cap, -1, 1, 1.5) * 0.7)
    # hanging roots
    def roots(d, ss):
        for _ in range(int(w / 14)):
            x = rng.uniform(0.1, 0.9) * w
            b = float(np.interp(x, xs, bottom)) - 3
            ln = rng.uniform(0.06, 0.25) * h
            pts = [(x + np.sin(k * 0.6) * 2 * ss / 2, b + k * ln / 8) for k in range(9)]
            d.line([(px * ss, py * ss) for px, py in pts], fill=255, width=max(1, int(1.2 * ss)))
    rm = pk.draw_mask(w, h, roots)
    pk.over(img, rgb("4a3b48"), rm * 0.8)
    if buildings:
        _tiny_ruins(img, lip, w, h, rng)
    if waterfall:
        x = int(rng.uniform(0.25, 0.75) * w)
        y = int(np.interp(x, xs, lip)) + 2
        fall = np.zeros((h, w), F)
        wdt = max(3, int(w * 0.025))
        fall[y:, x - wdt:x + wdt] = 1
        fall = pk.blur(fall, 1.5) * np.clip(1 - (yy - y) / (h - y + 1), 0, 1)
        pk.over(img, rgb("eaf6ff"), fall * 0.85)
    return img


def _tiny_ruins(img, lip, w, h, rng):
    def draw(d, ss):
        x = rng.uniform(0.15, 0.3) * w
        while x < w * 0.8:
            bw = rng.uniform(0.05, 0.11) * w
            bh = rng.uniform(0.08, 0.3) * h
            base = float(np.interp(x + bw / 2, np.arange(w), lip)) + 2
            d.rectangle([x * ss, (base - bh) * ss, (x + bw) * ss, base * ss], fill=255)
            if rng.random() < 0.6:
                d.polygon([(x * ss - 2, (base - bh) * ss), ((x + bw / 2) * ss, (base - bh - bw * 0.7) * ss), ((x + bw) * ss + 2, (base - bh) * ss)], fill=255)
            x += bw + rng.uniform(0.01, 0.05) * w
    m = pk.draw_mask(w, h, draw)
    col = np.broadcast_to(STONE[:3], img[..., :3].shape)
    pk.over(img, pk.fade_to(col, SHADOW, 0.25), m)
    pk.over(img, STONE_LIGHT, pk.edge_light(m, -1, 0, 2) * 0.7)


def scatter(layer, sprites, positions):
    for spr, (x, y) in zip(sprites, positions):
        h, w = spr.shape[:2]
        for wrap in (-W, 0, W):
            x0 = int(x + wrap)
            xa, xb = max(0, x0), min(W, x0 + w)
            ya, yb = max(0, int(y)), min(H, int(y) + h)
            if xa >= xb or ya >= yb:
                continue
            sub = spr[ya - int(y): yb - int(y), xa - x0: xb - x0]
            dst = layer[ya:yb, xa:xb]
            pk.over(dst, sub[..., :3], sub[..., 3])
    return layer


def atmos(layer, amount, color=HAZE):
    layer[..., :3] = pk.fade_to(layer[..., :3], color, amount)
    return layer


def cloud_floor(layer, y_frac, seed, color_lit=CLOUD_LIT, color_sh=CLOUD_SH):
    """Fill the bottom of a layer with a billowing sea of cloud so nothing ends in a hard edge."""
    cl = clouds(seed, y_frac - 0.05, 1.25, 0.82, 6, color_lit, color_sh)
    yy = np.linspace(0, 1, H, dtype=F)[:, None]
    solid = np.clip((yy - y_frac - 0.06) * 12, 0, 1)
    cl[..., 3] = np.maximum(cl[..., 3], np.broadcast_to(solid, cl[..., 3].shape))
    cl[..., :3] = np.where(solid[..., None] > cl[..., 3:4] * 0.99, pk.mixc(color_sh[:3], color_lit[:3], 0.55), cl[..., :3])
    pk.over_layer(layer, cl)
    return layer


# ---------------------------------------------------------------- architecture
_HG = {}


def haze_g():
    if "g" not in _HG:
        _HG["g"] = pk.vgrad(H, W, [(0, rgb("8f86b8")), (0.4, rgb("c6a2ba")), (0.7, rgb("ecc3a4")), (1, rgb("f4d6b6"))])
    return _HG["g"]


def atmos_g(layer, amount):
    layer[..., :3] = layer[..., :3] + (haze_g() - layer[..., :3]) * amount
    return layer


def masonry(w, h, rng, base, block=(11, 6), var=0.16):
    """Stone blocks in staggered courses with mortar, per-block tone and grain."""
    bw, bh = block[0] * S, block[1] * S
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    row = np.floor(yy / bh)
    off = (row % 2) * bw * 0.5
    col = np.floor((xx + off) / bw)
    tone = (np.sin(row * 12.9898 + col * 78.233) * 43758.5453) % 1.0
    grain = pk.fbm(w, h, max(2, w // 40), rng, 4, wrap_x=False)
    out = pk.shade(np.broadcast_to(base[:3], (h, w, 3)).copy(), (tone - 0.5) * var * 2 + (grain - 0.5) * 0.35)
    mort = (((yy % bh) < 1.0) | (((xx + off) % bw) < 1.0)).astype(F)
    return pk.shade(out, -mort * 0.22)


def building(w, h, rng, kind="hall"):
    img = pk.canvas(w, h)
    side = int(w * rng.uniform(0.12, 0.2))
    body_top = int(h * {"tower": 0.2, "spire": 0.3, "dome": 0.3, "hall": 0.26}[kind])
    broken = rng.random() < 0.3
    front = np.zeros((h, w), F)
    front[body_top:, side:] = 1
    sidem = pk.poly_mask(w, h, [[(0, body_top + side * 0.45), (side, body_top), (side, h), (0, h)]])
    if broken:
        top = body_top + pk.ridge1d(w, rng, 7, 4, 0.6) * h * 0.16
        cut = pk.heightline_mask(w, h, top)
        front *= cut
        sidem *= cut
    stone = masonry(w, h, rng, STONE)
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    stone = pk.fade_to(stone, STONE_DARK, np.clip((yy - body_top) / (h - body_top + 1), 0, 1) ** 1.5 * 0.45)
    stone = pk.fade_to(stone, STONE_LIGHT, np.clip(1 - (yy - body_top) / (h * 0.3), 0, 1) * 0.25)
    pk.over(img, stone, front)
    pk.over(img, pk.fade_to(stone * 0.78, SHADOW, 0.5), sidem)
    # pilasters and windows
    cols = int(rng.integers(2, 5)) if kind != "tower" else int(rng.integers(1, 3))
    storey = (h - body_top) / max(1, round((h - body_top) / (h * rng.uniform(0.13, 0.2))))
    style = rng.choice(["arch", "arch", "rect", "tall"])
    cw = (w - side) / cols
    pil = np.zeros((h, w), F)
    for c in range(cols + 1):
        x = int(side + c * cw)
        pil[body_top:, max(side, x - int(w * 0.02)): x + int(w * 0.02)] = 1
    pk.over(img, STONE_LIGHT, pil * front * 0.35)
    pk.over(img, SHADOW, pk.edge_light(pil, 1, 0, 1.2) * front * 0.3)

    def wins(d, ss):
        r = 0
        y = body_top + storey * 0.22
        while y + storey * 0.5 < h:
            for c in range(cols):
                cx = side + (c + 0.5) * cw
                ww = cw * (0.36 if style != "tall" else 0.3)
                wh = storey * (0.55 if style != "tall" else 0.68)
                x0, x1 = (cx - ww / 2) * ss, (cx + ww / 2) * ss
                if style == "rect":
                    d.rectangle([x0, y * ss, x1, (y + wh) * ss], fill=255)
                else:
                    d.rectangle([x0, (y + ww / 2) * ss, x1, (y + wh) * ss], fill=255)
                    d.ellipse([x0, y * ss, x1, (y + ww) * ss], fill=255)
            y += storey
            r += 1
    wm = pk.draw_mask(w, h, wins) * front
    inner = pk.fade_to(np.broadcast_to(rgb("2b2338")[:3], (h, w, 3)), rgb("4a3a52"), np.clip(pk.fbm(w, h, 6, rng, 3, wrap_x=False), 0, 1) * 0.5)
    pk.over(img, inner, wm)
    lit = (pk.value_noise(w, h, max(2, cols), 8, rng, False) > 0.86).astype(F) * wm
    pk.over(img, rgb("ffc77a"), pk.blur(lit, 0.6) * 0.9)
    pk.over(img, STONE_LIGHT, pk.edge_light(wm, 0, -1, 1.6) * 0.75)  # sills catch light
    pk.over(img, rgb("1f1828"), pk.edge_light(wm, -1, 1, 1.5) * 0.5)  # reveal shadow
    # cornices per storey
    y = body_top
    while y < h:
        yi = int(y)
        band = np.zeros((h, w), F)
        band[max(0, yi - int(2 * S)): yi, side:] = 1
        pk.over(img, STONE_LIGHT, band * front * 0.8)
        band[:] = 0
        band[yi: yi + int(2 * S), side:] = 1
        pk.over(img, SHADOW, band * front * 0.45)
        y += storey
    # roofs
    if not broken:
        if kind in ("hall", "tower"):
            rh = h * (0.14 if kind == "hall" else 0.2)
            roof = pk.poly_mask(w, h, [[(side - 3, body_top), ((side + w) / 2, body_top - rh), (w + 3, body_top)]])
        elif kind == "spire":
            roof = pk.poly_mask(w, h, [[(side + 2, body_top), ((side + w) / 2, 0), (w - 2, body_top)]])
        else:
            roof = pk.draw_mask(w, h, lambda d, ss: d.pieslice([(side + w * 0.06) * ss, (body_top - (w - side) * 0.45) * ss, (w - w * 0.06) * ss, (body_top + (w - side) * 0.45) * ss], 180, 360, fill=255))
        tiles = ((yy % (4 * S)) < 1.2).astype(F) * 0.25
        rc = pk.shade(np.broadcast_to(COPPER[:3], (h, w, 3)).copy(), (pk.fbm(w, h, 8, rng, 4, wrap_x=False) - 0.5) * 0.5 - tiles)
        rc = pk.fade_to(rc, rgb("b5e0cc"), np.clip(pk.fbm(w, h, 20, rng, 3, wrap_x=False, aspect=5) - 0.55, 0, 1) * 1.5)
        rc = pk.fade_to(rc, COPPER_DARK, np.clip((xx - side) / (w - side + 1) * -1 + 0.6, 0, 1) * 0.0 + (xx < (side + w) / 2) * 0.25)
        pk.over(img, rc, roof)
        pk.over(img, rgb("d8f2e6"), pk.edge_light(roof, -1, 1, 2) * 0.65)
    else:
        # exposed timber beams poking out of the broken top
        def beams(d, ss):
            for _ in range(int(rng.integers(2, 5))):
                x = rng.uniform(side, w)
                d.line([(x * ss, (body_top + h * 0.12) * ss), ((x + rng.uniform(-8, 8) * S) * ss, (body_top - rng.uniform(2, 14) * S) * ss)], fill=255, width=int(2 * S * ss))
        pk.over(img, rgb("5a4234"), pk.draw_mask(w, h, beams) * 0.9)
    pk.over(img, rgb("fff0d2"), pk.edge_light(front, -1, 0, 2.5) * 0.55)
    # ivy strands hanging from the roofline and cornices
    def ivy(d, ss):
        for _ in range(int(w / (14 * S)) + 1):
            x = rng.uniform(side, w)
            y0 = body_top + rng.choice([0, 1, 2]) * storey
            ln = rng.uniform(0.1, 0.45) * h
            pts = [(x + np.sin(k * 0.9 + x) * 2 * S, y0 + ln * k / 10) for k in range(11)]
            d.line([(px * ss, py * ss) for px, py in pts], fill=255, width=int(1.6 * S * ss))
            for px, py in pts[1::2]:
                r = rng.uniform(1.5, 3.2) * S
                d.ellipse([(px - r) * ss, (py - r) * ss, (px + r) * ss, (py + r) * ss], fill=255)
    im = pk.draw_mask(w, h, ivy) * np.clip(front + sidem, 0, 1)
    pk.over(img, GRASS_DARK, im * 0.95)
    pk.over(img, GRASS, pk.edge_light(im, -1, 1, 1.2) * 0.8)
    return img


def city_cluster(cw, rng, scale, n_build):
    """A floating shelf of rock carrying a tight cluster of buildings, tallest at the back."""
    ch = int(cw * 1.05)
    spr = pk.canvas(cw, ch)
    ih = int(cw * 0.5)
    isl = island(cw, ih, rng, buildings=False, waterfall=rng.random() < 0.6)
    lip_y = ch - ih + ih * 0.32
    bl = []
    for i in range(n_build):
        kind = rng.choice(["tower", "spire", "hall", "dome", "hall"])
        bw = int(rng.uniform(55, 110) * S * scale * (0.6 if kind in ("tower", "spire") else 1))
        bh = int(rng.uniform(110, 210) * S * scale * (1.6 if kind in ("tower", "spire") else 1))
        x = rng.uniform(0.12, 0.88) * cw - bw / 2
        bl.append((bh, building(bw, bh, rng, kind), x))
    bl.sort(key=lambda b: -b[0])
    for bh, b, x in bl:
        y = lip_y - bh + rng.uniform(2, 8) * S
        _paste(spr, b, x, y)
    _paste(spr, isl, 0, ch - ih)
    return spr, lip_y


def _paste(dst, src, x, y):
    h, w = src.shape[:2]
    H2, W2 = dst.shape[:2]
    x0, y0 = int(x), int(y)
    xa, xb, ya, yb = max(0, x0), min(W2, x0 + w), max(0, y0), min(H2, y0 + h)
    if xa < xb and ya < yb:
        sub = src[ya - y0: yb - y0, xa - x0: xb - x0]
        pk.over(dst[ya:yb, xa:xb], sub[..., :3], sub[..., 3])


def bridge(layer, rng, y, x0, x1, broken_at):
    span = 76 * S
    deck_h = 16 * S
    wall_h = 64 * S

    def shape(d, ss):
        d.rectangle([x0 * ss, y * ss, broken_at * ss, (y + deck_h + wall_h) * ss], fill=255)
        n = int((broken_at - x0) / span) + 1
        for i in range(n):
            px = x0 + i * span
            d.polygon([((px - 9 * S) * ss, (y + deck_h) * ss), ((px + 9 * S) * ss, (y + deck_h) * ss), ((px + 13 * S) * ss, (y + 300 * S) * ss), ((px - 13 * S) * ss, (y + 300 * S) * ss)], fill=255)
            if px + span <= broken_at + span * 0.5:
                d.rectangle([(px + 9 * S) * ss, (y + deck_h + wall_h * 0.45) * ss, (px + span - 9 * S) * ss, (y + 400 * S) * ss], fill=0)
                d.ellipse([(px + 9 * S) * ss, (y + deck_h + 6 * S) * ss, (px + span - 9 * S) * ss, (y + deck_h + wall_h * 0.45 + (span - 18 * S) / 2) * ss], fill=0)
        # parapet posts
        for k in range(int((broken_at - x0) / (14 * S))):
            px = x0 + k * 14 * S
            d.rectangle([px * ss, (y - 7 * S) * ss, (px + 5 * S) * ss, y * ss], fill=255)
    m = pk.draw_mask(W, H, shape)
    jag = pk.ridge1d(H, rng, 8, 4, 0.6) * 22 * S
    xs = np.arange(W, dtype=F)[None, :]
    m *= np.clip(broken_at - jag[:, None] - xs, 0, 1)
    stone = masonry(W, H, rng, STONE, (14, 7))
    yy = np.arange(H, dtype=F)[:, None]
    stone = pk.fade_to(stone, STONE_DARK, np.clip((yy - y) / (260 * S), 0, 1) * 0.6)
    pk.over(layer, stone, m)
    pk.over(layer, STONE_LIGHT, pk.edge_light(m, -1, 1, 2) * 0.7)
    pk.over(layer, rgb("4a3c58"), pk.edge_light(m, 1, -1, 5) * 0.35)
    # tumbling blocks below the break
    def rubble(d, ss):
        for k in range(7):
            bx = broken_at + rng.uniform(-10, 40) * S
            by = y + rng.uniform(40, 260) * S
            r = rng.uniform(4, 9) * S
            d.polygon([((bx - r) * ss, by * ss), (bx * ss, (by - r) * ss), ((bx + r) * ss, (by + r * 0.3) * ss), ((bx + r * 0.2) * ss, (by + r) * ss)], fill=255)
    rb = pk.draw_mask(W, H, rubble)
    pk.over(layer, pk.fade_to(stone, HAZE, 0.2), rb)
    return layer


def tree(w, h, rng, dark=GRASS_DARK, mid=GRASS, light=GRASS_LIGHT):
    """Branching trunk; canopy of separate leaf masses at the branch tips, each lit from the upper right
    with darker undersides and sky gaps between masses. Painted on a padded canvas, cropped to content."""
    w0 = w
    w, h = int(w * 1.8), int(h * 1.3)
    img = pk.canvas(w, h)
    segs, tips = [], []

    def grow(x, y, ang, ln, wd, depth):
        x2, y2 = x + np.cos(ang) * ln, y - np.sin(ang) * ln
        segs.append((x, y, x2, y2, wd))
        if depth == 0:
            tips.append((x2, y2))
            return
        for k in range(2 if depth < 3 else 3):
            spread = rng.uniform(0.3, 0.55) * (1 if k % 2 else -1) + (0 if k < 2 else rng.normal(0, 0.15))
            grow(x2, y2, ang + spread, ln * rng.uniform(0.62, 0.78), wd * 0.62, depth - 1)

    grow(w * 0.5, h, np.pi / 2 + rng.normal(0, 0.06), h * 0.26, w0 * 0.075, 3)

    def bark_draw(d, ss):
        for (x, y, x2, y2, wd) in segs:
            d.line([(x * ss, y * ss), (x2 * ss, y2 * ss)], fill=255, width=max(1, int(wd * ss)))
            r = wd * ss * 0.5
            d.ellipse([x2 * ss - r, y2 * ss - r, x2 * ss + r, y2 * ss + r], fill=255)
    trunk = pk.draw_mask(w, h, bark_draw)
    bark = pk.shade(np.broadcast_to(rgb("5e473f")[:3], (h, w, 3)).copy(), (pk.fbm(w, h, 10, rng, 3, wrap_x=False, aspect=0.3) - 0.5) * 0.6)
    pk.over(img, bark, trunk)
    pk.over(img, rgb("b8967a"), pk.edge_light(trunk, 1, -1, 1.5) * 0.55)
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    leafn = pk.fbm(w, h, max(6, w // 6), rng, 2, wrap_x=False)
    order = sorted(tips, key=lambda t: rng.random())
    for (tx, ty) in order:
        R = rng.uniform(0.13, 0.19) * w0
        mass = np.zeros((h, w), F)
        hl = np.zeros((h, w), F)
        for _ in range(26):
            a_ = rng.uniform(0, 2 * np.pi)
            rr = R * np.sqrt(rng.random()) * 0.8
            x, y = tx + np.cos(a_) * rr, ty - R * 0.25 + np.sin(a_) * rr * 0.7
            r = R * rng.uniform(0.28, 0.45)
            d = np.sqrt((xx - x) ** 2 + (yy - y) ** 2)
            m = np.clip(r * (0.85 + leafn * 0.35) - d, 0, 1)
            # each clump's own sunlit cap (upper right)
            hl = np.maximum(hl, m * np.clip(((xx - x) * 0.55 - (yy - y) * 0.85) / r, 0, 1))
            mass = np.maximum(mass, m)
        # big-form light across the whole mass, dark underside
        form = np.clip(((xx - tx) * 0.5 - (yy - ty + R * 0.25) * 0.9) / R * 0.55 + 0.5, 0, 1)
        lt = np.clip(form * 0.7 + hl * 0.45, 0, 1)
        col = pk.mixc(dark[:3] * 0.8, mid[:3], lt[..., None])
        col = pk.fade_to(col, light, np.clip(lt - 0.7, 0, 1) * 2.4)
        pk.over(img, col, mass)
    ys, xs = np.nonzero(img[..., 3] > 0.01)
    return img[ys.min():, xs.min():xs.max() + 1]


LAYERS = [  # name, parallax factor (x), vertical factor
    ("sky", 0.0, 0.0),
    ("clouds", 0.015, 0.01),
    ("mountains", 0.04, 0.02),
    ("islands", 0.10, 0.04),
    ("skyline", 0.22, 0.07),
    ("near", 0.40, 0.12),
]


def painterly(img, seed, amt=0.05):
    """Low-frequency hue/value drift and gentle softening so layers read painted, not vector."""
    rng = np.random.default_rng(seed)
    h, w = img.shape[:2]
    n1 = pk.fbm(w, h, 4, rng, 4) - 0.5
    n2 = pk.fbm(w, h, 9, rng, 3) - 0.5
    img[..., 0] = np.clip(img[..., 0] * (1 + n1 * amt * 2), 0, 1)
    img[..., 2] = np.clip(img[..., 2] * (1 - n1 * amt * 2), 0, 1)
    img[..., :3] = np.clip(img[..., :3] * (1 + n2[..., None] * amt), 0, 1)
    rgbp = pk.blur(img[..., :3] * img[..., 3:4], 0.6)
    a = pk.blur(img[..., 3], 0.6)
    img[..., :3] = rgbp / np.maximum(a[..., None], 1e-4)
    img[..., 3] = a
    return img


_save = pk.save


def _psave(img, path, scale=1.0):
    _save(painterly(img, hash(os.path.basename(path)) % 1000), path, scale)


def main():
    pk.save = _psave
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:] or [l[0] for l in LAYERS]
    if "sky" in only:
        pk.save(sky(), os.path.join(OUT, "bg_sky.png"))
    if "clouds" in only:
        l = clouds(3, 0.06, 0.34, 0.5, 3, alpha=0.85)
        pk.over_layer(l, clouds(4, 0.5, 0.72, 0.45, 4, alpha=0.6))
        pk.save(l, os.path.join(OUT, "bg_clouds.png"))
    if "mountains" in only:
        l = mountains(21, 0.62, 0.28, 0.6)
        pk.over_layer(l, mountains(22, 0.7, 0.22, 0.4))
        cloud_floor(l, 0.7, 23)
        pk.save(l, os.path.join(OUT, "bg_mountains.png"))
    if "islands" in only:
        rng = np.random.default_rng(31)
        l = pk.canvas(W, H)
        x = 30 * S
        while x < W - 80 * S:
            iw = int(rng.uniform(90, 220) * S)
            spr = island(iw, int(iw * rng.uniform(0.55, 0.8)), rng, buildings=rng.random() < 0.6, waterfall=rng.random() < 0.5)
            _paste(l, spr, x, rng.uniform(0.2, 0.52) * H)
            x += iw + rng.uniform(90, 260) * S
        atmos_g(l, 0.5)
        cloud_floor(l, 0.78, 32)
        pk.save(l, os.path.join(OUT, "bg_islands.png"))
    if "skyline" in only:
        rng = np.random.default_rng(41)
        l = pk.canvas(W, H)
        for (fx, fy, cw, sc, nb) in ((0.03, 0.56, 520, 0.62, 9), (0.40, 0.64, 380, 0.5, 6), (0.66, 0.52, 600, 0.66, 11)):
            c, lip = city_cluster(int(cw * S), rng, sc, nb)
            _paste(l, c, fx * W, fy * H - lip)
        atmos_g(l, 0.42)
        cloud_floor(l, 0.84, 44)
        pk.save(l, os.path.join(OUT, "bg_skyline.png"))
    if "near" in only:
        rng = np.random.default_rng(51)
        l = pk.canvas(W, H)
        left = island(int(0.36 * W), int(0.36 * W * 0.52), rng, buildings=False, waterfall=True)
        right = island(int(0.4 * W), int(0.4 * W * 0.5), rng, buildings=False)
        tw = building(int(110 * S), int(380 * S), rng, "tower")
        _paste(l, tw, 0.16 * W, 0.62 * H - 380 * S + 8 * S)
        hall = building(int(200 * S), int(230 * S), rng, "hall")
        _paste(l, hall, 0.7 * W, 0.62 * H - 230 * S + 8 * S)
        spire = building(int(80 * S), int(300 * S), rng, "spire")
        _paste(l, spire, 0.88 * W, 0.62 * H - 300 * S + 8 * S)
        for i in range(4):
            t_ = tree(int(rng.uniform(110, 160) * S), int(rng.uniform(140, 190) * S), rng)
            x = (rng.uniform(0.0, 0.12) if i < 2 else rng.uniform(0.62, 0.8)) * W
            _paste(l, t_, x, 0.62 * H - t_.shape[0] * 0.95)
        _paste(l, left, 0.0 * W, 0.62 * H - left.shape[0] * 0.32)
        _paste(l, right, 0.6 * W, 0.62 * H - right.shape[0] * 0.32)
        bridge(l, rng, 0.62 * H - 6 * S, 0.33 * W, 0.62 * W, 0.5 * W)
        atmos_g(l, 0.16)
        cloud_floor(l, 0.88, 52)
        pk.save(l, os.path.join(OUT, "bg_near.png"))
    print("city layers:", ", ".join(only))


if __name__ == "__main__":
    main()
