"""Map-building DSL and reachability checker for REBOUND regions.

Maps are painted with rectangles and markers in Python, checked for reachability with
movement limits taken from the player controller, then written out as GDScript data.
"""
import json

SOLID = set("#BR|")        # blocks movement (cracked '%' counts as breakable/passable)
FLOOR = set("#BR|%=~")     # can be stood on
HAZ = set("^L")


class Map:
    def __init__(self, w, h, fill="."):
        self.w, self.h = w, h
        self.g = [[fill] * w for _ in range(h)]
        self.params = {}   # (x, y) -> dict

    def fill(self, x0, y0, x1, y1, ch="#"):
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                self.g[y][x] = ch

    def ground(self, x0, x1, top, ch="#"):
        self.fill(x0, top, x1, self.h - 1, ch)

    def clear(self, x0, y0, x1, y1):
        self.fill(x0, y0, x1, y1, ".")

    def put(self, x, y, ch, **params):
        self.g[y][x] = ch
        if params:
            self.params[(x, y)] = params

    def at(self, x, y):
        if x < 0 or x >= self.w:
            return "#"
        if y < 0 or y >= self.h:
            return "."
        return self.g[y][x]

    def rows(self):
        return ["".join(r) for r in self.g]

    def find(self, ch):
        return [(x, y) for y in range(self.h) for x in range(self.w) if self.g[y][x] == ch]

    def param_lists(self):
        out = {}
        for y in range(self.h):
            for x in range(self.w):
                ch = self.g[y][x]
                if (x, y) in self.params:
                    out.setdefault(ch, [])
        # every occurrence of a char that has any params gets an entry, in row-major order
        for ch in list(out.keys()):
            lst = []
            for y in range(self.h):
                for x in range(self.w):
                    if self.g[y][x] == ch:
                        lst.append(self.params.get((x, y), {}))
            out[ch] = lst
        return out


def solid(m, x, y):
    return m.at(x, y) in SOLID


def passable(m, x, y):
    return m.at(x, y) not in SOLID


def standable(m, x, y):
    c = m.at(x, y)
    if c in SOLID or c in HAZ or c == "~":
        return False
    if c == "G":
        return solid(m, x, y - 1)
    return m.at(x, y + 1) in FLOOR


def clear_path(m, a, b, apex_y):
    """Samples a two-leg path a -> (mid, apex) -> b for solid cells."""
    (ax, ay), (bx, by) = a, b
    mx = (ax + bx) / 2.0
    pts = []
    for leg in (((ax, ay), (mx, apex_y)), ((mx, apex_y), (bx, by))):
        (x0, y0), (x1, y1) = leg
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 3) + 1
        for i in range(n + 1):
            k = i / n
            pts.append((x0 + (x1 - x0) * k, y0 + (y1 - y0) * k))
    for (x, y) in pts:
        if solid(m, int(round(x)), int(round(y))):
            return False
    return True


def check(m, abilities, start=None, movers=()):
    """BFS over standable + wall-cling cells. Returns the reachable set."""
    rebound = "engine" in abilities
    bounce = "bounce" in abilities
    nodes = set()
    for y in range(m.h):
        for x in range(m.w):
            if standable(m, x, y):
                nodes.add((x, y))
            elif passable(m, x, y) and m.at(x, y) not in HAZ and (solid(m, x - 1, y) or solid(m, x + 1, y)) \
                    and (solid(m, x - 1, y) and solid(m, x - 1, y - 1) or solid(m, x + 1, y) and solid(m, x + 1, y - 1)):
                nodes.add((x, y))
    virt = set()
    for (mx, my, dx, dy, w) in movers:
        steps = max(abs(dx), abs(dy), 1)
        for k in range(steps + 1):
            for i in range(w):
                c = (mx + i + round(dx * k / steps), my - 1 + round(dy * k / steps))
                virt.add(c)
    nodes |= virt
    if start is None:
        start = m.find("P")[0]
    seen = {start}
    q = [start]
    while q:
        x, y = q.pop()
        cling = not standable(m, x, y) and (x, y) not in virt
        on_pad = m.at(x, y + 1) == "B"
        # gravity fields: stepping into a 'G' column makes you fall up to its ceiling
        for gx in (x - 1, x, x + 1):
            if m.at(gx, y) == "G":
                gy = y
                while m.at(gx, gy - 1) == "G":
                    gy -= 1
                if solid(m, gx, gy - 1) and (gx, gy) not in seen:
                    seen.add((gx, gy))
                    q.append((gx, gy))
        for (tx, ty) in _targets(nodes, x, y):
            if (tx, ty) in seen:
                continue
            up = y - ty
            dx = abs(tx - x)
            ok = False
            if up <= 0:
                lim = 5 + min(7, -up * 0.7)
            elif up <= 1:
                lim = 5
            elif up <= 3:
                lim = 4
            elif up <= 5 and (rebound or cling):
                lim = 3
            elif up <= 7 and (bounce or on_pad):
                lim = 4
            elif up <= 13 and bounce and on_pad:
                lim = 3
            else:
                continue
            lim += 3  # basic air dash
            if cling and up > 3 and (tx, ty) in nodes and tx == x and up <= 4:
                lim = 0
            if dx <= lim:
                apex = min(y, ty) - (1 if up >= 0 else 0)
                ok = clear_path(m, (x, y), (tx, ty), apex)
            if ok:
                seen.add((tx, ty))
                q.append((tx, ty))
    return seen


def _targets(nodes, x, y):
    for ty in range(y - 13, y + 16):
        for tx in range(x - 12, x + 13):
            if (tx, ty) in nodes:
                yield (tx, ty)


def report(name, m, reach, important="CA$HUEn!K"):
    bad = []
    for ch in important:
        for (x, y) in m.find(ch):
            near = any((x + dx, y + dy) in reach for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            if not near:
                bad.append((ch, x, y))
    print(f"[{name}] {m.w}x{m.h}, reachable cells {len(reach)}; unreachable markers: {bad if bad else 'none'}")
    return bad


def write_gd(path, rid, meta, m):
    rows = m.rows()
    params = m.param_lists()
    lines = [f"class_name Region{rid.capitalize()}", f"## Generated by tools/build_maps.py — edit the generator, not this file.", ""]
    lines.append("const DATA := {")
    for k, v in meta.items():
        lines.append(f"\t{json.dumps(k)}: {json.dumps(v)},")
    lines.append("\t\"params\": {")
    for ch, lst in params.items():
        lines.append(f"\t\t{json.dumps(ch)}: {json.dumps(lst)},")
    lines.append("\t},")
    lines.append("\t\"map\": [")
    for r in rows:
        lines.append(f"\t\t{json.dumps(r)},")
    lines.append("\t],")
    lines.append("}")
    open(path, "w").write("\n".join(lines) + "\n")


def preview(m, x0=0, x1=None):
    x1 = m.w if x1 is None else x1
    for r in m.rows():
        print(r[x0:x1])
