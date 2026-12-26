"""Cut the washing, the flag and the sheet ghost out of cloth, peg them up and let them fall.

    python3 projects/12-wind/textures.py                          # the picture first
    blender -b --python projects/12-wind/build.py                 # -> game/assets/wind/wind.glb and wind.blend
    blender -b --python projects/12-wind/build.py -- shirt gown   # only try these: nothing is saved but a picture

Metres, z up, fronts face -Y (in the game that is +Z). What hangs has its origin
on the line, or where its cord is tied. Blender's cloth solver does the draping:
two layers sewn at the seams and open at the neck, the cuffs and the hem.

Colour of a corner: red is how much sky it sees; green which part it belongs to
(0 the body, else a sleeve or a leg); blue how far along that part it is.
A second UV map has the flat piece of cloth, 0..1 (the game unfurls the flag by it).
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
from textures import OUTLINES, PIECES, box_of, uv, uv_plain                      # noqa: E402

TAU = math.tau
OUT = ROOT / "game/assets/wind"
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

# mass, tension, shear, bending, damping
COTTON = (0.28, 16.0, 9.0, 0.35, 1.0)
DENIM = (0.8, 40.0, 25.0, 4.0, 1.5)
TERRY = (0.5, 20.0, 12.0, 1.4, 1.2)
LINEN = (0.25, 18.0, 8.0, 0.18, 0.8)


def material():
    m = bpy.data.materials.get("wind_cloth")
    if m:
        return m
    m = bpy.data.materials.new("wind_cloth")
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(str(OUT / "wind.jpg"), check_existing=True)
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.95
    return m


# --- Cutting ------------------------------------------------------------------------------------------

def inside(pts, x, z):
    odd = False
    for (x0, z0), (x1, z1) in zip(pts, pts[1:] + pts[:1]):
        if (z0 > z) != (z1 > z) and x < (x1 - x0) * (z - z0) / (z1 - z0) + x0:
            odd = not odd
    return odd


def nearest(pts, x, z):
    best, at = 1e9, None
    for (x0, z0), (x1, z1) in zip(pts, pts[1:] + pts[:1]):
        dx, dz = x1 - x0, z1 - z0
        t = max(0.0, min(1.0, ((x - x0) * dx + (z - z0) * dz) / max(dx * dx + dz * dz, 1e-12)))
        px, pz = x0 + dx * t, z0 + dz * t
        d = math.hypot(px - x, pz - z)
        if d < best:
            best, at = d, (px, pz)
    return at


class Cut:
    """A piece (or a front and a back sewn together) lying flat, not yet a mesh."""

    def __init__(self, outline, step, front, back=None, open_at=None, gap=0.010, part=None):
        self.pts = [tuple(p) for p in OUTLINES[outline]]
        self.front, self.back = front, back
        xs, zs = [p[0] for p in self.pts], [p[1] for p in self.pts]
        nx, nz = math.ceil((max(xs) - min(xs)) / step), math.ceil((max(zs) - min(zs)) / step)
        cx, cz = (max(xs) + min(xs)) / 2 - nx * step / 2, (max(zs) + min(zs)) / 2 - nz * step / 2
        cells = [(i, j) for i in range(nx) for j in range(nz) if inside(self.pts, cx + (i + 0.5) * step, cz + (j + 0.5) * step)]
        use = {}
        for i, j in cells:
            c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            for a, b in zip(c, c[1:] + c[:1]):
                k = (min(a, b), max(a, b))
                use[k] = use.get(k, 0) + 1
        rim = {p for k, n in use.items() if n == 1 for p in k}
        self.flat = {}
        for i, j in cells:
            for p in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                if p not in self.flat:
                    x, z = cx + p[0] * step, cz + p[1] * step
                    self.flat[p] = nearest(self.pts, x, z) if p in rim else (x, z)
        for corner in self.pts:                                                 # the corners themselves
            p = min(rim, key=lambda q: math.dist(self.flat[q], corner))
            if math.dist(self.flat[p], corner) < step:
                self.flat[p] = corner
        self.verts, self.where, self.faces, self.uvs = [], [], [], []
        ids = {}

        def vert(p, side):
            x, z = self.flat[p]
            sewn = back is not None and p in rim and not (open_at and open_at(x, z))
            key = (p, 0 if back is None or sewn else side)
            if key not in ids:
                ids[key] = len(self.verts)
                y = 0.0 if key[1] == 0 else -gap * side
                self.verts.append(Vector((x, y, z)))
                self.where.append((x, z))
            return ids[key]
        for i, j in cells:
            c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            self.faces.append([vert(p, 1) for p in c])                          # seen from -y
            self.uvs.append([uv(front, *self.flat[p]) for p in c])
            if back:
                self.faces.append([vert(p, -1) for p in reversed(c)])
                self.uvs.append([uv(back, -self.flat[p][0], self.flat[p][1]) for p in reversed(c)])
        self.part = lambda x, z: (part(x, z) if part else None) or (0.0, 0.0)
        self.box = box_of(front)


def settings(cloth, stuff, thick):
    mass, tension, shear, bending, damp = stuff
    s = cloth.settings
    s.quality = 8
    s.mass = mass
    s.air_damping = damp
    s.tension_stiffness = s.compression_stiffness = tension
    s.shear_stiffness = shear
    s.bending_stiffness = bending
    s.tension_damping = s.compression_damping = s.shear_damping = 5.0
    s.bending_damping = 0.5
    c = cloth.collision_settings
    c.collision_quality = 3
    c.use_collision = True
    c.distance_min = 0.004
    c.use_self_collision = thick > 0.0
    c.self_distance_min = max(thick, 0.001)


def drape(name, cut, stuff, pins, frames=90, closer=0.04, thick=0.005, start=None, target=None, stir=2.5, extras=()):
    """Let a cut piece hang from `pins` ([x, z] on the flat piece). Returns the places of its corners when it is still.
    `closer`: how much less far apart the pegs are than the cloth is wide."""
    scene = bpy.context.scene
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)
    me = bpy.data.meshes.new(name + "_flat")
    me.from_pydata([start(v, w) if start else v for v, w in zip(cut.verts, cut.where)], [], cut.faces)
    ob = bpy.data.objects.new(name + "_flat", me)
    scene.collection.objects.link(ob)
    ob.shape_key_add(name="Basis", from_mix=False)
    key = ob.shape_key_add(name="pegged", from_mix=False)
    held = []
    for i, (x, z) in enumerate(cut.where):
        to = target(cut.verts[i], (x, z)) if target else None
        if target is None and any(math.hypot(x - px, z - pz) < r for px, pz, r in pins):
            to = Vector((x * (1.0 - closer), 0.0, 0.0 if z > -0.03 else z))
        if to is not None:
            held.append(i)
            key.data[i].co = to
    group = ob.vertex_groups.new(name="pin")
    group.add(held, 1.0, "REPLACE")
    key.value = 0.0
    key.keyframe_insert("value", frame=1)
    key.value = 1.0
    key.keyframe_insert("value", frame=24)
    mod = ob.modifiers.new("Cloth", "CLOTH")
    settings(mod, stuff, thick)
    mod.settings.vertex_group_mass = "pin"
    mod.point_cache.frame_start, mod.point_cache.frame_end = 1, frames
    scene.frame_start, scene.frame_end = 1, frames
    air = None
    if stir:                                                                    # a breath of air while it falls: nothing hangs like a drawing
        bpy.ops.object.effector_add(type="TURBULENCE", location=(0.3, -0.5, -0.4))
        air = bpy.context.object
        air.field.size, air.field.noise = 0.5, 1.0
        air.field.seed = sum(map(ord, name)) % 97 + 1
        for f, v in ((1, stir), (int(frames * 0.45), stir), (int(frames * 0.7), 0.0)):
            air.field.strength = v
            air.field.keyframe_insert("strength", frame=f)
    for f in range(1, frames + 1):
        scene.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    done = ob.evaluated_get(dg).to_mesh()
    out = [v.co.copy() for v in done.vertices]
    ob.evaluated_get(dg).to_mesh_clear()
    for o in (ob, air, *extras):
        if o:
            bpy.data.objects.remove(o, do_unlink=True)
    scene.frame_set(1)
    return out


# --- Making a mesh of it --------------------------------------------------------------------------------

class Build:
    """Collects faces with their UVs and colours, and makes an object."""

    def __init__(self, name):
        self.name = name
        self.v, self.f, self.uv, self.flat, self.part = [], [], [], [], []

    def cloth(self, cut, places, move=Matrix()):
        base = len(self.v)
        x0, z0, x1, z1 = cut.box
        for p, (x, z) in zip(places, cut.where):
            self.v.append(move @ p)
            self.part.append(cut.part(x, z))
            self.flat.append(((x - x0) / (x1 - x0), (z0 - z) / (z0 - z1)))
        for f, u in zip(cut.faces, cut.uvs):
            self.f.append([base + i for i in f])
            self.uv.append(u)

    def face(self, pts, uvs, part=(0.0, 0.0), flat=None):
        base = len(self.v)
        self.v += [Vector(p) for p in pts]
        self.part += part if isinstance(part, list) else [part] * len(pts)
        self.flat += flat or [(0.0, 0.0)] * len(pts)
        self.f.append(list(range(base, base + len(pts))))
        self.uv.append(uvs)

    def box(self, lo, hi, patch="wood", turn=Matrix(), taper=1.0):
        (x0, y0, z0), (x1, y1, z1) = lo, hi
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        c = []
        for z, k in ((z0, taper), (z1, 1.0)):
            for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)):
                c.append(turn @ Vector((cx + (x - cx) * k, cy + (y - cy) * k, z)))
        u = [uv_plain(patch, *p) for p in ((0, 1), (0.3, 1), (0.3, 0), (0, 0))]
        for q in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (3, 2, 1, 0), (4, 5, 6, 7)):
            self.face([c[i] for i in q], u)

    def tube(self, pts, r, patch="rope", n=6, caps=False, lay=False):
        """`lay`: the whole patch on every stretch of it, for the twist of a rope."""
        pts = [Vector(p) for p in pts]
        rings, along = [], [0.0]
        for a, b in zip(pts, pts[1:]):
            along.append(along[-1] + (b - a).length)
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            side = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
            up = side.cross(d)
            rings.append([p + (side * math.cos(k * TAU / n) + up * math.sin(k * TAU / n)) * r for k in range(n)])
        for i in range(len(rings) - 1):
            for k in range(n):
                j = (k + 1) % n
                v0, v1 = (0.0, 1.0) if lay else (along[i] / max(along[-1], 1e-6), along[i + 1] / max(along[-1], 1e-6))
                self.face([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]],
                          [uv_plain(patch, k / n, v0), uv_plain(patch, (k + 1) / n, v0), uv_plain(patch, (k + 1) / n, v1), uv_plain(patch, k / n, v1)])
        if caps:
            for ring, turn in ((rings[0], True), (rings[-1], False)):
                self.face(list(reversed(ring)) if turn else ring, [uv_plain(patch, 0.5, 0.5)] * n)

    def peg(self, x, z=0.0, lean=0.0):
        """A clothes peg astride the line."""
        t = Matrix.Translation((x, 0, z)) @ Matrix.Rotation(lean, 4, "Y")
        for s in (-1, 1):
            self.box((-0.0055, s * 0.0065 - 0.0035, -0.052), (0.0055, s * 0.0065 + 0.0035, 0.030), "wood", t @ Matrix.Rotation(s * 0.05, 4, "X"))
        self.tube([t @ Vector((-0.007, 0, 0.004)), t @ Vector((0.007, 0, 0.004))], 0.0045, "metal", 5)

    def make(self, sky=True, weld=False):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        first, second = me.uv_layers.new(name="UVMap"), me.uv_layers.new(name="flat")
        for poly, us in zip(me.polygons, self.uv):
            poly.use_smooth = True
            for li, u in zip(poly.loop_indices, us):
                first.data[li].uv = u
                second.data[li].uv = self.flat[me.loops[li].vertex_index]
        me.uv_layers.active = first
        light = self._sky(me) if sky else [1.0] * len(self.v)
        col = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i in range(len(self.v)):
            col.data[i].color = (light[i], self.part[i][0], self.part[i][1], 1.0)
        me.color_attributes.active_color = col
        me.color_attributes.render_color_index = me.color_attributes.active_color_index
        me.materials.append(material())
        me.validate()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob

    def _sky(self, me):
        """How open each corner is, from whichever side is the more open: folds are dark at the bottom."""
        bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons])
        rng = random.Random(3)
        ways = []
        for i in range(40):
            z = 1 - 2 * (i + 0.5) / 40
            a = i * 2.399963
            ways.append(Vector((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z)))
        out = []
        for v in me.vertices:
            best = 0.0
            for s in (1, -1):
                n = v.normal * s
                free = total = 0.0
                for w in ways:
                    d = w.dot(n)
                    if d > 0.05:
                        total += d
                        hit = bvh.ray_cast(v.co + n * 0.003 + w * 0.002, w, 0.30)
                        free += d * (1.0 if hit[0] is None else min(1.0, hit[3] / 0.30) ** 0.7 * 0.8)
                best = max(best, free / max(total, 1e-6))
            out.append(min(1.0, 0.25 + 0.80 * best) - rng.random() * 0.01)
        # a little softer
        ring = [[] for _ in out]
        for e in me.edges:
            a, b = e.vertices
            ring[a].append(b)
            ring[b].append(a)
        return [(out[i] * 2 + sum(out[j] for j in r)) / (2 + len(r)) for i, r in enumerate(ring)]


# --- The washing ------------------------------------------------------------------------------------------

def limb(root, way, length, green, wide=0.11):
    """Says of a place on the flat piece how far along a sleeve it is."""
    n = math.hypot(*way)
    ax, az = way[0] / n, way[1] / n

    def at(x, z):
        dx, dz = abs(x) - root[0], z - root[1]
        along, off = dx * ax + dz * az, abs(-dx * az + dz * ax)
        if along > 0.0 and off < wide + 0.03:
            return (green if x > 0 else green + 0.33, min(1.0, along / length))
        return None
    return at


def parts(*limbs):
    def at(x, z):
        for one in limbs:
            hit = one(x, z)
            if hit:
                return hit
        return (0.0, 0.0)
    return at


def near_end(a, b, r):
    """Is this place on the edge between a and b (the open end of a sleeve), on either side of the middle?"""
    def at(x, z):
        x = abs(x)
        dx, dz = b[0] - a[0], b[1] - a[1]
        t = ((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz)
        return -0.02 < t < 1.02 and math.hypot(a[0] + dx * t - x, a[1] + dz * t - z) < r
    return at


def any_of(*tests):
    return lambda x, z: any(t(x, z) for t in tests)


def garment(name, outline, front, back, stuff, pegs, open_at, part=None, step=0.028, frames=90, closer=0.05, stir=2.5, start=None, thick=0.005):
    cut = Cut(outline, step, front, back, open_at, part=part)
    places = drape(name, cut, stuff, [(x, 0.0, step * 0.95) for x in pegs], frames, closer, stir=stir, start=start, thick=thick)
    b = Build(name)
    b.cloth(cut, places)
    for i, x in enumerate(pegs):
        b.peg(x * (1.0 - closer), lean=(-1) ** i * 0.09)
    return b.make()


def shirt(name, front, back):
    o, i = OUTLINES["shirt"][6], OUTLINES["shirt"][7]
    return garment(name, "shirt", front, back, COTTON, (-0.222, 0.222),
                   any_of(lambda x, z: z > -0.10, near_end(o, i, 0.004), lambda x, z: abs(x) < 0.082 and z < -0.78),
                   limb((0.255, -0.60), (0.5, -0.866), 0.60, 0.33))


def tee(name, front, back):
    o, i = OUTLINES["tee"][3], OUTLINES["tee"][4]
    return garment(name, "tee", front, back, COTTON, (-0.225, 0.225), any_of(lambda x, z: z > -0.004, near_end(o, i, 0.004), lambda x, z: abs(x) < 0.088 and z < -0.65),
                   limb((0.25, -0.57), (0.8, -0.6), 0.16, 0.33), closer=0.07)


def suit(name="suit"):
    pts = OUTLINES["suit"]
    o, i = pts[4], pts[5]
    arm = limb((0.215, -0.09), (0.36, -0.933), 0.56, 0.33, 0.07)

    def leg(x, z):
        return (0.20 if x > 0 else 0.53, min(1.0, (-z - 0.80) / 0.70)) if z < -0.80 else None
    return garment(name, "suit", "suit_front", "suit_back", COTTON, (-0.165, 0.165),
                   any_of(lambda x, z: z > -0.08 and abs(x) < 0.075, near_end(o, i, 0.004), lambda x, z: z < -1.497), parts(arm, leg), frames=130, stir=1.3)


def jeans(name="jeans"):
    def leg(x, z):
        return (0.33 if x > 0 else 0.66, min(1.0, (-z - 0.30) / 0.74)) if z < -0.30 else None
    return garment(name, "jeans", "jeans_front", "jeans_back", DENIM, (-0.188, 0.188), any_of(lambda x, z: z > -0.014, lambda x, z: z < -1.036), parts(leg), closer=0.10, frames=170, stir=1.2)


def gown(name="gown"):
    pts = OUTLINES["gown"]
    o, i = pts[5], pts[6]
    arm = limb((0.21, -0.10), (0.34, -0.94), 0.50, 0.33, 0.085)

    def bell(v, w):
        """It starts out round, not flat: the skirt falls in folds."""
        x, z = w
        if z > -0.24 or arm(x, z) and abs(x) > 0.235 and z > -0.62:
            return v
        k = min(1.0, (-z - 0.24) / 0.6)
        half = 0.222 + (-z - 0.235) * 0.137
        t = max(-1.0, min(1.0, x / half))
        deep = 0.125 * k * math.sqrt(1.0 - t * t)
        return Vector((x * (1.0 - 0.12 * k), (-1 if v.y < 0 else 1) * deep + v.y, z))
    return garment(name, "gown", "gown_front", "gown_back", LINEN, (-0.168, 0.168),
                   any_of(lambda x, z: z > -0.125 and abs(x) < 0.094, near_end(o, i, 0.004), lambda x, z: z < -1.27),
                   arm, frames=140, closer=0.05, stir=0.5, start=bell)


def single(name, outline, front, stuff, pegs, step, closer=0.06, frames=90, stir=3.0):
    cut = Cut(outline, step, front)
    places = drape(name, cut, stuff, [(x, 0.0, step * 0.95) for x in pegs], frames, closer, stir=stir)
    b = Build(name)
    b.cloth(cut, places)
    for i, x in enumerate(pegs):
        b.peg(x * (1.0 - closer), lean=(-1) ** i * 0.08)
    return b.make()


def pillow(name="pillow"):
    return garment(name, "pillow", "pillow", "pillow", COTTON, (-0.23, 0.23), lambda x, z: z < -0.728, step=0.034, closer=0.06)


def socks(name="socks"):
    b = Build(name)
    for k, (piece, x, turn, lift) in enumerate((("sock_a", -0.33, 0.25, 0.0), ("sock_a", -0.18, -0.3, 0.004), ("sock_b", -0.02, 0.1, 0.0),
                                                ("sock_d", 0.15, -0.2, 0.002), ("sock_c", 0.32, 0.35, 0.0))):
        cut = Cut("sock", 0.018, piece, piece, lambda x_, z_: z_ > -0.002)
        places = drape(f"sock{k}", cut, COTTON, [(-0.03, 0.0, 0.016), (0.03, 0.0, 0.016)], 60, 0.55, thick=0.004, stir=3.0)
        b.cloth(cut, places, Matrix.Translation((x, 0, lift)) @ Matrix.Rotation(turn, 4, "Z"))
        b.peg(x, lift, (-1) ** k * 0.12)
    return b.make()


# --- The ghost ----------------------------------------------------------------------------------------------

HEAD, CORD = 0.112, 0.62


def ghost(name="ghost"):
    """An old sheet over a ball, tied at the neck, on a cord. The origin is where the cord is tied to the branch."""
    top = -CORD
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=HEAD, location=(0, 0, top - HEAD - 0.004))
    ball = bpy.context.object
    ball.modifiers.new("Collision", "COLLISION")
    ball.collision.thickness_outer = 0.004
    ball.collision.cloth_friction = 12.0
    cut = Cut("ghost", 0.0275, "ghost")
    cut.part = lambda x, z: (0.5 + 0.5 * math.atan2(z, x) / math.pi, max(0.0, min(1.0, (math.hypot(x, z) - 0.29) / 0.55)))
    neck = top - 2.0 * HEAD - 0.012

    def lying(v, w):
        return Vector((w[0], w[1], top + 0.002))

    def held(v, w):
        r = math.hypot(*w)
        if r < 0.030:
            return Vector((w[0], w[1], top))
        if 0.268 < r < 0.300:
            a = math.atan2(w[1], w[0])
            fold = 0.024 + 0.017 * (0.5 + 0.5 * math.cos(a * 13.0 + 1.5 * math.sin(a * 2.0)))
            return Vector((math.cos(a) * fold, math.sin(a) * fold, neck - (r - 0.284)))
        return None
    # lying, the front (-Y) is where the face was painted: x to the right, z of the piece to the back
    cut.faces = [list(f) for f in cut.faces]
    places = drape(name, cut, (0.26, 14.0, 6.0, 0.12, 0.8), [], 130, thick=0.004, start=lying, target=held, stir=1.6, extras=(ball,))
    b = Build(name)
    b.cloth(cut, places)
    b.tube([(0.030 * math.cos(a), 0.030 * math.sin(a), neck + 0.004 * math.sin(a)) for a in [i * TAU / 12 for i in range(13)]], 0.0055, "rope", 5)
    b.tube([(0.004, 0.0, 0.0), (0.0, 0.002, top * 0.5), (0.0, 0.0, top + 0.004)], 0.0035, "rope", 5)
    b.tube([(0.028, -0.012, neck), (0.040, -0.024, neck - 0.05), (0.034, -0.030, neck - 0.13)], 0.0035, "rope", 4)
    return b.make()


# --- The flag -------------------------------------------------------------------------------------------------

STAFF, LEAN = 1.72, math.radians(43)                         # how long the staff is, and how far from upright


def flag(name="flag"):
    """The staff's foot is the origin; it leans out over -Y. The flag as it hangs when there is no wind."""
    way = Vector((0, -math.sin(LEAN), math.cos(LEAN)))
    tip = way * (STAFF - 0.05)
    cut = Cut("flag", 0.0405, "flag")
    side = Vector((1, 0, 0))

    def out(v, w):
        return tip + way * w[1] + side * (w[0] + 0.018)

    def held(v, w):
        return tip + way * w[1] + side * 0.018 if w[0] < 0.02 else None
    places = drape(name, cut, (0.22, 14.0, 7.0, 0.16, 1.2), [], 150, thick=0.006, start=out, target=held, stir=2.0)
    b = Build(name)
    b.cloth(cut, places)
    ob = b.make()
    s = Build(name + "_staff")
    s.tube([way * -0.03, way * 0.6, way * 1.2, way * STAFF], 0.0125, "wood", 8, True)
    s.tube([way * STAFF, way * (STAFF + 0.012), way * (STAFF + 0.028), way * (STAFF + 0.044), way * (STAFF + 0.052)], 0.017, "brass", 8, True)
    s.box((-0.035, -0.006, -0.075), (0.035, 0.006, 0.075), "metal")
    s.tube([way * -0.02, way * 0.11], 0.019, "metal", 8)
    s.make(sky=False)
    return ob


# --- Chimes and ribbons -------------------------------------------------------------------------------------------

TUBES = (0.400, 0.352, 0.312, 0.280, 0.248)


def chimes():
    """Five tubes round a clapper. Every part hangs from its own origin, where its thread is tied."""
    disc = -0.115
    b = Build("chimes_top")
    n = 18
    for z0, z1, r in ((disc, disc + 0.016, 0.062),):
        ring = [(r * math.cos(i * TAU / n), r * math.sin(i * TAU / n)) for i in range(n)]
        for i in range(n):
            j = (i + 1) % n
            b.face([(*ring[i], z0), (*ring[j], z0), (*ring[j], z1), (*ring[i], z1)], [uv_plain("wood", u, v) for u, v in ((i / n, 0), ((i + 1) / n, 0), ((i + 1) / n, 0.2), (i / n, 0.2))])
        b.face([(*p, z1) for p in ring], [uv_plain("wood", 0.5 + 0.5 * p[0] / r, 0.5 + 0.5 * p[1] / r) for p in ring])
        b.face([(*p, z0) for p in reversed(ring)], [uv_plain("wood", 0.5 + 0.5 * p[0] / r, 0.5 + 0.5 * p[1] / r) for p in reversed(ring)])
    for i in range(3):
        a = i * TAU / 3
        b.tube([(0.052 * math.cos(a), 0.052 * math.sin(a), disc + 0.014), (0, 0, -0.012)], 0.0016, "rope", 4)
    b.tube([(0.010 * math.cos(a), 0, 0.010 * math.sin(a) - 0.004) for a in [i * TAU / 10 for i in range(11)]], 0.0018, "brass", 5)
    b.make(sky=False)
    for k, long in enumerate(TUBES):
        t = Build(f"chimes_tube_{k}")
        t.tube([(0, 0, 0), (0, 0, -0.045)], 0.0012, "rope", 4)
        t.tube([(0, 0, -0.040), (0, 0, -0.040 - long * 0.5), (0, 0, -0.040 - long)], 0.0105, "metal", 10, True)
        t.make(sky=False)
    c = Build("chimes_sail")
    c.tube([(0, 0, 0), (0, 0, -0.56)], 0.0013, "rope", 4)
    ring = [(0.024 * math.cos(i * TAU / 14), 0.024 * math.sin(i * TAU / 14)) for i in range(14)]
    for i in range(14):
        j = (i + 1) % 14
        c.face([(*ring[i], -0.215), (*ring[j], -0.215), (*ring[j], -0.198), (*ring[i], -0.198)], [uv_plain("wood", u, v) for u, v in ((i / 14, 0), ((i + 1) / 14, 0), ((i + 1) / 14, 0.2), (i / 14, 0.2))])
    c.face([(*p, -0.198) for p in ring], [uv_plain("wood", 0.5 + p[0] * 20, 0.5 + p[1] * 20) for p in ring])
    c.face([(*p, -0.215) for p in reversed(ring)], [uv_plain("wood", 0.5 + p[0] * 20, 0.5 + p[1] * 20) for p in reversed(ring)])
    leaf = [(0.0, -0.540), (0.034, -0.585), (0.040, -0.630), (0.0, -0.700), (-0.040, -0.630), (-0.034, -0.585)]
    for s in (1, -1):
        pts = leaf if s > 0 else list(reversed(leaf))
        c.face([(x, -0.003 * s, z) for x, z in reversed(pts)], [uv_plain("wood", 0.5 + x * 9, (-z - 0.54) * 5) for x, z in reversed(pts)])
    c.make(sky=False)


def ribbon(name="ribbon"):
    """Round a trunk 14 cm thick in the radius, tied in a bow in front, with two tails. The origin is in the middle of the trunk."""
    b = Build(name)
    r, wide = 0.140, 0.055
    n = 24
    at = lambda u, v: uv("ribbon", 0.6 * u, -wide * v)
    for i in range(n):
        a, c = i * TAU / n, (i + 1) * TAU / n
        q = lambda t, z: (r * math.cos(t), r * math.sin(t), z + 0.004 * math.sin(t * 5))
        b.face([q(a, -wide / 2), q(c, -wide / 2), q(c, wide / 2), q(a, wide / 2)], [at(i / n, 1), at((i + 1) / n, 1), at((i + 1) / n, 0), at(i / n, 0)])

    def strip(points, green, limp=True, twist=None):
        """points: the middle line with the way across it: [(p, across)…]"""
        rows = [(Vector(p), Vector(w)) for p, w in points]
        m = len(rows) - 1
        for i in range(m):
            (p, w), (q, x) = rows[i], rows[i + 1]
            s, t = i / m, (i + 1) / m
            part = [(green, s if limp else 0.0)] * 2 + [(green, t if limp else 0.0)] * 2
            b.face([p - w, p + w, q + x, q - x], [at(s, 1), at(s, 0), at(t, 0), at(t, 1)], part)
    front = -r - 0.008
    for s, green in ((-1, 0.2), (1, 0.7)):                                       # the loops
        pts = []
        for i in range(13):
            a = i / 12 * TAU
            x = s * (0.066 - 0.066 * math.cos(a))
            z = 0.030 * math.sin(a) * (1.0 + 0.2 * math.cos(a)) - 0.10 * abs(x) + 0.004
            half = wide * (0.22 + 0.30 * math.sin(a / 2) ** 2)
            pts.append(((x, front - 0.012 - 0.010 * math.sin(a / 2), z), (0, -half * 0.55, half * 0.85)))
        strip(pts, green, False)
    for s, long, green in ((-1, 0.43, 0.15), (1, 0.36, 0.65)):                   # the tails
        pts = []
        for i in range(13):
            t = i / 12
            half = wide * (0.20 + 0.30 * min(1.0, t * 3.0))
            sway = 0.012 * math.sin(t * 7.0 + s)
            pts.append(((s * (0.012 + 0.055 * t ** 0.8) + sway, front - 0.010 - 0.022 * math.sin(t * 3.1), -0.006 - long * t), (half, 0.006 * math.sin(t * 9 + s * 2), 0.0)))
        strip(pts, green)
    b.box((-0.014, front - 0.028, -0.017), (0.014, front, 0.017), "wood")
    knot = b.uv[-6:]
    for u in knot:                                                               # the knot is of the same stuff
        u[:] = [at(0.4, 0.3), at(0.5, 0.3), at(0.5, 0.8), at(0.4, 0.8)]
    return b.make(sky=False)


# --- A tyre on a rope ---------------------------------------------------------------------------------------------

ROPE = 2.06                                                 # metres from the branch to the top of the tyre


def tyre(name="tyre"):
    """It hangs with its hole to the road; the origin is under the branch. The turns round the branch are a piece of their own."""
    b = Build(name)
    n = 48
    side = [(0.192, 0.068), (0.206, 0.084), (0.238, 0.099), (0.272, 0.097), (0.298, 0.084)]                # (radius, how far out) from the bead to the shoulder
    tread = [(0.311, 0.070), (0.315, 0.047), (0.307, 0.045), (0.307, 0.037), (0.317, 0.035), (0.318, 0.006), (0.310, 0.004)]
    inside = [(0.194, 0.062), (0.216, 0.080), (0.264, 0.086), (0.293, 0.064), (0.300, 0.0)]
    half = side + tread
    ring = [(r, -y) for r, y in half] + [(r, y) for r, y in reversed(half)] + [(r, y) for r, y in inside] + [(r, -y) for r, y in reversed(inside[:-1])]
    outside = 2 * len(half)
    for i in range(n):
        a = i * TAU / n
        for k, (r, y) in enumerate(ring):
            if k < outside and 0.29 < r < 0.312 and abs(y) > 0.06 and i % 2:                              # the notches in the shoulders
                r -= 0.009
            b.v.append(Vector((0.975 * r * math.sin(a), y, -ROPE - 0.329 + 1.035 * r * math.cos(a))))      # its own weight makes it a little longer than wide
            b.part.append((0.0, 0.0))
            b.flat.append((0.0, 0.0))
    m = len(ring)
    for i in range(n):
        j = (i + 1) % n
        for k in range(m):
            q = (k + 1) % m
            lo, hi = sorted((min(k, outside - 1 - k), min(q, outside - 1 - q))) if q < outside else (9, 9)
            if k < outside and q < outside and hi < len(side):                                             # a sidewall, with its lettering: read from outside
                near = k < len(side)
                u0, u1 = (i / n, (i + 1) / n) if near else (1 - i / n, 1 - (i + 1) / n)
                v = lambda c: 1.0 - min(c, outside - 1 - c) / (len(side) - 1)
                us = [uv_plain("sidewall", u0, v(k)), uv_plain("sidewall", u1, v(k)), uv_plain("sidewall", u1, v(q)), uv_plain("sidewall", u0, v(q))]
            else:
                us = [uv_plain("rubber", *c) for c in ((0, k / m), (1, k / m), (1, (k + 1) / m), (0, (k + 1) / m))]
            b.f.append([i * m + k, j * m + k, j * m + q, i * m + q])
            b.uv.append(us)
    knot = -ROPE + 0.115
    cuts = 11
    b.tube([(0, 0, knot * i / cuts) for i in range(cuts + 1)], 0.0115, "rope", 7, lay=True)
    loop = [(0, 0, knot), (0, 0.055, -ROPE + 0.045), (0, 0.104, -ROPE - 0.020), (0, 0.114, -ROPE - 0.080), (0, 0.075, -ROPE - 0.137), (0, 0, -ROPE - 0.150)]
    loop += [(0, -y, z) for _, y, z in reversed(loop[:-1])]
    b.tube(loop, 0.0115, "rope", 7, lay=True)
    for z, tilt, r in ((0.0, 0.35, 0.019), (0.020, -0.4, 0.020), (0.041, 0.2, 0.017)):                      # the knot, and what was left over
        b.tube([(r * math.cos(t), r * math.sin(t), knot + z + r * tilt * math.sin(t)) for t in [c * TAU / 9 for c in range(10)]], 0.0115, "rope", 6, lay=True)
    b.tube([(0.012, 0, knot + 0.012), (0.045, -0.012, knot - 0.004), (0.060, -0.016, knot - 0.060), (0.056, -0.013, knot - 0.125)], 0.0105, "rope", 6, True, True)
    ob = b.make()
    h = Build(name + "_hitch")
    for t in range(3):                                                                                     # round a branch 10 cm thick that runs along X; the game makes it fit
        h.tube([(-0.028 + 0.023 * (t + c / 14), 0.061 * math.sin(c * TAU / 14), 0.050 - 0.061 * math.cos(c * TAU / 14)) for c in range(15)], 0.0115, "rope", 6, lay=True)
    h.make(sky=False)
    return ob


# --- All of it ------------------------------------------------------------------------------------------------------

ALL = {
    "shirt": lambda: shirt("shirt", "shirt_front", "shirt_back"), "shirt_blue": lambda: shirt("shirt_blue", "blue_front", "blue_back"),
    "tee": lambda: tee("tee", "tee_front", "tee_back"), "suit": suit, "jeans": jeans, "gown": gown, "pillow": pillow, "socks": socks,
    "towel_a": lambda: single("towel_a", "towel", "towel_a", TERRY, (-0.29, 0.29), 0.045, 0.09),
    "towel_b": lambda: single("towel_b", "towel", "towel_b", TERRY, (-0.29, 0.29), 0.045, 0.05),
    "cloth": lambda: single("cloth", "cloth", "cloth", LINEN, (-0.48, 0.0, 0.48), 0.040, 0.10),
    "sheet": lambda: single("sheet", "sheet", "sheet", LINEN, (-0.85, -0.30, 0.30, 0.85), 0.050, 0.07, 100),
    "ghost": ghost, "flag": flag, "chimes": chimes, "ribbon": ribbon, "tyre": tyre,
}


def picture(path, names):
    """All of them in a row, to look at."""
    scene = bpy.context.scene
    obs = [o for o in scene.objects if o.type == "MESH"]
    x = 0.0
    for o in obs:
        if o.name.startswith("chimes_") and o.name != "chimes_top":
            continue
        o.location.x = x + 0.6
        x += 1.2 if not o.name.startswith(("sheet", "flag")) else 1.9
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle = 3.2, 0.03
    sun.rotation_euler = (0.9, 0.2, 0.5)
    scene.collection.objects.link(sun)
    scene.world = scene.world or bpy.data.worlds.new("w")
    scene.world.use_nodes = True
    next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.30, 0.35, 0.42, 1)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type, cam.data.ortho_scale = "ORTHO", x
    cam.location, cam.rotation_euler = (x / 2, -8, 0.6 if "flag" in names else -0.72), (math.pi / 2, 0, 0)
    if "tyre" in names:                                      # from the corner, or its tread is not seen
        cam.data.ortho_scale = 1.15
        cam.location, cam.rotation_euler = (0.6 + 8 * math.sin(0.55), -8 * math.cos(0.55), -2.25), (math.pi / 2, 0, 0.55)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1800, max(300, int(1800 * 1.9 / x)) if "tyre" not in names else 1700
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_homefile(use_empty=True)
    with bpy.context.temp_override(window=bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None):
        for name in ONLY or ALL:
            ALL[name]()
            print("MADE", name, flush=True)
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH"}
    print("TRIANGLES", tris)
    if ONLY:
        picture(str(ROOT / ".scratch/wind.png"), ONLY)
        return
    bpy.ops.export_scene.gltf(filepath=str(OUT / "wind.glb"), export_format="GLB", export_yup=True, export_apply=True, export_materials="PLACEHOLDER",
                              export_vertex_color="ACTIVE", export_tangents=False, export_animations=False)
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "wind.blend"), compress=True, relative_remap=True)
    print("SAVED", (OUT / "wind.glb").stat().st_size // 1024, "KB")


main()
