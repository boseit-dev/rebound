"""Painted set-dressing props for the Fallen City, plus an auto-dresser that places them on the map.

    python3 tools/paint/city_props.py

Writes assets/art/city/props/<name>.png (48 px per tile, like the terrain) and props.json:
[{"n": name, "x": world px (bottom centre), "y": world px, "z": z_index, "f": flip, "p": parallax}].
Background props sit behind the player (z -1); foreground silhouettes (z 40, parallax > 1) only along
the bottom of the screen so they frame the view without hiding gameplay. Run after build_maps changes.
"""
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))
import pk  # noqa: E402
from pk import rgb, F  # noqa: E402
import city_bg as cb  # noqa: E402

PX = 48  # px per tile (game tile = 32 px)
OUT = os.path.join(HERE, "..", "..", "assets", "art", "city", "props")
OUTLINE = rgb("2c2333")
RIM = rgb("ffe7bf")
IRON, IRON_LIGHT = rgb("3c3442"), rgb("7d6f7e")
WOOD, WOOD_DARK = rgb("8a6248"), rgb("553c34")
BRONZE, BRONZE_DARK = rgb("b9874e"), rgb("6c4a36")
CLOTH, CLOTH_DARK = rgb("a8484e"), rgb("6a2c3c")


def tex(w, h, rng, base, amt=0.45, cells=None, aspect=1.0):
    n = pk.fbm(w, h, cells or max(3, w // 14), rng, 4, wrap_x=False, aspect=aspect)
    return pk.shade(np.broadcast_to(base[:3], (h, w, 3)).copy(), (n - 0.5) * amt)


def lit(img, mask, fill, rim_amt=0.55, ao=0.35, outline=True):
    """Fill a shape, add upper-right rim light, darken toward the base, then a dark outline under it."""
    h, w = mask.shape
    if outline:
        ol = np.clip(pk.blur((mask > 0.05).astype(F), 1.0) * 3, 0, 1)
        pk.over(img, OUTLINE, ol * 0.9)
    col = fill.copy()
    col = pk.fade_to(col, RIM, pk.edge_light(mask, -1, 1, 3) * rim_amt)
    yy = np.linspace(0, 1, h, dtype=F)[:, None]
    col = pk.shade(col, -np.broadcast_to(np.clip(yy - 0.55, 0, 1) * ao * 2, (h, w)))
    pk.over(img, col, mask)
    return img


def m_(w, h, fn, ss=3):
    return pk.draw_mask(w, h, fn, ss)


# ---------------------------------------------------------------- props
def lamp(rng):
    w, h = 48, 150
    img = pk.canvas(w, h)
    post = m_(w, h, lambda d, s: (d.rectangle([21 * s, 40 * s, 27 * s, 146 * s], fill=255), d.rectangle([14 * s, 140 * s, 34 * s, 150 * s], fill=255),
                                  d.rectangle([17 * s, 132 * s, 31 * s, 141 * s], fill=255), d.polygon([(12 * s, 22 * s), (24 * s, 6 * s), (36 * s, 22 * s)], fill=255),
                                  d.rectangle([13 * s, 22 * s, 35 * s, 26 * s], fill=255), d.rectangle([14 * s, 44 * s, 34 * s, 48 * s], fill=255)))
    glass = m_(w, h, lambda d, s: d.rectangle([16 * s, 26 * s, 32 * s, 44 * s], fill=255))
    lit(img, np.clip(post + glass, 0, 1), tex(w, h, rng, IRON, 0.3))
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    glow = np.exp(-((xx - 24) ** 2 + (yy - 35) ** 2) / 90)
    pk.over(img, rgb("ffd890"), glass * 0.95)
    pk.over(img, rgb("fff6dc"), glass * glow)
    bars = m_(w, h, lambda d, s: (d.line([(24 * s, 26 * s), (24 * s, 44 * s)], fill=255, width=2 * s)))
    pk.over(img, IRON, bars * 0.8)
    return img


def statue(rng):
    """Broken statue of a robed Engine-keeper on a plinth, one arm raised, head lost."""
    w, h = 100, 200
    img = pk.canvas(w, h)
    plinth = m_(w, h, lambda d, s: (d.rectangle([12 * s, 160 * s, 88 * s, 200 * s], fill=255), d.rectangle([6 * s, 152 * s, 94 * s, 162 * s], fill=255)))
    figure = m_(w, h, lambda d, s: (d.polygon([(30 * s, 152 * s), (38 * s, 80 * s), (34 * s, 64 * s), (46 * s, 50 * s), (60 * s, 52 * s), (66 * s, 66 * s),
                                               (62 * s, 82 * s), (72 * s, 152 * s)], fill=255),
                                    d.polygon([(60 * s, 58 * s), (74 * s, 30 * s), (80 * s, 16 * s), (86 * s, 20 * s), (78 * s, 36 * s), (66 * s, 66 * s)], fill=255),
                                    d.ellipse([70 * s, 6 * s, 90 * s, 26 * s], fill=255)))
    # crack across the waist removes a wedge
    crack = m_(w, h, lambda d, s: d.polygon([(28 * s, 112 * s), (76 * s, 104 * s), (76 * s, 109 * s), (28 * s, 116 * s)], fill=255))
    figure = np.clip(figure - crack, 0, 1)
    stone = cb.masonry(w, h, rng, cb.STONE, (16, 8), 0.1)
    lit(img, plinth, stone)
    lit(img, figure, tex(w, h, rng, rgb("bcae9a"), 0.35, aspect=0.5))
    folds = m_(w, h, lambda d, s: [d.line([((40 + i * 7) * s, 84 * s), ((36 + i * 9) * s, 150 * s)], fill=255, width=s) for i in range(4)])
    pk.over(img, cb.STONE_DARK, folds * figure * 0.5)
    ring = m_(w, h, lambda d, s: d.ellipse([70 * s, 6 * s, 90 * s, 26 * s], outline=255, width=2 * s))
    pk.over(img, rgb("9a8a76"), ring * 0.8)
    moss = (pk.fbm(w, h, 8, rng, 3, wrap_x=False) > 0.62).astype(F) * np.clip(figure + plinth, 0, 1)
    pk.over(img, rgb("6f9a52"), pk.blur(moss, 0.8) * 0.75)
    return img


def pillar(rng):
    w, h = 64, 140
    img = pk.canvas(w, h)
    top = 30 + pk.ridge1d(w, rng, 5, 3) * 26
    shaft = np.zeros((h, w), F)
    shaft[:, 12:52] = 1
    shaft *= pk.heightline_mask(w, h, top)
    base = m_(w, h, lambda d, s: (d.rectangle([4 * s, 124 * s, 60 * s, 140 * s], fill=255), d.rectangle([8 * s, 116 * s, 56 * s, 126 * s], fill=255)))
    fl = tex(w, h, rng, cb.STONE, 0.3, aspect=0.3)
    xx = np.arange(w, dtype=F)[None, :]
    flutes = (np.sin((xx - 12) / 40 * np.pi * 5) * 0.5 + 0.5) * 0.18
    fl = pk.shade(fl, np.broadcast_to(flutes - 0.09, (h, w)))
    lit(img, shaft, fl)
    lit(img, base, cb.masonry(w, h, rng, cb.STONE, (14, 8), 0.1))
    return img


def rubble(rng):
    w, h = 110, 50
    img = pk.canvas(w, h)
    blocks = sorted([(rng.uniform(8, w - 8), rng.uniform(16, 44), rng.uniform(9, 18), rng.uniform(-0.5, 0.5)) for _ in range(9)], key=lambda b: b[1])
    for (x, y, r, a) in blocks:
        y = max(y, h - r * 0.9 - 2)
        pts = [(x + np.cos(a + k * np.pi / 2) * r, y + np.sin(a + k * np.pi / 2) * r * 0.75) for k in range(4)]
        mk = pk.poly_mask(w, h, [pts], ss=3)
        lit(img, mk, tex(w, h, rng, pk.mixc(cb.STONE, cb.STONE_DARK, rng.uniform(0, 0.4)), 0.3), ao=0.2)
    return img


def cart(rng):
    """Abandoned handcart tipped on a broken wheel, a sack spilling out."""
    w, h = 140, 90
    img = pk.canvas(w, h)
    bed = pk.poly_mask(w, h, [[(10, 34), (120, 22), (124, 52), (14, 62)]], ss=3)
    handle = m_(w, h, lambda d, s: d.line([(118 * s, 30 * s), (139 * s, 10 * s)], fill=255, width=5 * s))
    planks = tex(w, h, rng, WOOD, 0.35, aspect=0.15)
    xx = np.arange(w, dtype=F)[None, :]
    planks = pk.shade(planks, np.broadcast_to(-(np.abs((xx % 22) - 11) > 10.2).astype(F) * 0.4, (h, w)))
    lit(img, np.clip(bed + handle, 0, 1), planks)
    sack = m_(w, h, lambda d, s: d.ellipse([22 * s, 18 * s, 58 * s, 42 * s], fill=255))
    lit(img, sack, tex(w, h, rng, rgb("c8b18a"), 0.3), ao=0.1)
    wheel = m_(w, h, lambda d, s: (d.ellipse([70 * s, 46 * s, 112 * s, 88 * s], outline=255, width=6 * s),
                                   [d.line([(91 * s, 67 * s), ((91 + 19 * np.cos(k)) * s, (67 + 19 * np.sin(k)) * s)], fill=255, width=3 * s) for k in np.linspace(0, 5.5, 6)]))
    gap = m_(w, h, lambda d, s: d.pieslice([66 * s, 42 * s, 116 * s, 92 * s], 300, 350, fill=255))
    lit(img, np.clip(wheel - gap, 0, 1), tex(w, h, rng, WOOD_DARK, 0.3))
    return img


def crates(rng):
    w, h = 100, 96
    img = pk.canvas(w, h)
    for (x0, y0, s_) in [(4, 48, 46), (50, 56, 40), (22, 6, 42)]:
        mk = m_(w, h, lambda d, s, x0=x0, y0=y0, s_=s_: d.rectangle([x0 * s, y0 * s, (x0 + s_) * s, (y0 + s_) * s], fill=255))
        wood = tex(w, h, rng, pk.mixc(WOOD, WOOD_DARK, rng.uniform(0, 0.3)), 0.3, aspect=0.2)
        lit(img, mk, wood, ao=0.2)
        braces = m_(w, h, lambda d, s, x0=x0, y0=y0, s_=s_: (d.line([(x0 * s, y0 * s), ((x0 + s_) * s, (y0 + s_) * s)], fill=255, width=3 * s),
                                                              d.rectangle([x0 * s, y0 * s, (x0 + s_) * s, (y0 + s_) * s], outline=255, width=3 * s)))
        pk.over(img, WOOD_DARK[:3], braces * mk * 0.85)
    return img


def bell(rng):
    """The tower's great bronze bell, fallen and cracked, half sunk in the ground."""
    w, h = 130, 110
    img = pk.canvas(w, h)
    body = pk.poly_mask(w, h, [[(18, 104), (28, 70), (34, 34), (50, 14), (80, 14), (96, 34), (102, 70), (112, 104)]], ss=3)
    lip = m_(w, h, lambda d, s: d.ellipse([10 * s, 94 * s, 120 * s, 110 * s], fill=255))
    m = np.clip(body + lip, 0, 1)
    col = tex(w, h, rng, BRONZE, 0.35)
    xx = np.arange(w, dtype=F)[None, :]
    col = pk.shade(col, np.broadcast_to(np.clip((xx - 40) / 70, -0.5, 1) * 0.25 - 0.1, (h, w)))
    lit(img, m, col, rim_amt=0.7)
    verd = (pk.fbm(w, h, 6, rng, 4, wrap_x=False) > 0.58).astype(F) * m
    pk.over(img, cb.COPPER, pk.blur(verd, 1.0) * 0.7)
    bands = m_(w, h, lambda d, s: (d.line([(30 * s, 64 * s), (100 * s, 64 * s)], fill=255, width=3 * s), d.line([(22 * s, 88 * s), (108 * s, 88 * s)], fill=255, width=3 * s)))
    pk.over(img, BRONZE_DARK, bands * m * 0.8)
    crack = m_(w, h, lambda d, s: d.line([(70 * s, 14 * s), (62 * s, 40 * s), (74 * s, 60 * s), (66 * s, 98 * s)], fill=255, width=2 * s))
    pk.over(img, OUTLINE, crack * m)
    return img


def banner(rng):
    w, h = 60, 170
    img = pk.canvas(w, h)
    pole = m_(w, h, lambda d, s: (d.rectangle([8 * s, 6 * s, 13 * s, 170 * s], fill=255), d.rectangle([8 * s, 14 * s, 56 * s, 18 * s], fill=255)))
    lit(img, pole, tex(w, h, rng, IRON, 0.3))
    edge = 100 + pk.ridge1d(w, rng, 6, 3) * 40
    cloth = np.zeros((h, w), F)
    cloth[18:, 14:54] = 1
    cloth *= 1 - pk.heightline_mask(w, h, edge)
    holes = (pk.fbm(w, h, 7, rng, 3, wrap_x=False) > 0.7).astype(F)
    cloth *= 1 - holes
    c = tex(w, h, rng, CLOTH, 0.4, aspect=0.4)
    yy = np.arange(h, dtype=F)[:, None]
    c = pk.shade(c, np.broadcast_to(np.sin(np.arange(w, dtype=F)[None, :] / 6) * 0.15, (h, w)))
    lit(img, cloth, c, rim_amt=0.4)
    sigil = m_(w, h, lambda d, s: d.ellipse([22 * s, 40 * s, 46 * s, 64 * s], outline=255, width=3 * s))
    pk.over(img, cb.STONE_LIGHT, sigil * cloth * 0.85)
    return img


def bush(rng):
    """Low shrub: lit leaf clumps on a dome (same clump shading as the tree painter)."""
    w, h = 110, 64
    img = pk.canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    leafn = pk.fbm(w, h, 10, rng, 3, wrap_x=False)
    cl = []
    for _ in range(26):
        x = rng.uniform(14, w - 14)
        top = h - 8 - np.sqrt(max(0.0, 1 - ((x - w / 2) / (w / 2)) ** 2)) * (h - 22)
        cl.append((x, rng.uniform(top, h - 10), rng.uniform(8, 15)))
    cl.sort(key=lambda c: c[1] - c[0] * 0.2)
    for (x, y, r) in cl:
        d = np.sqrt((xx - x) ** 2 + (yy - y) ** 2)
        m = np.clip((r * (0.8 + leafn * 0.45) - d), 0, 1)
        lt = np.clip(((xx - x) * 0.6 - (yy - y) * 0.8) / r * 0.5 + 0.5, 0, 1) * (0.75 + leafn * 0.4)
        col = pk.mixc(cb.GRASS_DARK[:3], cb.GRASS[:3], lt[..., None] * 1.1)
        col = pk.fade_to(col, cb.GRASS_LIGHT, np.clip(lt - 0.72, 0, 1) * 2.5)
        pk.over(img, col, m)
    return img


def gear(rng):
    """Half a brass gear from the city's dead machinery, sunk at an angle."""
    w, h = 110, 70
    img = pk.canvas(w, h)
    cx, cy, r = 55, 70, 50
    pts = []
    for k in range(48):
        a = np.pi + k / 47 * np.pi
        rr = r if (k // 3) % 2 == 0 else r - 8
        pts.append((cx + np.cos(a) * rr, cy + np.sin(a) * rr))
    g = pk.poly_mask(w, h, [pts + [(cx + r, cy)]], ss=3)
    hole = m_(w, h, lambda d, s: (d.ellipse([(cx - 14) * s, (cy - 14) * s, (cx + 14) * s, (cy + 14) * s], fill=255),
                                  [d.ellipse([(cx + np.cos(a) * 28 - 7) * s, (cy + np.sin(a) * 28 - 7) * s, (cx + np.cos(a) * 28 + 7) * s, (cy + np.sin(a) * 28 + 7) * s], fill=255)
                                   for a in (np.pi * 1.25, np.pi * 1.5, np.pi * 1.75)]))
    lit(img, np.clip(g - hole, 0, 1), tex(w, h, rng, BRONZE_DARK, 0.4), rim_amt=0.6)
    return img


def gate_arch(rng):
    """The First Gate: a vast broken arch behind the Sentinel arena (background, z -2)."""
    w, h = 560, 420
    img = pk.canvas(w, h)
    outer = m_(w, h, lambda d, s: (d.rectangle([40 * s, 150 * s, 130 * s, 420 * s], fill=255), d.rectangle([430 * s, 190 * s, 520 * s, 420 * s], fill=255),
                                   d.pieslice([40 * s, 20 * s, 520 * s, 300 * s], 180, 300, fill=255)))
    inner = m_(w, h, lambda d, s: (d.pieslice([130 * s, 80 * s, 430 * s, 260 * s], 180, 360, fill=255), d.rectangle([130 * s, 168 * s, 430 * s, 420 * s], fill=255)))
    brk = 120 + pk.ridge1d(w, rng, 6, 4) * 90
    keep = 1 - pk.heightline_mask(w, h, brk) * (np.arange(w)[None, :] > 300)
    arch = np.clip(outer - inner, 0, 1)
    right = np.zeros((h, w), F)
    right[:, 300:] = 1
    arch = arch * (1 - right) + arch * right * (1 - keep)  # the right half of the span has fallen
    arch = np.clip(arch + m_(w, h, lambda d, s: (d.rectangle([40 * s, 150 * s, 130 * s, 420 * s], fill=255), d.rectangle([430 * s, 190 * s, 520 * s, 420 * s], fill=255))), 0, 1)
    stone = cb.masonry(w, h, rng, pk.mixc(cb.STONE, cb.SHADOW, 0.25), (22, 12), 0.12)
    lit(img, arch, stone, rim_amt=0.5, ao=0.5)
    key = m_(w, h, lambda d, s: d.polygon([(262 * s, 20 * s), (298 * s, 20 * s), (292 * s, 84 * s), (268 * s, 84 * s)], fill=255))
    lit(img, key, cb.masonry(w, h, rng, cb.STONE_LIGHT, (12, 10), 0.1))
    ring = m_(w, h, lambda d, s: d.ellipse([266 * s, 34 * s, 294 * s, 62 * s], outline=255, width=3 * s))
    pk.over(img, BRONZE, ring * 0.9)
    ivy = (pk.fbm(w, h, 44, rng, 3, wrap_x=False) > 0.64).astype(F) * arch
    pk.over(img, rgb("5d8a4a"), pk.blur(ivy, 1.0) * 0.8)
    img[..., :3] = pk.fade_to(img[..., :3], cb.HAZE, 0.22)  # it sits further back than the playfield
    return img


def feather(img, rng):
    """Ragged, soft left/right ends so a foreground piece never reads as a box."""
    h, w = img.shape[:2]
    xx = np.arange(w, dtype=F)[None, :]
    edge = np.minimum(xx, w - 1 - xx) / (w * 0.22) + (pk.fbm(w, h, 6, rng, 3, wrap_x=False) - 0.5) * 0.8
    img[..., 3] *= np.clip(edge, 0, 1)
    img[..., 3] *= np.clip((h - 1 - np.arange(h, dtype=F)[:, None]) / (h * 0.2), 0, 1)  # soft bottom too
    return img


def fg_foliage(rng):
    """Foreground silhouette: dark leaves and grass blades, lit only at the tips."""
    w, h = 420, 220
    img = pk.canvas(w, h)
    yy, xx = np.mgrid[0:h, 0:w].astype(F)
    leafn = pk.fbm(w, h, 60, rng, 2, wrap_x=False)  # fine noise breaks the clump outlines into leaves
    for _ in range(60):  # low leafy mass: clumps rising from the bottom, lit only on their upper-right rims
        x, r = rng.uniform(0, w), rng.uniform(18, 42)
        y = h - rng.uniform(0.25, 0.75) * h * (1 - abs(x / w - 0.5))
        d = np.sqrt((xx - x) ** 2 + (yy - y) ** 2)
        m = np.clip(r * (0.75 + leafn * 0.5) - d, 0, 1)
        lt = np.clip(((xx - x) * 0.55 - (yy - y) * 0.85) / r - 0.55, 0, 1) * 2
        pk.over(img, pk.mixc(rgb("1d1a28")[:3], rgb("4c5a48")[:3], lt[..., None]), m)
    blades = m_(w, h, lambda d, s: [d.polygon([((x - 3) * s, h * s), ((x + rng.normal(0, 18)) * s, (h - rng.uniform(60, 190)) * s), ((x + 3) * s, h * s)], fill=255)
                                    for x in rng.uniform(0, w, 70)])
    pk.over(img, rgb("1c1a26"), blades)
    lowfill = np.clip((np.arange(h, dtype=F) - h * 0.55) / (h * 0.3), 0, 1)[:, None] * np.ones((1, w), F)
    pk.over(img, rgb("1c1a26"), lowfill)
    img[..., :3] = pk.fade_to(img[..., :3], rgb("1c1a26"), 0.45)  # silhouette: only a hint of the leaf light
    return feather(img, rng)


def fg_rubble(rng):
    w, h = 300, 140
    img = pk.canvas(w, h)
    top = 30 + pk.ridge1d(w, rng, 5, 4) * 60
    mk = pk.heightline_mask(w, h, top)
    pk.over(img, rgb("1e1a26"), mk)
    pk.over(img, rgb("4a3e48"), pk.edge_light(mk, -1, 1, 2) * 0.6)
    return feather(img, rng)


PROPS = dict(lamp=lamp, statue=statue, pillar=pillar, rubble=rubble, cart=cart, crates=crates, bell=bell, banner=banner,
             bush=bush, gear=gear, gate_arch=gate_arch, fg_foliage=fg_foliage, fg_rubble=fg_rubble)
TILES = {k: None for k in PROPS}  # filled with (w, h) in tiles after painting


# ---------------------------------------------------------------- auto-dresser
FIXED = [  # (prop, tile x, flip, z): story spots placed by hand
    ("statue", 85, False, -1), ("bell", 133, True, -1), ("cart", 62, False, -1), ("banner", 214, False, -1),
    ("banner", 241, True, -1), ("gate_arch", 228, False, -3), ("pillar", 220, False, -1), ("pillar", 237, True, -1),
    ("rubble", 231, False, -1), ("gear", 108, False, -1), ("crates", 141, False, -1),
]
SCATTER = ["rubble", "bush", "bush", "pillar", "crates", "gear", "rubble", "bush"]
BUSY = set("PTlaAnKEC[]$H*oBsu%~^tU")  # marker cells props keep clear of


def surface_y(rows, x):
    """Topmost walkable surface in column x (solid with air above), or None."""
    for y in range(1, len(rows)):
        if rows[y][x] == "#" and rows[y - 1][x] not in "#B=":
            return y
    return None


def dress(rows, rng, sizes):
    T = 32
    out = []
    taken = []
    th, tw = len(rows), len(rows[0])
    busy = [(x, y) for y in range(th) for x in range(tw) if rows[y][x] in BUSY]

    def free(x0, x1, y, margin=1):
        if any(a < x1 + margin and x0 - margin < b for a, b in taken):
            return False
        return not any(x0 - 1 <= bx <= x1 + 1 and y - 4 <= by <= y for bx, by in busy if rows[by][bx] not in "l")

    def flat(x0, x1, y):
        return all(0 <= x < tw and rows[y][x] == "#" and rows[y - 1][x] not in "#B=" for x in range(x0, x1 + 1))

    def add(name, x, y, flip, z, p=1.0):
        out.append({"n": name, "x": x, "y": y, "z": z, "f": flip, "p": p})

    for name, tx, flip, z in FIXED:
        y = surface_y(rows, tx)
        wt = sizes[name][0]
        add(name, (tx + 0.5) * T, y * T + (6 if name != "gate_arch" else 2), flip, z)
        if z == -1:
            taken.append((int(tx - wt / 2), int(tx + wt / 2)))
    # scatter along every flat surface
    x = 2
    while x < tw - 4:
        y = surface_y(rows, x)
        name = SCATTER[rng.integers(len(SCATTER))]
        wt = max(1, int(np.ceil(sizes[name][0])))
        if y is not None and flat(x, x + wt - 1, y) and free(x, x + wt - 1, y) and rng.random() < 0.55:
            add(name, (x + wt / 2) * T, y * T + 6, bool(rng.random() < 0.5), -1)
            taken.append((x, x + wt - 1))
            x += wt + int(rng.integers(2, 6))
        else:
            x += 1
    # foreground silhouettes: below the floor line so they frame the bottom of the screen
    x = 4
    while x < tw - 6:
        y = surface_y(rows, x)
        # only over deep rock under a walkable floor; on an exposed cliff face it read as a dark box
        deep = y is not None and all(rows[yy][xx] == "#" for yy in range(y, min(th, y + 9)) for xx in range(max(0, x - 5), min(tw, x + 6)))
        if deep and flat(x - 4, x + 4, y) and rng.random() < 0.5:
            add("fg_foliage" if rng.random() < 0.6 else "fg_rubble", x * T, (y + 6.2) * T, bool(rng.random() < 0.5), 40, 1.25)
        x += int(rng.integers(14, 24))
    return out


def main():
    import build_maps
    os.makedirs(OUT, exist_ok=True)
    sizes = {}
    for i, (name, fn) in enumerate(PROPS.items()):
        img = cb.painterly(fn(np.random.default_rng(100 + i)), 7 + i, 0.03)
        pk.save(img, os.path.join(OUT, name + ".png"))
        sizes[name] = (img.shape[1] / PX, img.shape[0] / PX)
    rows = dict(build_maps.REGIONS)["city"]()[0].rows()
    props = dress(rows, np.random.default_rng(5), sizes)
    json.dump({"px": PX, "props": props}, open(os.path.join(OUT, "props.json"), "w"))
    print(f"[city] {len(sizes)} props painted, {len(props)} placed")


if __name__ == "__main__":
    main()
