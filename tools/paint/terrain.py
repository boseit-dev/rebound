"""Paints a region's static terrain (solid ground and one-way ledges) into 16x16-tile chunks.

    python3 tools/paint/terrain.py city

Reads the map straight from tools/build_maps.py, so run this after changing a layout.
Output: assets/art/<region>/terrain/t_<cx>_<cy>.png (48 px per tile) + terrain.json listing
painted chunks and "deep" chunks (solid rock with no visible edge, drawn as a flat fill in game).
Dynamic tiles (cracked walls, crumbles, gates, pads' tops, ricochet blocks, spikes, lava) stay code-drawn.
"""
import json
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))
import pk  # noqa: E402
from pk import rgb, F  # noqa: E402

PX = 48           # pixels per tile
CH = 16           # tiles per chunk
M = 3             # margin tiles around a chunk so edges, shadows and distances match neighbours
SOLID_CH = set("#B")
LEDGE_CH = set("=")

STYLE = {
    "city": dict(grass=rgb("8fbf5e"), grass_dark=rgb("4d7a45"), grass_light=rgb("d4ec98"), soil=rgb("6e5446"),
                 stone=rgb("cdb898"), stone_dark=rgb("7c6a5e"), deep=rgb("3b3142"), rim=rgb("ffe7bf"),
                 outline=rgb("2c2333"), moss=rgb("6f9a52"), root=rgb("4a3a3c"), ledge=rgb("d9c6a4"),
                 rock=rgb("a58f84"), rock_dark=rgb("6c5868")),
    # foundry: riveted iron plate over dark rock; "grass" is the steel deck edge, "moss" is rust
    "depths": dict(iron=True, grass=rgb("8a7f86"), grass_dark=rgb("4f464e"), grass_light=rgb("ffc58a"), soil=rgb("2e2427"),
                   stone=rgb("6a5c62"), stone_dark=rgb("362c33"), deep=rgb("1a1316"), rim=rgb("ff9a52"),
                   outline=rgb("0e0a0c"), moss=rgb("9a4a24"), root=rgb("2a2226"), ledge=rgb("7a6e72"),
                   rock=rgb("4e3e3e"), rock_dark=rgb("2a1f22")),
    # moonlit forest: mossy blue-grey stone, teal grass with glowing violet flowers
    "wilds": dict(grass=rgb("3f8a62"), grass_dark=rgb("1f4a3c"), grass_light=rgb("9ff0c0"), soil=rgb("2c3434"),
                  stone=rgb("7f9690"), stone_dark=rgb("3a4a4c"), deep=rgb("121c22"), rim=rgb("c8f0ff"),
                  outline=rgb("0a1216"), moss=rgb("2f6a52"), root=rgb("1f2a2c"), ledge=rgb("6f7f78"),
                  rock=rgb("566761"), rock_dark=rgb("2a3638"), flower=rgb("c79bff")),
    # crystal core: violet stone, a crystalline lilac cap instead of grass, no blades
    "core": dict(bare=True, grass=rgb("8f7cf0"), grass_dark=rgb("4a3c9a"), grass_light=rgb("f0d8ff"), soil=rgb("2a2048"),
                 stone=rgb("6a62a8"), stone_dark=rgb("2c2650"), deep=rgb("140f26"), rim=rgb("ff9af0"),
                 outline=rgb("0c0818"), moss=rgb("b05ad0"), root=rgb("2a1f48"), ledge=rgb("8a80c8"),
                 rock=rgb("4a4570"), rock_dark=rgb("221c40")),
}


# ---------------------------------------------------------------- world-space noise (seamless across chunks)
def _hash(ix, iy, seed):
    h = (ix * 374761393 + iy * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def wnoise(X, Y, period, seed):
    gx, gy = X / period, Y / period
    ix, iy = np.floor(gx).astype(np.int64), np.floor(gy).astype(np.int64)
    fx, fy = gx - ix, gy - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = _hash(ix, iy, seed), _hash(ix + 1, iy, seed)
    c, d = _hash(ix, iy + 1, seed), _hash(ix + 1, iy + 1, seed)
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


def wfbm(X, Y, period, seed, octaves=4):
    out, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        out = out + wnoise(X, Y, period / (2 ** o), seed + o * 17) * amp
        tot += amp
        amp *= 0.5
    return (out / tot).astype(F)


# ---------------------------------------------------------------- painting one chunk
def _tiles(rows, cx, cy):
    th, tw = len(rows), len(rows[0])
    x0t, y0t = cx * CH - M, cy * CH - M
    nt = CH + 2 * M
    tiles = np.zeros((nt, nt), F)
    ledge = np.zeros((nt, nt), F)
    for j in range(nt):
        for i in range(nt):
            x, y = x0t + i, y0t + j
            if x < 0 or x >= tw:
                c = "#" if y >= 0 and rows[min(y, th - 1)][max(0, min(tw - 1, x))] in SOLID_CH else "."
            elif y < 0:
                c = "."
            elif y >= th:
                c = rows[th - 1][x]
            else:
                c = rows[y][x]
            tiles[j, i] = 1.0 if c in SOLID_CH else 0.0
            ledge[j, i] = 1.0 if c in LEDGE_CH else 0.0
    return tiles, ledge


def is_deep(rows, cx, cy):
    tiles, ledge = _tiles(rows, cx, cy)
    # the whole margin must be rock, so painted neighbours have room to fade into the flat fill
    return tiles.min() > 0 and not ledge[M:M + CH, M:M + CH].any()


def paint_chunk(rows, cx, cy, st, seed, deep_nb=None):
    """deep_nb: 3x3 bools, True where the neighbouring chunk is drawn as a flat deep fill."""
    tiles, ledge = _tiles(rows, cx, cy)
    x0t, y0t = cx * CH - M, cy * CH - M
    nt = CH + 2 * M
    n = nt * PX
    big = np.kron(tiles, np.ones((PX, PX), F))
    Y, X = np.mgrid[0:n, 0:n].astype(F)
    X += x0t * PX
    Y += y0t * PX
    # top surfaces stay crisp and flat; sides and undersides get an organic, eroded edge
    air_above_t = np.zeros_like(tiles)
    air_above_t[1:] = (tiles[1:] > 0) & (tiles[:-1] == 0)
    flat = ndimage.gaussian_filter(np.kron(air_above_t, np.ones((PX, PX), F)), 6)
    soft = ndimage.gaussian_filter(big, 8.0)
    wob = (wfbm(X, Y, 34, seed, 3) - 0.5) * 0.9
    field = soft + wob * (1 - np.clip(flat * 2.5, 0, 1))
    mask = np.clip((field - 0.5) * 3.0 + 0.5, 0, 1)
    mask = np.where(big > 0, np.maximum(mask, np.clip(flat * 4, 0, 1) * big), mask)
    solid = mask > 0.5
    # no air in the window: scipy's edt then returns bogus small values, which painted a pale band
    dist = ndimage.distance_transform_edt(solid).astype(F) if (~solid).any() else np.full((n, n), 1000.0, F)
    # depth below the nearest air straight above (for grass/soil bands)
    up = np.zeros((n, n), F)
    run = np.where(solid[0], 1000.0, 0.0).astype(F)  # solid at the window top: air is at least a margin above
    for r in range(n):
        run = np.where(solid[r], run + 1, 0)
        up[r] = run
    grain = wfbm(X, Y, 90, seed + 3, 4)
    fine = wfbm(X, Y, 14, seed + 5, 3)
    img = pk.canvas(n, n)
    # ancient masonry foundations (world-aligned)
    iron = st.get("iron", False)
    bw, bh = (96.0, 48.0) if iron else (44.0, 22.0)
    row = np.floor(Y / bh)
    off = (row % 2) * bw * 0.5 + (np.floor(row / 2) % 3) * 9
    col = np.floor((X + off) / bw)
    tone = (np.sin(row * 12.9898 + col * 78.233) * 43758.5453) % 1.0
    lx, ly = (X + off) % bw, Y % bh
    edge_d = np.minimum(np.minimum(lx, bw - lx), np.minimum(ly, bh - ly))
    mortar = np.clip(1.6 - edge_d, 0, 1)
    bevel = np.clip((ly - 2) / 6, 0, 1) * np.clip((bh - ly) / 3, 0, 1)
    mas = pk.mixc(st["stone_dark"][:3], st["stone"][:3], (0.6 + (tone - 0.5) * 0.6 + (grain - 0.5) * 0.4)[..., None])
    mas = pk.shade(mas, (fine - 0.5) * 0.3 - mortar * 0.5 - (1 - bevel) * 0.14)
    if iron:  # rivets in each plate corner, and rust bleeding down from the seams
        rv = np.minimum(np.abs(lx - 7), np.abs(bw - 7 - lx)), np.minimum(np.abs(ly - 7), np.abs(bh - 7 - ly))
        rivet = np.clip(2.6 - np.sqrt(rv[0] ** 2 + rv[1] ** 2), 0, 1)
        mas = pk.fade_to(mas, rgb("a89aa0"), rivet[..., None] * 0.8)
        streak = np.clip((wfbm(X * 4.0, Y * 0.25, 60, seed + 61, 2) - 0.55) * 4, 0, 1) * np.clip(1 - ly / bh, 0, 1)
        mas = pk.fade_to(mas, st["moss"], streak[..., None] * 0.55)
    strata = np.sin(Y * 0.045 + wfbm(X, Y, 160, seed + 31, 3) * 9.0) * 0.5 + 0.5
    rock = pk.mixc(st["rock_dark"][:3], st["rock"][:3], (strata * 0.45 + grain * 0.55)[..., None])
    rock = pk.shade(rock, (fine - 0.5) * 0.45)
    ruin = np.clip((wfbm(X, Y, 220, seed + 41, 3) - 0.47) * 7, 0, 1) * np.clip(1 - (dist - 20) / 80, 0, 1)
    if iron:  # plating covers most of the rim; bare rock shows through in patches
        ruin = np.clip((wfbm(X, Y, 220, seed + 41, 3) - 0.3) * 7, 0, 1) * np.clip(1 - (dist - 30) / 90, 0, 1)
    stone = pk.mixc(rock, mas, ruin[..., None])
    crack = np.clip(1 - np.abs(wfbm(X, Y, 70, seed + 9, 2) - 0.5) * 90, 0, 1) * (wfbm(X, Y, 160, seed + 11, 2) > 0.68)
    stone = pk.shade(stone, -crack * 0.3)
    mossy = np.clip((wfbm(X, Y, 50, seed + 13, 3) - 0.52) * 6, 0, 1) * np.clip(1 - dist / 70, 0, 1)
    stone = pk.fade_to(stone, st["moss"], np.clip(mossy * (mortar * 0.8 + 0.35), 0, 1) * 0.8)
    # depth: a smooth fade into dark rock so only the lit rim of the world carries detail
    deep_t = ndimage.gaussian_filter(np.clip((np.minimum(dist, up + 10) - 36) / 170, 0, 1), 18)
    full = ndimage.gaussian_filter(np.clip((np.minimum(dist, up + 10) - 120) / 130, 0, 1), 16)
    # fade into neighbouring flat deep chunks so their shared edge has no seam
    if deep_nb is not None and deep_nb.any():
        dm = np.zeros((n, n), bool)
        a, b = M * PX, (M + CH) * PX
        spans = [(0, a), (a, b), (b, n)]
        for j in range(3):
            for i in range(3):
                if deep_nb[j, i] and (i, j) != (1, 1):
                    dm[spans[j][0]:spans[j][1], spans[i][0]:spans[i][1]] = True
        full = np.maximum(full, np.clip(1 - ndimage.distance_transform_edt(~dm).astype(F) / 140, 0, 1) ** 1.5)
    stone = pk.fade_to(stone, st["deep"], np.maximum(np.clip(deep_t * 0.95, 0, 0.82), full)[..., None])  # reaches the flat deep fill exactly
    # soil band and grass cap under every top surface
    soil_t = np.clip(1 - (up - 10) / 26, 0, 1) * (up > 0)
    soil = pk.shade(np.broadcast_to(st["soil"][:3], (n, n, 3)).copy(), (fine - 0.5) * 0.5)
    base = pk.fade_to(stone, soil, soil_t * 0.85)
    gth = 12 + wfbm(X, Y, 26, seed + 21, 2) * 10
    g_t = np.clip((gth - up) / 2.0, 0, 1) * (up > 0)
    gcol = pk.mixc(st["grass_dark"][:3], st["grass"][:3], np.clip(1 - up / gth, 0, 1)[..., None])
    gcol = pk.shade(gcol, (fine - 0.5) * 0.3)
    base = pk.fade_to(base, gcol, g_t)
    img[..., :3] = base
    img[..., 3] = mask
    # light: sun from the upper right; rim on right/top faces, cool shade on left faces and undersides
    hgt = ndimage.gaussian_filter(mask, 3.0)
    gy, gx = np.gradient(hgt)
    lam = np.clip((-gx * 0.6 + gy * 0.8) * -14, -1, 1)
    edge = np.clip(1 - dist / 9, 0, 1) * mask
    img[..., :3] = pk.fade_to(img[..., :3], st["rim"], np.clip(lam * 1.6, 0, 1)[..., None] * edge[..., None] * 0.85)
    img[..., :3] = pk.fade_to(img[..., :3], st["deep"], np.clip(-lam, 0, 1)[..., None] * edge[..., None] * 0.45)
    top_lit = np.clip(1 - up / 3.0, 0, 1) * (up > 0)
    img[..., :3] = pk.fade_to(img[..., :3], st["grass_light"], top_lit[..., None] * 0.8)
    # thin dark outline keeps the play surface readable against bright skies
    outline = np.clip(mask - ndimage.grey_erosion(mask, size=(3, 3)), 0, 1) * (up > 3)
    img[..., :3] = pk.fade_to(img[..., :3], st["outline"], outline[..., None] * 0.75)
    # moss and ivy draping down side faces from the top corners
    side_air = ndimage.gaussian_filter(np.abs(np.gradient(mask, axis=1)), 2) * mask
    drape = np.clip(1 - up / (40 + wfbm(X, Y, 18, seed + 51, 2) * 70), 0, 1) * np.clip(side_air * 8, 0, 1)
    img[..., :3] = pk.fade_to(img[..., :3], pk.mixc(st["grass_dark"][:3], st["moss"][:3], fine[..., None]), drape[..., None] * 0.9)

    # overhanging grass blades and hanging roots, drawn outside the solid mask
    rng = np.random.default_rng(seed + cx * 1000 + cy)
    tops = np.argwhere((air_above_t > 0))
    blades = Image.new("L", (n * 2, n * 2), 0)
    roots = Image.new("L", (n * 2, n * 2), 0)
    db, dr = ImageDraw.Draw(blades), ImageDraw.Draw(roots)
    for (j, i) in tops:
        ytop = j * PX
        for k in range(0 if st.get("iron") or st.get("bare") else 24):
            bx = i * PX + rng.uniform(0, PX)
            ln = rng.uniform(5, 16) * (1.4 if rng.random() < 0.15 else 1)
            lean = rng.uniform(-4, 4)
            db.line([(bx * 2, (ytop + 3) * 2), ((bx + lean) * 2, (ytop - ln) * 2)], fill=255, width=3)
        if not (st.get("iron") or st.get("bare")) and rng.random() < 0.18:  # a small flower
            fx = i * PX + rng.uniform(6, PX - 6)
            db.ellipse([(fx - 2.5) * 2, (ytop - 9) * 2, (fx + 2.5) * 2, (ytop - 4) * 2], fill=128)
    below_air = np.zeros_like(tiles)
    below_air[:-1] = (tiles[:-1] > 0) & (tiles[1:] == 0)
    for (j, i) in np.argwhere(below_air > 0):
        ybot = (j + 1) * PX
        for k in range(int(rng.integers(0, 2)) if st.get("iron") or st.get("bare") else int(rng.integers(1, 4))):
            rx = i * PX + rng.uniform(4, PX - 4)
            ln = rng.uniform(10, 46)
            pts = [((rx + np.sin(q * 0.8 + rx) * 3) * 2, (ybot - 4 + ln * q / 8) * 2) for q in range(9)]
            dr.line(pts, fill=255, width=3)
    bm = np.asarray(blades.resize((n, n), Image.LANCZOS), dtype=F) / 255.0
    rm = np.asarray(roots.resize((n, n), Image.LANCZOS), dtype=F) / 255.0
    flower = np.clip((bm - 0.35) * 4, 0, 1) * (bm < 0.6)
    pk.over(img, st["root"], rm * 0.85 * (1 - mask))
    bcol = pk.mixc(st["grass"][:3], st["grass_light"][:3], np.clip(fine, 0, 1)[..., None])
    pk.over(img, bcol, np.clip(bm * 1.4, 0, 1) * (1 - mask * 0.0))
    pk.over(img, st.get("flower", rgb("f6d6e8")), flower * (1.0 if "flower" in st else 0.0))

    # one-way ledges: carved stone slabs with corbels underneath
    if ledge.any():
        lm_t = np.kron(ledge, np.ones((PX, PX), F))
        Yl = (Y - y0t * PX) % PX
        slab = lm_t * (Yl < 13)
        corbel = np.zeros_like(slab)
        for (j, i) in np.argwhere(ledge > 0):
            left = i == 0 or ledge[j, i - 1] == 0
            right = i == nt - 1 or ledge[j, i + 1] == 0
            if left or right or (x0t + i) % 3 == 0:
                cxp = i * PX + PX / 2
                corbel[j * PX + 12: j * PX + 30, int(cxp - 6): int(cxp + 6)] = 1
        slab = ndimage.gaussian_filter(slab, 0.8)
        lcol = pk.shade(np.broadcast_to(st["ledge"][:3], (n, n, 3)).copy(), (fine - 0.5) * 0.4 - mortar * 0.3)
        pk.over(img, pk.fade_to(lcol, st["stone_dark"], 0.35), ndimage.gaussian_filter(corbel, 0.8))
        pk.over(img, lcol, slab)
        pk.over(img, st["rim"], np.clip(slab - ndimage.shift(slab, (2, 0), order=0), 0, 1) * 0.8)
        pk.over(img, st["outline"], np.clip(ndimage.shift(slab, (-1, 0), order=0) - slab, 0, 1) * 0.6)

    s0 = M * PX
    out = img[s0: s0 + CH * PX, s0: s0 + CH * PX]
    sub_tiles = tiles[M: M + CH, M: M + CH]
    kind = "deep" if tiles.min() > 0 and not ledge[M:M + CH, M:M + CH].any() else ("empty" if out[..., 3].max() < 0.01 else "paint")
    return out, kind


def main():
    import build_maps
    rid = sys.argv[1] if len(sys.argv) > 1 else "city"
    fn = dict(build_maps.REGIONS)[rid]
    m = fn()[0]
    rows = m.rows()
    st = STYLE[rid]
    outdir = os.path.join(HERE, "..", "..", "assets", "art", rid, "terrain")
    os.makedirs(outdir, exist_ok=True)
    for f in os.listdir(outdir):
        if f.startswith("t_") and f.endswith(".png"):
            os.remove(os.path.join(outdir, f))
    info = {"px": PX, "chunk": CH, "deep_color": "#%02x%02x%02x" % tuple(int(c * 255) for c in st["deep"][:3]), "paint": [], "deep": []}
    ncy, ncx = (m.h + CH - 1) // CH, (m.w + CH - 1) // CH
    deep = np.zeros((ncy + 2, ncx + 2), bool)
    for cy in range(ncy):
        for cx in range(ncx):
            deep[cy + 1, cx + 1] = is_deep(rows, cx, cy)
    for cy in range(ncy):
        for cx in range(ncx):
            img, kind = paint_chunk(rows, cx, cy, st, 7, deep[cy:cy + 3, cx:cx + 3])
            if kind == "paint":
                pk.save(img, os.path.join(outdir, f"t_{cx}_{cy}.png"))
                info["paint"].append([cx, cy])
            elif kind == "deep":
                info["deep"].append([cx, cy])
    json.dump(info, open(os.path.join(outdir, "terrain.json"), "w"))
    print(f"[{rid}] painted {len(info['paint'])} chunks, {len(info['deep'])} deep")


if __name__ == "__main__":
    main()
