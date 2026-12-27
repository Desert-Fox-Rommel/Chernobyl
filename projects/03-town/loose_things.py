"""Fallen leaves and lost papers for the ground of the town, laid out like the
drawn ones they stand in for (derive.py `leaf_litter`, detail_maps.py `litter`):
the same places and sizes, but every leaf and every sheet is cut out of the
photo atlases of the game.

    python3 projects/03-town/loose_things.py

Writes loose_leaves.png and loose_papers.png into game/assets/town/textures/gen/;
photo_textures.gd (TOWN_SWAPS) puts them on the materials decal_leaves and
decal_litter. The drawn pictures stay where they are.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

GEN = Path(__file__).resolve().parents[2] / "game/assets/town/textures/gen"
SIZE = 1024
LUMA = np.array([0.2126, 0.7152, 0.0722], np.float32)
BROWN = np.array([0.150, 0.082, 0.036], np.float32)        # linear: a leaf that has lain in the wet for a week


def to_linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(np.float32)


def to_srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def cells(file, grid=4):
    """The things in an atlas, each cut out to its own edge."""
    atlas = Image.open(GEN / file).convert("RGBA")
    w = atlas.width // grid
    things = []
    for i in range(grid * grid):
        x, y = i % grid * w, i // grid * w
        cell = atlas.crop((x, y, x + w, y + w))
        solid = cell.getchannel("A").point(lambda v: 255 if v > 90 else 0)
        things.append(cell.crop(solid.getbbox()))
    return things


def toned(thing, colour, keep, gain=1.0):
    """The thing's own light and dark in another colour; `keep` is how much of its own colour stays."""
    a = np.asarray(thing, np.float32) / 255.0
    lin = to_linear(a[..., :3])
    luma = lin @ LUMA
    own = lin / max(float(luma[a[..., 3] > 0.5].mean()), 1e-4)
    out = (own * float(colour @ LUMA) * keep + (own @ LUMA)[..., None] * colour * (1 - keep)) * gain
    return Image.fromarray((np.dstack([to_srgb(out), a[..., 3]]) * 255 + 0.5).astype(np.uint8), "RGBA")


def lay(ground, thing, x, y, long, angle, shade):
    """Puts the thing down with its middle at (x, y), `long` pixels in length, on a soft dark edge of its own."""
    k = long / max(thing.size)
    big = thing.rotate(angle, Image.BICUBIC, expand=True)
    size = (max(2, round(big.width * k)), max(2, round(big.height * k)))
    small = big.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
    at = (round(x - size[0] / 2), round(y - size[1] / 2))
    if shade > 0:
        pad = 6
        under = Image.new("L", (size[0] + 2 * pad, size[1] + 2 * pad), 0)
        under.paste(small.getchannel("A"), (pad, pad))
        under = under.filter(ImageFilter.GaussianBlur(2.2)).point(lambda v: int(v * shade))
        dark = Image.new("RGBA", under.size, (14, 11, 8, 255))
        dark.putalpha(under)
        over(ground, dark, (at[0] - pad + 1, at[1] - pad + 2))
    over(ground, small, at)


def over(ground, piece, at):
    """alpha_composite that lets a piece hang over the edge."""
    box = (max(at[0], 0), max(at[1], 0), min(at[0] + piece.width, ground.width), min(at[1] + piece.height, ground.height))
    if box[2] <= box[0] or box[3] <= box[1]:
        return
    part = piece.crop((box[0] - at[0], box[1] - at[1], box[2] - at[0], box[3] - at[1]))
    ground.alpha_composite(part, box[:2])


def filled(ground, colour):
    """Colour under what is not there, so that no edge pulls in black when the picture is drawn small."""
    a = np.asarray(ground).copy()
    a[a[..., 3] == 0, :3] = (to_srgb(colour) * 255).astype(np.uint8)
    return Image.fromarray(a, "RGBA")


def loose_leaves():
    leaves = cells("dead_leaves_atlas.png")
    places = np.random.default_rng(23)                     # the drawn leaves' own dice
    more = np.random.default_rng(7)
    ground = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    k = SIZE / 512
    for _ in range(260):
        x, y = places.uniform(0, 512, 2)
        r = places.uniform(5, 13)
        a = places.uniform(0, np.pi)
        tone = places.uniform(0.0, 1.0)
        out = np.hypot(x / 511 * 2 - 1, y / 511 * 2 - 1)
        kind, half_turn, keep, stays = int(more.integers(16)), more.integers(2) * 180, more.uniform(0.15, 0.6), more.random()
        if stays > (1.0 - out) / 0.35:                      # the card has no edge: there are fewer leaves towards it
            continue
        leaf = toned(leaves[kind], BROWN, keep, 0.62 + 0.85 * tone)
        lay(ground, leaf, x * k, y * k, 2.35 * r * k, float(np.degrees(a)) + half_turn, 0.55)
    save(filled(ground, BROWN), "loose_leaves.png")


SHEETS = (0, 2, 4, 5, 6, 7, 8, 9, 10, 12, 13, 14, 15)      # of floor_papers_atlas.png; no clipboard, no file, no bundle


def torn(thing, dice):
    """A scrap of it: a corner or an edge stays straight, the rest is ripped."""
    w, h = thing.size
    side = dice.uniform(0.34, 0.62) * min(w, h)
    cx, cy = dice.uniform(side * 0.45, w - side * 0.45), dice.uniform(side * 0.45, h - side * 0.45)
    turns = np.linspace(0, 2 * np.pi, 27)[:-1]
    far = side * 0.62 * (1 + 0.20 * np.sin(turns * 2 + dice.uniform(0, 6)) + dice.normal(0, 0.05, turns.size))
    mask = Image.new("L", thing.size, 0)
    ImageDraw.Draw(mask).polygon([(cx + np.cos(t) * f, cy + np.sin(t) * f) for t, f in zip(turns, far)], fill=255)
    scrap = thing.copy()
    scrap.putalpha(ImageChops.multiply(thing.getchannel("A"), mask))
    return scrap.crop(scrap.getbbox())


def loose_papers():
    sheets = cells("floor_papers_atlas.png")
    card = Image.open(GEN / "cardboard_boxes_atlas.png").convert("RGBA")
    places = np.random.default_rng(77)                     # the drawn scraps' own dice
    more = np.random.default_rng(5)
    ground = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    k = SIZE / 512
    tints = [(1.0, 0.98, 0.92), (0.95, 0.9, 0.8), (0.8, 0.82, 0.86), (0.85, 0.7, 0.55)]
    for _ in range(34):
        x, y = places.uniform(40, 512 - 40, 2)
        w, h = places.uniform(14, 46), places.uniform(10, 34)
        a = places.uniform(0, np.pi)
        tone = places.uniform(0.45, 0.8)
        tint = places.choice(tints)
        places.uniform(-4, 4, 2)
        long = max(w, h) * k
        if tint[2] < 0.6:                                   # cardboard
            at = more.integers(0, card.width - 700, 2)
            thing = torn(card.crop((at[0], at[1], at[0] + 700, at[1] + 460)), more)
            tone *= 0.82                                    # soaked through
        else:
            thing = sheets[SHEETS[more.integers(len(SHEETS))]]
            if long < 56:
                thing = torn(thing, more)
        dirty = to_linear(np.array(tint, np.float32) * tone) * np.array([1.0, 0.95, 0.86], np.float32)
        lay(ground, toned(thing, dirty, 0.55), x * k, y * k, long * 1.12, float(np.degrees(a)), 0.0)
    save(filled(ground, np.array([0.20, 0.18, 0.15], np.float32)), "loose_papers.png")


def save(img, name):
    img.save(GEN / name, optimize=True)
    a = np.asarray(img)
    print(name, img.size, "covered %.1f %%" % (100 * (a[..., 3] > 127).mean()), "%d KB" % ((GEN / name).stat().st_size // 1024))


if __name__ == "__main__":
    loose_leaves()
    loose_papers()
