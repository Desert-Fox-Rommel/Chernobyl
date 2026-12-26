"""Paint the cloth of everything that hangs in the wind: game/assets/wind/wind.jpg, one picture for all of it.

    python3 projects/12-wind/textures.py

Every garment is painted lying flat, front and back, in metres: x to its left and
right, z down from the washing line. build.py cuts the same outlines out of cloth
(OUTLINES here is what both go by) and lets them fall.
"""
import math
from pathlib import Path

import numpy as np

try:
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
except ModuleNotFoundError:                              # inside Blender only the outlines are wanted
    Image = ImageDraw = ImageFilter = None

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/assets/wind"
SIZE = 2048
SS = 2                                                   # painted this much larger, then made smaller

# --- What is cut out of which piece --------------------------------------------------------------


def mirrored(half):
    """The right half of an outline, from the middle at the top round to the middle at the bottom, made whole."""
    left = [(-x, z) for x, z in reversed(half) if abs(x) > 1e-6]
    return list(half) + left


def _limb(root, way, length, wide, narrow):
    """The two corners at the end of a sleeve or a leg: outer, inner."""
    n = math.hypot(*way)
    ax, az = way[0] / n, way[1] / n
    ex, ez = root[0] + ax * length, root[1] + az * length
    return (ex - az * narrow, ez + ax * narrow), (ex + az * narrow, ez - ax * narrow)


_shirt_out, _shirt_in = _limb((0.245, -0.615), (0.5, -0.866), 0.60, 0.1, 0.055)
_suit_out, _suit_in = _limb((0.205, -0.075), (0.36, -0.933), 0.58, 0.075, 0.046)
_gown_out, _gown_in = _limb((0.195, -0.08), (0.34, -0.94), 0.52, 0.09, 0.062)

OUTLINES = {
    # hung by its tail, as men hang shirts: the sleeves reach for the ground
    "shirt": mirrored([(0, 0.0), (0.17, -0.004), (0.235, -0.03), (0.268, -0.085), (0.272, -0.18), (0.268, -0.50),
                       _shirt_out, _shirt_in, (0.214, -0.725), (0.088, -0.772), (0.078, -0.812), (0, -0.818)]),
    "tee": mirrored([(0, 0.0), (0.25, 0.0), (0.246, -0.46), (0.392, -0.585), (0.330, -0.735), (0.205, -0.675),
                     (0.092, -0.712), (0.066, -0.682), (0, -0.664)]),
    # long johns in one piece, by the shoulders
    "suit": mirrored([(0, -0.075), (0.048, -0.058), (0.080, 0.004), (0.212, -0.010), _suit_out, _suit_in, (0.222, -0.225),
                      (0.205, -0.45), (0.236, -0.70), (0.212, -1.12), (0.196, -1.50), (0.098, -1.50), (0.090, -1.12), (0.014, -0.815), (0, -0.800)]),
    "jeans": mirrored([(0, -0.012), (0.205, 0.0), (0.222, -0.10), (0.246, -0.22), (0.236, -0.50), (0.208, -1.04), (0.036, -1.04), (0.040, -0.60),
                       (0.012, -0.300), (0, -0.290)]),
    "gown": mirrored([(0, -0.115), (0.050, -0.095), (0.086, -0.030), (0.100, 0.0), (0.205, -0.016), _gown_out, _gown_in, (0.222, -0.235),
                      (0.240, -0.55), (0.300, -0.95), (0.365, -1.285), (0.18, -1.312), (0, -1.320)]),
    "pillow": [(-0.255, 0.0), (0.255, 0.0), (0.255, -0.73), (-0.255, -0.73)],
    "towel": [(-0.31, 0.0), (0.31, 0.0), (0.31, -1.10), (-0.31, -1.10)],
    "cloth": [(-0.50, 0.0), (0.50, 0.0), (0.50, -0.98), (-0.50, -0.98)],
    "sheet": [(-0.87, 0.0), (0.87, 0.0), (0.87, -1.50), (-0.87, -1.50)],
    "sock": [(-0.045, 0.0), (0.045, 0.0), (0.047, -0.27), (0.075, -0.295), (0.155, -0.315), (0.178, -0.345), (0.168, -0.385), (0.135, -0.398),
             (0.02, -0.392), (-0.035, -0.37), (-0.050, -0.32)],
    "flag": [(0.0, 0.0), (1.45, 0.0), (1.45, -0.80), (0.0, -0.80)],
    "ghost": [(-0.70, 0.70), (0.70, 0.70), (0.70, -0.70), (-0.70, -0.70)],
    "ribbon": [(0.0, 0.0), (0.60, 0.0), (0.60, -0.055), (0.0, -0.055)],
}
# name of the patch -> (outline, pixels to the metre, box in metres x0, z0 (top), x1, z1 (bottom))
PIECES = {
    "shirt_front": ("shirt", 430), "shirt_back": ("shirt", 430), "blue_front": ("shirt", 340), "blue_back": ("shirt", 340),
    "suit_front": ("suit", 420), "suit_back": ("suit", 420),
    "jeans_front": ("jeans", 480), "jeans_back": ("jeans", 480),
    "gown_front": ("gown", 420), "gown_back": ("gown", 420),
    "tee_front": ("tee", 380), "tee_back": ("tee", 380),
    "pillow": ("pillow", 400), "towel_a": ("towel", 430), "towel_b": ("towel", 430), "cloth": ("cloth", 330),
    "sheet": ("sheet", 250), "sock_a": ("sock", 460), "sock_b": ("sock", 460), "sock_c": ("sock", 460), "sock_d": ("sock", 460),
    "flag": ("flag", 540), "ghost": ("ghost", 330), "ribbon": ("ribbon", 420),
}
PLAIN = {"wood": (120, 60), "metal": (60, 120), "rope": (60, 40), "brass": (40, 40)}         # in pixels
PAD = 6
EXTRA = {"sidewall": (8, 1950, 1544, 2034), "rubber": (1560, 1950, 1690, 2034)}                 # for the tyre, under all the rest: left, top, right, bottom


def box_of(name):
    pts = OUTLINES[PIECES[name][0]]
    xs, zs = [p[0] for p in pts], [p[1] for p in pts]
    return min(xs), max(zs), max(xs), min(zs)


def layout(less=1.0):
    """Where every patch lies on the picture: name -> (left, top, right, bottom) in pixels."""
    want = []
    for name, (_, scale) in PIECES.items():
        x0, z0, x1, z1 = box_of(name)
        want.append((math.ceil((z0 - z1) * scale * less) + 2 * PAD, math.ceil((x1 - x0) * scale * less) + 2 * PAD, name))
    for name, (w, h) in PLAIN.items():
        want.append((h + 2 * PAD, w + 2 * PAD, name))
    want.sort(reverse=True)
    # a skyline: every patch goes where it lies lowest
    line = [0] * SIZE
    places = {}
    for h, w, name in want:
        best = None
        x = 0
        while x + w <= SIZE:
            top = max(line[x:x + w])
            if best is None or top < best[0]:
                best = (top, x)
            x += 4
        top, x = best
        if top + h > SIZE:
            return layout(less - 0.01)                   # all a little coarser
        for i in range(x, x + w):
            line[i] = top + h
        places[name] = (x + PAD, top + PAD, x + w - PAD, top + h - PAD)
    return places


REGIONS = {**layout(), **EXTRA}


def uv(name, x, z):
    """The picture's u, v (v up) at a point of a piece, in metres."""
    left, top, right, bottom = REGIONS[name]
    x0, z0, x1, z1 = box_of(name)
    px = left + (x - x0) / (x1 - x0) * (right - left)
    py = top + (z0 - z) / (z0 - z1) * (bottom - top)
    return px / SIZE, 1.0 - py / SIZE


def uv_plain(name, u, v):
    left, top, right, bottom = REGIONS[name]
    return (left + 2 + u * (right - left - 4)) / SIZE, 1.0 - (top + 2 + v * (bottom - top - 4)) / SIZE


# --- Painting --------------------------------------------------------------------------------------

rng = np.random.default_rng(1998)


def noise(h, w, cell, octaves=3):
    """Soft noise, 0..1, about `cell` pixels to a blob."""
    out = np.zeros((h, w), np.float32)
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        gh, gw = max(2, int(h / cell) + 2), max(2, int(w / cell) + 2)
        g = Image.fromarray((rng.random((gh, gw)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        out += amp * np.asarray(g, np.float32) / 255.0
        total += amp
        amp *= 0.5
        cell = max(cell / 2.0, 1.5)
    return out / total


class Piece:
    """One patch being painted, in metres."""

    def __init__(self, name):
        self.name = name
        self.x0, self.z0, self.x1, self.z1 = box_of(name)
        left, top, right, bottom = REGIONS[name]
        self.w, self.h = (right - left) * SS, (bottom - top) * SS
        self.scale = self.w / (self.x1 - self.x0)
        self.px = np.zeros((self.h, self.w, 3), np.float32)
        ys, xs = np.mgrid[0:self.h, 0:self.w].astype(np.float32)
        self.x = self.x0 + (xs + 0.5) / self.w * (self.x1 - self.x0)
        self.z = self.z0 - (ys + 0.5) / self.h * (self.z0 - self.z1)

    def at(self, p):
        return ((p[0] - self.x0) / (self.x1 - self.x0) * self.w, (self.z0 - p[1]) / (self.z0 - self.z1) * self.h)

    def fill(self, colour):
        self.px[:] = colour

    def mask(self, draw, soft=0.0):
        im = Image.new("L", (self.w, self.h), 0)
        draw(ImageDraw.Draw(im))
        if soft:
            im = im.filter(ImageFilter.GaussianBlur(soft * self.scale))
        return np.asarray(im, np.float32)[..., None] / 255.0

    def poly(self, pts, colour, amount=1.0, soft=0.0):
        m = self.mask(lambda d: d.polygon([self.at(p) for p in pts], fill=255), soft) * amount
        self.px = self.px * (1 - m) + np.array(colour, np.float32) * m

    def line(self, pts, width, colour, amount=1.0, soft=0.0):
        m = self.mask(lambda d: d.line([self.at(p) for p in pts], fill=255, width=max(1, round(width * self.scale)), joint="curve"), soft) * amount
        self.px = self.px * (1 - m) + np.array(colour, np.float32) * m

    def dark(self, pts, width, amount, soft=0.004):
        """A crease or a seam: it only takes light away."""
        m = self.mask(lambda d: d.line([self.at(p) for p in pts], fill=255, width=max(1, round(width * self.scale)), joint="curve"), soft)
        self.px *= 1.0 - m * amount

    def dot(self, p, r, colour, amount=1.0):
        x, y = self.at(p)
        k = r * self.scale
        m = self.mask(lambda d: d.ellipse([x - k, y - k, x + k, y + k], fill=255)) * amount
        self.px = self.px * (1 - m) + np.array(colour, np.float32) * m

    def stitches(self, pts, colour, gap=0.006, width=0.0016, amount=0.9):
        """Thread: a dashed line along the points."""
        def draw(d):
            for a, b in zip(pts, pts[1:]):
                n = max(1, int(math.dist(a, b) / gap))
                for i in range(n):
                    p = [a[k] + (b[k] - a[k]) * (i + 0.18) / n for k in (0, 1)]
                    q = [a[k] + (b[k] - a[k]) * (i + 0.72) / n for k in (0, 1)]
                    d.line([self.at(p), self.at(q)], fill=255, width=max(1, round(width * self.scale)))
        m = self.mask(draw) * amount
        self.px = self.px * (1 - m) + np.array(colour, np.float32) * m

    def seam(self, pts, thread=None, width=0.004, amount=0.35):
        self.dark(pts, width, amount, 0.0015)
        self.dark(pts, width * 4.0, amount * 0.35, 0.006)
        if thread is not None:
            self.stitches([(x + 0.005, z) for x, z in pts], thread)

    def worn(self, amount=0.12, cell=0.07):
        """Uneven dye, thread by thread and in blotches."""
        n = noise(self.h, self.w, cell * self.scale, 4)[..., None] - 0.5
        warp = np.repeat(rng.normal(0, 1, (1, self.w)), self.h, 0)
        weft = np.repeat(rng.normal(0, 1, (self.h, 1)), self.w, 1)
        self.px *= 1.0 + n * amount * 2.0 + (warp + weft)[..., None] * 0.012

    def edge(self, amount=0.22, width=0.012):
        """Darker and thicker along the hems and the seams."""
        pts = OUTLINES[PIECES[self.name][0]]
        self.dark(list(pts) + [pts[0], pts[1]], width, amount, 0.005)

    def done(self):
        im = Image.fromarray((np.clip(self.px, 0, 1) * 255).astype(np.uint8))
        return im.resize((self.w // SS, self.h // SS), Image.LANCZOS)


def bands(t, stripes, period):
    """A repeating row of threads: [(metres, colour)…]."""
    t = np.mod(t, period)
    out = np.zeros(t.shape + (3,), np.float32)
    a = 0.0
    for width, colour in stripes:
        out[(t >= a) & (t < a + width)] = colour
        a += width
    return out


def plaid(p, stripes, lean=0.0):
    period = sum(s[0] for s in stripes)
    warp, weft = bands(p.x + p.z * lean + 5.0, stripes, period), bands(p.z + 5.0, stripes, period)
    # a twill: one thread shows over, the next under
    over = 0.5 + 0.12 * np.sign(np.sin((p.x + p.z) * 2600.0))[..., None]
    p.px = warp * over + weft * (1.0 - over)


RED, BLACK, CREAM = (0.52, 0.10, 0.08), (0.075, 0.07, 0.075), (0.72, 0.66, 0.54)
NAVY, SKY = (0.10, 0.14, 0.24), (0.42, 0.52, 0.62)


def shirt(name, stripes, thread, button):
    p = Piece(name)
    plaid(p, stripes)
    p.worn(0.13)
    front = name.endswith("front")
    dark = np.array(thread, np.float32)
    # upside down: the collar is at the bottom
    for s in (-1, 1):
        p.seam([(s * 0.268, -0.50), (s * 0.236, -0.60), (s * 0.214, -0.725)], thread)                     # sleeve
        cuff_out, cuff_in = _shirt_out, _shirt_in
        up = lambda q: (s * (q[0] - 0.5 * 0.062), q[1] + 0.866 * 0.062)
        p.seam([up(cuff_out), up(cuff_in)], thread, 0.004, 0.45)
        p.seam([(s * 0.262, -0.09), (s * 0.262, -0.50)], None, 0.003, 0.25)
    if front:
        p.poly([(-0.018, 0.0), (0.018, 0.0), (0.018, -0.77), (-0.018, -0.77)], dark, 0.10)
        p.seam([(-0.019, 0.0), (-0.019, -0.775)], thread)
        p.seam([(0.019, 0.0), (0.019, -0.775)], thread)
        for k in range(7):
            p.dot((0, -0.07 - k * 0.105), 0.0062, (0.03, 0.03, 0.03), 0.6)
            p.dot((0.0008, -0.0692 - k * 0.105), 0.0052, button)
        for s in (-1, 1):                                                                                # breast pockets, flaps towards the collar
            a, b = s * 0.065, s * 0.185
            box = [(a, -0.60), (b, -0.60), (b, -0.47), ((a + b) / 2, -0.45), (a, -0.47), (a, -0.60)]
            p.seam(box, thread, 0.004, 0.5)
            p.seam([(a, -0.555), ((a + b) / 2, -0.54), (b, -0.555)], thread, 0.004, 0.5)
            p.dot(((a + b) / 2, -0.553), 0.005, button)
        for s in (-1, 1):                                                                                # the collar's points
            pts = [(0, -0.765), (s * 0.078, -0.815), (s * 0.095, -0.765), (s * 0.070, -0.690), (0, -0.765)]
            p.poly(pts, dark, 0.12)
            p.seam(pts, thread, 0.004, 0.5)
    else:
        p.seam([(-0.226, -0.62), (0.226, -0.62)], thread)                                                # the yoke
        p.seam([(-0.02, -0.62), (-0.012, -0.30)], None, 0.004, 0.3)
        p.seam([(0.02, -0.62), (0.012, -0.30)], None, 0.004, 0.3)
        p.seam([(-0.086, -0.768), (0, -0.755), (0.086, -0.768)], thread, 0.004, 0.5)
        p.dark([(-0.05, -0.80), (0.05, -0.80)], 0.03, 0.25)
    p.edge()
    return p.done()


def suit(name):
    p = Piece(name)
    p.fill((0.545, 0.125, 0.105))
    p.px *= (1.0 + 0.055 * np.sin(p.x * 1500.0) * np.sin(p.z * 1300.0))[..., None]                       # waffle knit
    fade = np.exp(-((p.z + 0.98) / 0.09) ** 2) + np.exp(-((np.abs(p.x) - 0.40) / 0.05) ** 2) * (p.z < -0.3) * (p.z > -0.5)
    p.px += fade[..., None] * np.array((0.07, 0.05, 0.045), np.float32)                                  # thin at the knees and the elbows
    p.worn(0.15)
    thread = (0.40, 0.08, 0.07)
    for s in (-1, 1):
        p.seam([(s * 0.212, -0.010), (s * 0.20, -0.10), (s * 0.222, -0.225)], None, 0.004, 0.3)
        out, inn = _suit_out, _suit_in
        up = lambda q, k: (s * (q[0] - 0.36 * k), q[1] + 0.933 * k)
        p.seam([up(out, 0.055), up(inn, 0.055)], None, 0.004, 0.5)
        for k in range(1, 6):
            p.dark([up(out, 0.01 * k), up(inn, 0.01 * k)], 0.003, 0.12, 0.001)
        p.seam([(s * 0.096, -1.435), (s * 0.200, -1.435)], None, 0.004, 0.5)
    if name.endswith("front"):
        p.poly([(-0.016, -0.07), (0.016, -0.07), (0.016, -0.80), (-0.016, -0.80)], (0.60, 0.16, 0.13), 0.5)
        p.seam([(-0.017, -0.07), (-0.017, -0.80)], thread, 0.004, 0.45)
        p.seam([(0.017, -0.07), (0.017, -0.80)], thread, 0.004, 0.45)
        for k in range(9):
            p.dot((0, -0.10 - k * 0.083), 0.0072, (0.10, 0.03, 0.03), 0.7)
            p.dot((0.0008, -0.099 - k * 0.083), 0.0060, (0.86, 0.82, 0.74))
    else:                                                                                                # the flap
        flap = [(-0.165, -0.545), (0.165, -0.545), (0.170, -0.775), (-0.170, -0.775), (-0.165, -0.545)]
        p.seam(flap, thread, 0.005, 0.6)
        p.dark([(-0.165, -0.548), (0.165, -0.548)], 0.010, 0.4)
        for x in (-0.145, 0.0, 0.145):
            p.dot((x, -0.560), 0.0084, (0.10, 0.03, 0.03), 0.7)
            p.dot((x, -0.559), 0.0070, (0.86, 0.82, 0.74))
    for a, b in (((-0.05, -0.058), (0.05, -0.058)),):
        p.dark([a, b], 0.02, 0.2)
    p.edge(0.25, 0.014)
    return p.done()


def jeans(name):
    p = Piece(name)
    p.fill((0.155, 0.215, 0.335))
    slub = np.asarray(Image.fromarray((rng.random((p.h // 34 + 2, p.w)) * 255).astype(np.uint8)).resize((p.w, p.h), Image.BICUBIC), np.float32) / 255.0 - 0.5
    front = name.endswith("front")
    legs = np.exp(-((np.abs(p.x) - 0.128) / 0.060) ** 2)
    if front:
        fade = legs * (0.75 * np.exp(-((p.z + 0.36) / 0.13) ** 2) + 0.95 * np.exp(-((p.z + 0.62) / 0.085) ** 2) + 0.28)
    else:
        fade = legs * (0.75 * np.exp(-((p.z + 0.23) / 0.09) ** 2) + 0.5 * np.exp(-((p.z + 0.60) / 0.07) ** 2) + 0.25)
    p.px += fade[..., None] * np.array((0.21, 0.215, 0.20), np.float32)
    p.px *= (1.0 + slub * 0.34)[..., None]
    p.worn(0.10)
    thread = (0.66, 0.43, 0.20)
    p.seam([(-0.25, -0.040), (0.25, -0.040)], thread, 0.004, 0.5)                                        # waistband
    for s in (-1, 1):
        for x in (0.085, 0.175):
            p.poly([(s * x - 0.006, 0.0), (s * x + 0.006, 0.0), (s * x + 0.006, -0.046), (s * x - 0.006, -0.046)], (0.12, 0.17, 0.27))
        p.seam([(s * 0.218, -0.045), (s * 0.243, -0.22), (s * 0.232, -0.50), (s * 0.203, -1.03)], None, 0.004, 0.35)
        p.seam([(s * 0.030, -0.33), (s * 0.052, -0.62), (s * 0.044, -1.03)], thread if front else None, 0.004, 0.35)
        p.seam([(s * 0.036, -1.018), (s * 0.21, -1.018)], thread, 0.004, 0.5)
        p.line([(s * 0.036, -1.036), (s * 0.21, -1.036)], 0.006, (0.42, 0.47, 0.54), 0.6, 0.002)
    if front:
        for s in (-1, 1):
            p.seam([(s * 0.105, -0.045), (s * 0.125, -0.085), (s * 0.175, -0.108), (s * 0.224, -0.112)], thread, 0.005, 0.55)
        p.seam([(0.0, -0.04), (0.0, -0.29)], None, 0.005, 0.6)
        p.stitches([(0.036, -0.04), (0.036, -0.17), (0.020, -0.21), (0.0, -0.225)], thread)
        p.stitches([(0.030, -0.04), (0.030, -0.165), (0.016, -0.203), (0.0, -0.217)], thread)
        p.dot((0.012, -0.022), 0.0085, (0.52, 0.40, 0.24))
    else:
        p.seam([(-0.222, -0.115), (0, -0.085), (0.222, -0.115)], thread, 0.005, 0.5)                     # the yoke
        p.seam([(0.0, -0.04), (0.0, -0.29)], thread, 0.005, 0.5)
        for s in (-1, 1):
            q = [(s * 0.050, -0.130), (s * 0.182, -0.140), (s * 0.176, -0.262), (s * 0.114, -0.290), (s * 0.054, -0.258), (s * 0.050, -0.130)]
            p.poly(q, (0.13, 0.18, 0.29), 0.25)
            p.seam(q, thread, 0.005, 0.55)
            p.stitches([(s * 0.054, -0.185), (s * 0.114, -0.205), (s * 0.180, -0.192)], thread)
        p.poly([(0.13, -0.008), (0.205, -0.008), (0.205, -0.040), (0.13, -0.040)], (0.46, 0.30, 0.17))   # the leather label
        p.dark([(0.14, -0.020), (0.195, -0.020)], 0.003, 0.4, 0.001)
        p.dark([(0.14, -0.030), (0.18, -0.030)], 0.003, 0.4, 0.001)
    p.edge(0.25, 0.010)
    return p.done()


def gown(name):
    p = Piece(name)
    p.fill((0.80, 0.785, 0.745))
    p.worn(0.05, 0.16)
    front = name.endswith("front")
    grey = (0.60, 0.585, 0.55)
    # sprigs no bigger than a thumbnail
    for i in range(170):
        x, z = rng.uniform(-0.36, 0.36), rng.uniform(-1.24, -0.02)
        p.dot((x, z), 0.0036, (0.60, 0.42, 0.45), 0.5)
        p.line([(x, z), (x + 0.004, z - 0.011)], 0.0016, (0.46, 0.52, 0.42), 0.5)
    for k, z in enumerate((-1.10, -1.115, -1.13)):                                                       # tucks over the hem
        p.dark([(-0.36, z), (0.36, z)], 0.003, 0.22, 0.001)
    for i in range(74):                                                                                  # lace
        x = -0.37 + i * 0.01
        z = -1.284 - 0.036 * (1 - (x / 0.37) ** 2)
        p.dot((x, z + 0.012), 0.0032, grey, 0.8)
        p.dot((x + 0.005, z + 0.024), 0.0020, grey, 0.8)
    for s in (-1, 1):
        p.seam([(s * 0.205, -0.016), (s * 0.195, -0.12), (s * 0.222, -0.235)], None, 0.004, 0.22)
        up = lambda q, k: (s * (q[0] - 0.34 * k), q[1] + 0.94 * k)
        p.dark([up(_gown_out, 0.045), up(_gown_in, 0.045)], 0.004, 0.3, 0.001)
        for i in range(12):
            a, b = up(_gown_out, 0.012), up(_gown_in, 0.012)
            t = (i + 0.5) / 12
            p.dot((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), 0.0026, grey, 0.8)
    if front:
        for s in (-1, 1):                                                                                # smocking and the opening
            for k in range(7):
                x = s * (0.018 + k * 0.017)
                p.dark([(x, -0.11 + 0.010 * k), (x * 1.06, -0.265)], 0.0026, 0.24, 0.001)
        p.seam([(0.0, -0.115), (0.0, -0.34)], None, 0.004, 0.35)
        for k in range(5):
            p.dot((0.0, -0.135 - 0.045 * k), 0.0055, (0.45, 0.44, 0.42), 0.6)
            p.dot((0.0005, -0.1345 - 0.045 * k), 0.0045, (0.90, 0.88, 0.84))
        p.line([(-0.115, -0.268), (0.115, -0.268)], 0.004, grey, 0.6)
    else:
        p.seam([(-0.205, -0.115), (0, -0.105), (0.205, -0.115)], None, 0.004, 0.25)
    p.line([(-0.088, -0.030), (-0.050, -0.098), (0.0, -0.118), (0.050, -0.098), (0.088, -0.030)], 0.008, grey, 0.5)
    # it has been out for a while: grey in the folds, a brown rim at the bottom
    p.px *= (1.0 - 0.14 * np.clip((-p.z - 0.95) / 0.35, 0, 1) * noise(p.h, p.w, 0.09 * p.scale))[..., None]
    p.edge(0.14, 0.012)
    return p.done()


def tee(name):
    p = Piece(name)
    p.fill((0.76, 0.755, 0.735))
    p.worn(0.05, 0.12)
    for s in (-1, 1):
        p.seam([(s * 0.246, -0.46), (s * 0.215, -0.56), (s * 0.205, -0.675)], None, 0.004, 0.25)
        p.dark([(s * 0.380, -0.580), (s * 0.322, -0.722)], 0.003, 0.3, 0.001)
    p.dark([(-0.25, -0.024), (0.25, -0.024)], 0.003, 0.3, 0.001)
    dip = -0.655 if name.endswith("front") else -0.695
    p.seam([(-0.092, -0.705), (-0.060, dip - 0.010), (0, dip + 0.012), (0.060, dip - 0.010), (0.092, -0.705)], None, 0.005, 0.4)
    # yellow where it always goes yellow
    for s in (-1, 1):
        x, z = p.x - s * 0.235, p.z + 0.50
        p.px *= 1.0 - np.exp(-(x * x + z * z) / 0.0028)[..., None] * np.array((0.05, 0.10, 0.26), np.float32)
    p.edge(0.16, 0.010)
    return p.done()


def towel(name):
    p = Piece(name)
    if name.endswith("a"):
        p.fill((0.70, 0.69, 0.64))
        for z in (-0.12, -0.155, -0.98, -0.945):
            p.line([(-0.32, z), (0.32, z)], 0.016, (0.16, 0.27, 0.42))
        p.line([(-0.32, -0.137), (0.32, -0.137)], 0.007, (0.55, 0.20, 0.16))
        p.line([(-0.32, -0.962), (0.32, -0.962)], 0.007, (0.55, 0.20, 0.16))
    else:                                                                                                # brown and orange, from 1974
        stripes = [(0.055, (0.44, 0.22, 0.10)), (0.03, (0.70, 0.42, 0.16)), (0.055, (0.62, 0.54, 0.38)), (0.03, (0.70, 0.42, 0.16))]
        p.px = bands(p.x + 5.0, stripes, sum(s[0] for s in stripes))
    p.px *= (1.0 + 0.10 * (rng.random((p.h, p.w)) - 0.5))[..., None]                                     # loops
    p.worn(0.12, 0.05)
    for z in (-0.03, -1.07):
        p.dark([(-0.32, z), (0.32, z)], 0.004, 0.35, 0.002)
    p.edge(0.25, 0.014)
    return p.done()


def cloth(name):
    p = Piece(name)
    a = (np.mod(p.x + 5.0, 0.05) < 0.025).astype(np.float32) + (np.mod(p.z + 5.0, 0.05) < 0.025).astype(np.float32)
    white, red = np.array((0.78, 0.75, 0.70), np.float32), np.array((0.50, 0.10, 0.09), np.float32)
    p.px = white * (1 - a[..., None] / 2) + red * a[..., None] / 2
    p.worn(0.10)
    p.edge(0.25, 0.012)
    return p.done()


def sheet(name):
    p = Piece(name)
    p.fill((0.79, 0.785, 0.765))
    p.worn(0.045, 0.3)
    for z in (-0.075, -1.46):
        p.dark([(-0.9, z), (0.9, z)], 0.005, 0.25, 0.002)
    for x in (-0.44, 0.0, 0.44):                                                                         # where it lay folded in the cupboard
        p.dark([(x, 0), (x, -1.5)], 0.006, 0.10, 0.004)
    p.dark([(-0.9, -0.75), (0.9, -0.75)], 0.006, 0.10, 0.004)
    p.edge(0.16, 0.016)
    return p.done()


def pillow(name):
    p = Piece(name)
    p.fill((0.77, 0.76, 0.72))
    for i in range(46):
        x, z = rng.uniform(-0.24, 0.24), rng.uniform(-0.71, -0.02)
        c = [(0.62, 0.30, 0.30), (0.34, 0.42, 0.58), (0.72, 0.56, 0.28)][i % 3]
        for k in range(5):
            a = k * math.tau / 5 + i
            p.dot((x + 0.008 * math.cos(a), z + 0.008 * math.sin(a)), 0.006, c, 0.75)
        p.dot((x, z), 0.004, (0.80, 0.70, 0.40))
        p.line([(x, z - 0.012), (x + 0.012, z - 0.034)], 0.003, (0.36, 0.44, 0.32), 0.8)
    p.worn(0.06)
    p.dark([(-0.26, -0.64), (0.26, -0.64)], 0.004, 0.3, 0.001)
    p.edge(0.2, 0.012)
    return p.done()


def sock(name):
    p = Piece(name)
    body, band = {"a": ((0.52, 0.51, 0.48), (0.55, 0.13, 0.10)), "b": ((0.11, 0.115, 0.13), (0.11, 0.115, 0.13)),
                  "c": ((0.36, 0.24, 0.15), (0.60, 0.48, 0.28)), "d": ((0.20, 0.28, 0.24), (0.20, 0.28, 0.24))}[name[-1]]
    p.fill(body)
    p.px *= (1.0 + 0.09 * np.sin(p.x * 1700.0))[..., None]
    if name.endswith("a"):
        for z in (-0.035, -0.055):
            p.line([(-0.06, z), (0.06, z)], 0.010, band)
    heel = [(-0.055, -0.30), (0.01, -0.33), (0.0, -0.40), (-0.06, -0.40)]
    p.poly(heel, band, 0.8, 0.004)
    p.poly([(0.13, -0.30), (0.19, -0.30), (0.19, -0.41), (0.125, -0.41)], band, 0.8, 0.004)
    p.dark([(-0.06, -0.075), (0.06, -0.075)], 0.003, 0.3, 0.001)
    p.worn(0.14, 0.03)
    p.edge(0.3, 0.008)
    return p.done()


def flag(name):
    """Fifty stars and thirteen stripes, sewn, a few summers old."""
    p = Piece(name)
    fly, hoist = 1.45, 0.80
    red, white, blue = np.array((0.52, 0.085, 0.10)), np.array((0.80, 0.785, 0.74)), np.array((0.085, 0.105, 0.23))
    stripe = np.floor(-p.z / (hoist / 13.0)).astype(int)
    p.px = np.where((stripe % 2 == 0)[..., None], red, white).astype(np.float32)
    for k in range(1, 13):
        p.dark([(0, -k * hoist / 13), (fly, -k * hoist / 13)], 0.003, 0.22, 0.0012)
    w, h = fly * 0.4, hoist * 7 / 13
    p.poly([(0, 0), (w, 0), (w, -h), (0, -h)], blue)
    p.dark([(w, 0), (w, -h), (0, -h)], 0.004, 0.3, 0.002)
    for row in range(9):
        for col in range(6 if row % 2 == 0 else 5):
            cx = w * ((col + 0.5) / 6 if row % 2 == 0 else (col + 1.0) / 6)
            cz = -h * (row + 1) / 10
            r = hoist * 0.0308
            pts = []
            for i in range(10):
                a = math.pi / 2 + i * math.pi / 5
                q = r if i % 2 == 0 else r * 0.382
                pts.append((cx + q * math.cos(a), cz + q * math.sin(a)))
            p.poly(pts, white)
    p.poly([(0, 0), (0.028, 0), (0.028, -hoist), (0, -hoist)], (0.74, 0.70, 0.62))                       # canvas at the pole
    p.worn(0.10, 0.12)
    # bleached and frayed at the end that beats
    k = np.clip((p.x - 1.05) / 0.4, 0, 1)[..., None]
    p.px = p.px * (1 - 0.16 * k) + 0.16 * k * np.array((0.62, 0.58, 0.54), np.float32)
    p.dark([(fly - 0.012, 0), (fly - 0.012, -hoist)], 0.004, 0.3, 0.002)
    return p.done()


def ghost(name):
    """An old bed sheet with a face: whoever made it had a marker and ten minutes."""
    p = Piece(name)
    p.fill((0.73, 0.72, 0.68))
    p.worn(0.07, 0.22)
    ink = (0.035, 0.033, 0.035)

    def egg(cx, cz, rx, rz, lean=0.0):
        pts = []
        for i in range(36):
            a = i * math.tau / 36
            x, z = rx * math.cos(a), rz * math.sin(a) * (1.0 + 0.10 * math.sin(a * 3 + cx * 40))
            pts.append((cx + x * math.cos(lean) - z * math.sin(lean), cz + x * math.sin(lean) + z * math.cos(lean)))
        return pts
    p.poly(egg(-0.044, -0.148, 0.020, 0.030, 0.10), ink, 0.94, 0.0012)
    p.poly(egg(0.045, -0.151, 0.021, 0.032, -0.14), ink, 0.94, 0.0012)
    p.poly(egg(0.004, -0.222, 0.021, 0.026, 0.05), ink, 0.92, 0.0012)
    # the rain has been at the marker
    for x, z, n in ((-0.046, -0.176, 0.040), (-0.036, -0.174, 0.022), (0.050, -0.181, 0.052), (0.040, -0.180, 0.026), (0.006, -0.246, 0.034)):
        p.line([(x, z), (x + 0.002, z - n)], 0.0036, ink, 0.42, 0.0010)
    # damp has climbed from the hem
    r = np.maximum(np.abs(p.x), np.abs(p.z))
    damp = np.clip((r - 0.44) / 0.26, 0, 1) * (0.35 + 0.65 * noise(p.h, p.w, 0.12 * p.scale))
    p.px *= 1.0 - damp[..., None] * np.array((0.26, 0.29, 0.36), np.float32)
    p.edge(0.22, 0.016)
    return p.done()


def ribbon(name):
    """Yellow once: it has been out since the spring."""
    p = Piece(name)
    p.fill((0.76, 0.585, 0.16))
    p.px *= (1.0 + 0.05 * np.sin(p.z * 5200.0))[..., None]
    p.worn(0.16, 0.10)
    for z in (-0.004, -0.051):
        p.line([(0, z), (0.6, z)], 0.003, (0.58, 0.43, 0.12), 0.8)
    return p.done()


def plain(name):
    w, h = REGIONS[name][2] - REGIONS[name][0], REGIONS[name][3] - REGIONS[name][1]
    if name == "wood":
        n = noise(h, w, 9, 4)
        grain = np.asarray(Image.fromarray((rng.random((h, max(2, w // 24))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255.0
        px = np.array((0.52, 0.43, 0.32)) * (0.66 + 0.34 * grain + 0.24 * (n - 0.5))[..., None]
    elif name == "metal":
        streak = np.repeat(rng.normal(0, 1, (1, w)), h, 0)
        px = np.array((0.62, 0.63, 0.63)) * (0.94 + 0.035 * streak + 0.16 * (noise(h, w, 14, 4) - 0.5))[..., None]
    elif name == "brass":
        px = np.array((0.56, 0.42, 0.20)) * (0.8 + 0.4 * noise(h, w, 8, 3))[..., None]
    else:
        twist = 0.75 + 0.25 * np.sin((np.mgrid[0:h, 0:w][0] + np.mgrid[0:h, 0:w][1]) * 1.1)
        px = np.array((0.55, 0.50, 0.42)) * twist[..., None]
    return Image.fromarray((np.clip(px, 0, 1) * 255).astype(np.uint8))


def rubber(name):
    """The tyre: grey with age, green where the rain runs off, its lettering still there."""
    left, top, right, bottom = REGIONS[name]
    w, h = right - left, bottom - top
    old = noise(h, w, 26, 4)
    px = np.array((0.205, 0.200, 0.190)) * (0.78 + 0.50 * old)[..., None]
    if name == "sidewall":                                              # the bead below, the shoulder above
        lift = np.zeros((h, w), np.float32)
        for y, thick in ((5, 2), (12, 1), (h - 9, 3), (h - 17, 1), (h - 22, 1)):
            lift[y:y + thick] = 1.0
        words = Image.new("L", (w, h), 0)
        d = ImageDraw.Draw(words)
        bold = ImageFont.truetype("/usr/share/fonts/truetype/freefont/FreeSansBold.ttf", 27)
        small = ImageFont.truetype("/usr/share/fonts/truetype/freefont/FreeSansBold.ttf", 11)
        for x, text, font, y in ((40, "R I D G E L I N E", bold, 22), (330, "P205/75R15  97S  M+S", small, 34), (560, "ALL SEASON", bold, 22), (800, "TUBELESS   STEEL BELTED RADIAL", small, 34),
                                 (1070, "R I D G E L I N E", bold, 22), (1360, "MAX LOAD 1609 LBS", small, 34)):
            d.text((x, y), text, 255, font)
        lift = np.maximum(lift, np.asarray(words, np.float32) / 255.0)
        edge = lift - np.roll(np.roll(lift, 1, 0), 1, 1)                # lit from above left
        px *= (1.0 + 0.24 * lift + 0.42 * np.clip(edge, 0, 1) - 0.36 * np.clip(-edge, 0, 1))[..., None]
    moss = np.clip(noise(h, w, 60, 3) * 2.2 - 1.25, 0, 1)[..., None]
    px = px * (1 - 0.55 * moss) + np.array((0.17, 0.20, 0.115)) * 0.55 * moss
    px *= (0.93 + 0.14 * rng.random((h, w)))[..., None]
    return Image.fromarray((np.clip(px, 0, 1) * 255).astype(np.uint8))


def main():
    sheet_ = Image.new("RGB", (SIZE, SIZE), (128, 122, 112))
    plaid_red = [(0.040, RED), (0.030, BLACK), (0.012, RED), (0.005, CREAM), (0.012, RED), (0.030, BLACK)]
    plaid_blue = [(0.034, NAVY), (0.022, SKY), (0.008, NAVY), (0.005, CREAM), (0.008, NAVY), (0.022, SKY)]
    made = {}
    for side in ("front", "back"):
        made["shirt_" + side] = shirt("shirt_" + side, plaid_red, (0.10, 0.04, 0.04), (0.80, 0.74, 0.62))
        made["blue_" + side] = shirt("blue_" + side, plaid_blue, (0.06, 0.08, 0.13), (0.70, 0.70, 0.68))
        made["suit_" + side], made["jeans_" + side] = suit("suit_" + side), jeans("jeans_" + side)
        made["gown_" + side], made["tee_" + side] = gown("gown_" + side), tee("tee_" + side)
    for name, how in (("towel_a", towel), ("towel_b", towel), ("cloth", cloth), ("sheet", sheet), ("pillow", pillow), ("flag", flag), ("ghost", ghost),
                      ("ribbon", ribbon), ("sock_a", sock), ("sock_b", sock), ("sock_c", sock), ("sock_d", sock)):
        made[name] = how(name)
    for name in PLAIN:
        made[name] = plain(name)
    for name in EXTRA:
        made[name] = rubber(name)
    for name, im in made.items():
        left, top, right, bottom = REGIONS[name]
        # a rim of the same colour, for the smaller copies of the picture
        for grow in range(PAD - 1, 0, -1):
            sheet_.paste(im.resize((right - left + 2 * grow, bottom - top + 2 * grow)), (left - grow, top - grow))
        sheet_.paste(im, (left, top))
    OUT.mkdir(parents=True, exist_ok=True)
    sheet_.save(OUT / "wind.jpg", quality=91, subsampling=0)
    used = sum((r - l) * (b - t) for l, t, r, b in REGIONS.values()) / SIZE ** 2
    print(f"wind.jpg {(OUT / 'wind.jpg').stat().st_size // 1024} KB, {used:.0%} of it in use")


if __name__ == "__main__":
    main()
