"""Paint kit: small numpy/PIL toolkit for REBOUND's offline painted art.

Everything works on float32 RGBA arrays in 0..1, shape (H, W, 4). Noise that must wrap
horizontally (parallax layers) is built tileable in x. All randomness is seeded.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

F = np.float32


def rgb(h, a=1.0):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)] + [a], F)


def mixc(a, b, t):
    return a + (b - a) * t


def canvas(w, h, color=None):
    c = np.zeros((h, w, 4), F)
    if color is not None:
        c[:] = color
    return c


# ---------------------------------------------------------------- noise
def value_noise(w, h, cells_x, cells_y, rng, wrap_x=True):
    """Smooth noise, tileable in x when wrap_x. Bicubic upsample of a random grid."""
    cx, cy = max(1, int(cells_x)), max(1, int(cells_y))
    g = rng.random((cy + 3, cx), dtype=np.float64)
    if wrap_x:
        g3 = np.concatenate([g, g, g], axis=1)
        im = Image.fromarray((g3 * 65535).astype(np.uint16).astype(np.int32), mode="I").convert("F")
        im = im.resize((w * 3, h + int(3 * h / cy)), Image.BICUBIC)
        a = np.asarray(im, dtype=F)[: h, w: 2 * w]
    else:
        im = Image.fromarray(g.astype(np.float32), mode="F").resize((w, h + int(3 * h / cy)), Image.BICUBIC)
        a = np.asarray(im, dtype=F)[:h]
    a = (a - a.min()) / (a.max() - a.min() + 1e-6)
    return a


def fbm(w, h, base_cells, rng, octaves=5, gain=0.5, wrap_x=True, aspect=1.0):
    out = np.zeros((h, w), F)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = base_cells * (2 ** o)
        out += value_noise(w, h, c, max(1, c * h / w * aspect), rng, wrap_x) * amp
        tot += amp
        amp *= gain
    return out / tot


def ridge1d(w, rng, base, octaves=6, gain=0.5, sharp=True):
    """1-D heightline in 0..1, wrapping. Ridged option gives eroded peaks."""
    x = np.zeros(w, F)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        n = base * (2 ** o)
        pts = rng.random(n)
        xp = np.linspace(0, n, w, endpoint=False)
        i0 = np.floor(xp).astype(int)
        f = xp - i0
        p0, p1, pm, p2 = pts[i0 % n], pts[(i0 + 1) % n], pts[(i0 - 1) % n], pts[(i0 + 2) % n]
        v = catmull(pm, p0, p1, p2, f)
        if sharp and o > 0:
            v = 1 - np.abs(v * 2 - 1)
        x += v.astype(F) * amp
        tot += amp
        amp *= gain
    x /= tot
    return (x - x.min()) / (x.max() - x.min() + 1e-6)


def catmull(p0, p1, p2, p3, t):
    return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3)


# ---------------------------------------------------------------- masks and shapes
def poly_mask(w, h, polys, ss=2, blur=0.0):
    """Antialiased mask from a list of polygons (lists of (x, y)). ss = supersampling."""
    im = Image.new("L", (w * ss, h * ss), 0)
    d = ImageDraw.Draw(im)
    for p in polys:
        if len(p) >= 3:
            d.polygon([(x * ss, y * ss) for x, y in p], fill=255)
    im = im.resize((w, h), Image.LANCZOS)
    if blur > 0:
        im = im.filter(ImageFilter.GaussianBlur(blur))
    return np.asarray(im, dtype=F) / 255.0


def draw_mask(w, h, fn, ss=2, blur=0.0):
    """fn(ImageDraw, ss) draws white shapes; returns an antialiased mask."""
    im = Image.new("L", (w * ss, h * ss), 0)
    fn(ImageDraw.Draw(im), ss)
    im = im.resize((w, h), Image.LANCZOS)
    if blur > 0:
        im = im.filter(ImageFilter.GaussianBlur(blur))
    return np.asarray(im, dtype=F) / 255.0


def heightline_mask(w, h, line_y):
    """Mask of everything below a per-column y (array of length w)."""
    ys = np.arange(h, dtype=F)[:, None]
    return np.clip(ys - line_y[None, :] + 0.5, 0, 1)


def blur(a, s):
    if s <= 0:
        return a
    if a.ndim == 2:
        return ndimage.gaussian_filter(a, s, mode=("nearest", "wrap"))
    return np.stack([ndimage.gaussian_filter(a[..., i], s, mode=("nearest", "wrap")) for i in range(a.shape[2])], -1)


def edge_light(mask, dx, dy, width):
    """How much each inside pixel is lit from direction (dx, dy): mask minus shifted mask, blurred."""
    sh = ndimage.shift(mask, (dy * width, dx * width), order=1, mode="nearest")
    rim = np.clip(mask - sh, 0, 1)
    return np.clip(blur(rim, width * 0.35) * 2.2, 0, 1) * mask


def inner_dist(mask):
    return ndimage.distance_transform_edt(mask > 0.5).astype(F)


# ---------------------------------------------------------------- compositing
def over(dst, color_rgb, alpha):
    """Paint a colour (rgb array or HxWx3) onto dst with alpha (HxW)."""
    a = np.clip(alpha, 0, 1)[..., None]
    c = color_rgb[..., :3] if np.ndim(color_rgb) == 3 else np.asarray(color_rgb, F)[:3]
    out_a = a + dst[..., 3:4] * (1 - a)
    dst[..., :3] = (c * a + dst[..., :3] * dst[..., 3:4] * (1 - a)) / np.maximum(out_a, 1e-6)
    dst[..., 3:4] = out_a
    return dst


def over_layer(dst, src):
    return over(dst, src[..., :3], src[..., 3])


def shade(base_rgb, light):
    """Multiply-ish shade: light in -1..1 darkens (cool) or lightens (warm)."""
    return np.clip(base_rgb * (1 + light[..., None] * 0.6), 0, 1)


def fade_to(img_rgb, color, t):
    img_rgb = img_rgb[..., :3]
    t = np.clip(t, 0, 1)[..., None] if np.ndim(t) == 2 else t
    c = np.asarray(color, F)
    c = c[..., :3] if c.ndim == 3 else c[:3]
    return img_rgb + (c - img_rgb) * t


def vgrad(h, w, stops):
    """Vertical gradient. stops: list of (t, rgb)."""
    ts = np.array([s[0] for s in stops], F)
    cols = np.array([s[1][:3] for s in stops], F)
    y = np.linspace(0, 1, h, dtype=F)
    out = np.stack([np.interp(y, ts, cols[:, i]) for i in range(3)], -1)
    return np.repeat(out[:, None, :], w, axis=1)


def save(img, path, scale=1.0):
    a = np.clip(img, 0, 1)
    im = Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA")
    if scale != 1.0:
        im = im.resize((int(im.width * scale), int(im.height * scale)), Image.LANCZOS)
    im.save(path, optimize=True)


def preview(img, path, bg=(0.5, 0.5, 0.5)):
    """Flatten onto a background colour for quick inspection."""
    a = img[..., 3:4]
    flat = img[..., :3] * a + np.array(bg, F) * (1 - a)
    Image.fromarray((np.clip(flat, 0, 1) * 255).astype(np.uint8), "RGB").save(path)
