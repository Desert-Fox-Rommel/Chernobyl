"""Build the town's pets: dogs and cats that people have modelled or scanned, and share.

    projects/09-nature/fetch.sh                             # the source models, into assets/cache/animals
    blender -b --python projects/09-nature/pets.py          # all of them
    blender -b --python projects/09-nature/pets.py -- dog_terrier cat_tuxedo

animals.py makes the wild ones, and has the tools both use. The pets keep the coat
their makers gave them: a model is brought to its size in metres, thinned out for
the game, and its picture is taken anew from the full model. Then it gets the common
skeleton (beast.py) and the clips of a dog or of a cat. Those are written once and
fit themselves to every body: strides go by the length of the legs, and a dog that
sits or lies is let down until its skin touches the ground.

The sleepers are photographs in the round of real cats and dogs that did not mind
being walked round with a camera. They are cut off what they lay on and stay as
they are; the game lets them breathe (the red of their vertex colours says where).

Who made which: game/assets/animals/CREDITS.md.
"""

import math
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import animals                                                                              # noqa: E402
from animals import LEGS, TROT, WALK, export, gait, join, linear, load, planted, save, srgb, thin   # noqa: E402
from beast import Frame, build, bump, parts, smooth, step, wave                             # noqa: E402

SIZE = 1024


# --- From somebody's model to one of ours ---------------------------------------------------------

def words(o):
    return " ".join([o.name, o.data.name] + [m.name for m in o.data.materials if m]).lower()


def sorted_out(meshes, drop=(), eyes=("eye",)):
    """The meshes of the body and those of the eyes; what the game has no use for is thrown away."""
    body, eye = [], []
    for o in meshes:
        t = words(o)
        if any(w in t for w in drop):
            bpy.data.objects.remove(o)
        elif any(w in t for w in eyes):
            eye.append(o)
        else:
            body.append(o)
    return body, eye


def shaved(meshes, whisker):
    """Take out loose parts that whisker(vertices, middle, size) says are hairs."""
    for o in meshes:
        co = np.empty(len(o.data.vertices) * 3)
        o.data.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        gone = [v for p in parts(o.data) if whisker(len(p), co[p].mean(0), np.ptp(co[p], 0)) for v in p.tolist()]
        if gone:
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bm.verts.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[bm.verts[i] for i in gone], context="VERTS")
            bm.to_mesh(o.data)
            bm.free()


def copies(meshes):
    out = []
    for o in meshes:
        c = o.copy()
        c.data = o.data.copy()
        bpy.context.scene.collection.objects.link(c)
        out.append(c)
    return out


def one(meshes, name, faces, weld=3e-5):
    """One mesh of some, its pieces grown together again, and thinned."""
    o = join(meshes, name)
    o.data.attributes.remove(o.data.attributes["from"])
    bm = bmesh.new()
    bm.from_mesh(o.data)
    size = max(o.dimensions)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=size * weld)
    if weld > 1e-4:                                # pieces that faced this way and that
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    thin(o, faces)
    return o


def unwrap(o):
    """A layout of its own; the eyes (from = 1) in a corner, away from the fur."""
    me = o.data
    for k in list(me.uv_layers):
        me.uv_layers.remove(k)
    me.uv_layers.new(name="UVMap")
    kind = np.empty(len(me.polygons), np.int32)
    me.attributes["from"].data.foreach_get("value", kind)
    has_eyes = bool((kind == 1).any())
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    for chosen, corner, share in ((kind != 1, 0.06 if has_eyes else 0.0, 0.94 if has_eyes else 1.0), (kind == 1, 0.0, 0.05)):
        if not chosen.any():
            continue
        me = o.data
        bpy.context.tool_settings.mesh_select_mode = (False, False, True)
        me.vertices.foreach_set("select", np.zeros(len(me.vertices), bool))
        me.edges.foreach_set("select", np.zeros(len(me.edges), bool))
        me.polygons.foreach_set("select", chosen)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        me = o.data
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers["UVMap"].data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2)
        loops = np.concatenate([np.arange(p.loop_start, p.loop_start + p.loop_total) for p, c in zip(me.polygons, chosen) if c])
        uv[loops] = uv[loops] * share + (corner if share > 0.5 else 0.0)
        me.uv_layers["UVMap"].data.foreach_set("uv", uv.ravel())


def glowing(o):
    """Its base colour as light, so that the picture is of the paint alone."""
    for slot in o.material_slots:
        if slot.material is None:
            continue
        m = slot.material = slot.material.copy()
        tree = m.node_tree
        shader = next((n for n in tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
        light = tree.nodes.new("ShaderNodeEmission")
        if shader:
            colour = shader.inputs["Base Color"]
            if colour.is_linked:
                tree.links.new(colour.links[0].from_socket, light.inputs["Color"])
            else:
                light.inputs["Color"].default_value = colour.default_value
        else:                                          # a scan comes with the light of its day in the picture
            paint = next((n for n in tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
            if paint:
                tree.links.new(paint.outputs["Color"], light.inputs["Color"])
        tree.links.new(light.outputs[0], out.inputs["Surface"])


def photographed(o, high, size, reach):
    """The picture of `o` in its own layout, taken from the full models. Linear rows from the bottom."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 2
    sc.cycles.use_denoising = False
    im = bpy.data.images.new("bake", size, size, float_buffer=True)
    im.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new("bake")
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = im
    m.node_tree.nodes.active = node
    o.data.materials.clear()
    o.data.materials.append(m)
    o.data.polygons.foreach_set("material_index", np.zeros(len(o.data.polygons), np.int32))
    bpy.ops.object.select_all(action="DESELECT")
    for h in high:
        h.hide_render = False
        h.select_set(True)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.bake(type="EMIT", use_selected_to_active=True, cage_extrusion=reach, max_ray_distance=reach * 2.2, margin=10, use_clear=True)
    a = np.empty(size * size * 4, np.float32)
    im.pixels.foreach_get(a)
    bpy.data.images.remove(im)
    a = a.reshape(size, size, 4)
    c, there = a[..., :3].copy(), (a[..., 3] > 0.5) & (a[..., :3].max(-1) > 0)
    print("  picture: %.1f %% of the sheet covered" % (there.mean() * 100))
    for _ in range(24):                            # where a ray found nothing: the colour next to it
        if there.all():
            break
        total, count = np.zeros_like(c), np.zeros(there.shape, np.float32)
        for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            t = np.roll(there, d, ax)
            total += np.roll(c, d, ax) * t[..., None]
            count += t
        new = ~there & (count > 0)
        c[new] = total[new] / count[new][:, None]
        there |= new
    return c


def ours(name, key, height, turn, faces, eye_faces=260, drop=(), eyes=("eye",), size=SIZE, tone=None, tone_eye=None, level=0.0, eye_at=None, weld=3e-5, whisker=None):
    """Load a model and make it one of ours: one mesh with its own picture. Returns the mesh.
    eye_at: where the left eye is (x, y, z, radius) in a model that has them in one piece with the face."""
    meshes = load(key, height, math.radians(turn))
    if level:
        spin = Matrix.Rotation(math.radians(level), 4, "X")
        for o in meshes:
            o.data.transform(spin)
        low = min(v.co.z for o in meshes for v in o.data.vertices)
        for o in meshes:
            o.data.transform(Matrix.Translation((0, 0, -low)))
    body, eye = sorted_out(meshes, drop, eyes)
    if whisker:
        shaved(body, whisker)
    print("  body", [(words(o)[:30], len(o.data.polygons)) for o in body], "eyes", [len(o.data.polygons) for o in eye])
    high, high_eye = copies(body), copies(eye)
    for h in high + high_eye:
        glowing(h)
    o = one(body, name, faces, weld)
    if eye:
        o = join([o, one(eye, name + "_eye", eye_faces)], name)
    else:
        o = join([o], name)
    if eye_at:
        for i, p in enumerate(o.data.polygons):
            if math.dist((abs(p.center.x), p.center.y, p.center.z), eye_at[:3]) < eye_at[3]:
                o.data.attributes["from"].data[i].value = 1
        print("  eye faces", sum(d.value == 1 for d in o.data.attributes["from"].data))
    unwrap(o)
    for p in o.data.polygons:
        p.use_smooth = True
    img = photographed(o, high, size, height * 0.012)
    if high_eye:
        other = photographed(o, high_eye, size, height * 0.012)
        edge = int(size * 0.055)
        img[:edge, :edge] = other[:edge, :edge]
        if tone_eye:
            img[:edge, :edge] = tone_eye(img[:edge, :edge])
    if tone:
        keep = img[:int(size * 0.055), :int(size * 0.055)].copy()
        img = tone(img)
        if high_eye:
            img[:keep.shape[0], :keep.shape[1]] = keep
    save(name, img)
    for h in high + high_eye:
        bpy.data.objects.remove(h)
    o.data.materials.clear()
    for n in ("coat", "eye"):
        o.data.materials.append(bpy.data.materials.new(n))
    k = np.empty(len(o.data.polygons), np.int32)
    o.data.attributes["from"].data.foreach_get("value", k)
    o.data.polygons.foreach_set("material_index", (k == 1).astype(np.int32))
    return o


def grey(c):
    return c @ np.float32([0.30, 0.59, 0.11])


def toned(gain=1.0, colour=1.0, deep=1.0):
    """Lighter or darker, more or less colourful, deeper in the shadows."""
    def f(c):
        g = grey(c)[..., None]
        return np.clip((g + (c - g) * colour), 0, 1) ** deep * gain
    return f


# --- A body the clips fit themselves to ---------------------------------------------------------------

class Body:
    def __init__(self, o, J, voxel, leg, close=False):
        self.J = J
        self.rig = build(o, J, voxel, close)
        self.rig.stand(J["htip"][1], J["ftip"][1], J["htip"][2], J["ftip"][2])
        self.s = (J["hip"][2] - J["htip"][2]) / leg           # against the dog, or the cat, the clips were made with
        self.q = math.sqrt(self.s)                             # short legs go faster
        order = self.rig.order
        at = {b: i for i, b in enumerate(order)}
        n = len(o.data.vertices)
        self.v = np.ones((n, 4))
        co = np.empty(n * 3)
        o.data.vertices.foreach_get("co", co)
        self.v[:, :3] = co.reshape(-1, 3)
        self.w = np.zeros((n, len(order)))
        names = [g.name for g in o.vertex_groups]
        for v in o.data.vertices:
            for g in v.groups:
                self.w[v.index, at[names[g.group]]] = g.weight
        self.at = at

    def skin(self, fr, some=slice(None)):
        """Where the skin (or some of it) is in this frame."""
        pose, out, v = self.rig.pose(fr), 0.0, self.v[some]
        for b, i in self.at.items():
            w = self.w[some, i]
            if w.any():
                out = out + w[:, None] * (v @ np.array(pose[b] @ self.rig.rest[b].inverted()).T)[:, :3]
        return out

    def down(self, fr, *bones, to=0.0):
        """Let the body down (or up) until the skin of these bones touches the ground."""
        mine = self.w[:, [self.at[b] for b in self.at if b.split("_")[0] in bones]].sum(1) > 0.5
        fr.shift.z += to - float(np.percentile(self.skin(fr, mine)[:, 2], 0.6))

    def sit(self, fr, high=0.96, ahead=0.03, most=1.0):
        """Sit it down: the rump on the ground, the shoulders over the fore feet, the back as steep as that takes."""
        blade = Vector(self.J["blade"])
        low, top = 0.25, most
        for _ in range(14):
            lean = (low + top) / 2
            fr.turn = (-lean, fr.turn[1], fr.turn[2])
            fr.shift.z = 0.0
            self.down(fr, "hips", "thigh", "shin", "hock", "toes")
            if self.rig.where(self.rig.pose(fr), "blade_L", blade).z < blade.z * high:
                low = lean
            else:
                top = lean
        fr.shift.y += blade.y + ahead * self.s - self.rig.where(self.rig.pose(fr), "blade_L", blade).y
        print("  sits with its back at %d degrees" % math.degrees(lean))
        return lean

    def lay(self, fr, ways):
        """The tail, bone by bone: how steep each part goes (degrees, + up), and its turn to the left of the one before."""
        for b, (up, yaw) in zip(self.rig.tail, ways):
            fr.bend.pop(b, None)
            d = self.rig.pose(fr)[b].to_3x3() @ Vector((0, 1, 0))
            flat = max(math.hypot(d.y, d.z), 1e-4)
            to = math.asin(max(-1.0, min(1.0, math.sin(math.radians(up)) / flat)))
            now = math.atan2(d.z, d.y)
            if d.y < 0:
                to = math.pi - to
            fr.bend[b] = ((to - now + math.pi) % math.tau - math.pi, yaw, 0.0)

    def paws_down(self, fr):
        """The legs it lies on: turn the lower part of each until its foot rests on the ground."""
        for leg, (angles, lean) in list(fr.lie.items()):
            hind, side = leg.split("_")
            foot = ("hock_", "toes_") if hind == "hind" else ("wrist_", "hand_")
            mine = self.w[:, [self.at[n + side] for n in foot]].sum(1) > 0.5
            part = 1 if hind == "hind" else 2
            low, top = -30.0, 34.0
            for _ in range(9):
                more = (low + top) / 2
                fr.lie[leg] = (tuple(a + (more if i == part else 0.0) for i, a in enumerate(angles)), lean)
                z = float(np.percentile(self.skin(fr, mine)[:, 2], 2))
                if (z > 0.001) == (hind != "hind"):    # the forearm points ahead and goes down with more; the shin points back
                    low = more
                else:
                    top = more

    def tail_down(self, fr, *turns, thick=0.012, steep=68.0):
        """Let the tail hang to the ground and lie there, each part turned so much to the left of the one before."""
        ways = []
        for b, turn in zip(self.rig.tail, turns):
            fr.bend.pop(b, None)
            m = self.rig.pose(fr)[b]
            long = self.rig.arm.data.bones[b].length
            fall = max(-math.sin(math.radians(steep)), min(math.sin(math.radians(25)), (thick * self.s - m.translation.z) / long))
            ways.append((math.degrees(math.asin(fall)), turn))
            self.lay(fr, ways)

    def chin(self, fr, height, level=0.62):
        """Bend the neck until the chin lies on the ground, the head kept level."""
        low, top = 0.0, 2.6
        keep = dict(fr.bend)
        for _ in range(16):
            bend = (low + top) / 2
            fr.bend = dict(keep)
            fr.add(["neck", "neck2"], pitch=bend)
            fr.add(["head"], pitch=-bend * level)
            pose = self.rig.pose(fr)
            z = min(self.rig.where(pose, "head", (0, *self.J[n])).z for n in ("chin", "nose"))
            if z > height:
                low = bend
            else:
                top = bend
        return bend


# --- What dogs do --------------------------------------------------------------------------------------

def dog_clips(b, mouth=0.5, neck=0.0, tail=0.0, curl=0.0, ears=1.0, wag=1.0):
    """mouth: how far it may open. neck: its head higher (-) or lower than it was modelled. tail: carried so much
    higher than modelled, and curled. ears: how loose they are."""
    rig, s, q, J = b.rig, b.s, b.q, b.J
    tails = rig.tail

    def base(pant=0.0, t=0.0):
        fr = Frame()
        if "jaw" in b.at:
            fr.add(["jaw"], pitch=mouth * (0.42 * pant + 0.06 * pant * wave(t)))
        return fr

    def rear(fr, lift, side=0.0, bend=0.0):
        fr.add(tails, pitch=-(lift + tail), yaw=side)
        if len(tails) > 1:
            fr.add(tails[1:], pitch=-(bend + curl))

    def flop(fr, much, t, turns=2):
        fr.add(["ear_L", "ear_R"], pitch=-0.24 * much * ears * wave(t, turns, 0.1) - 0.10 * much * ears)

    def still(t):
        fr = base(0.35, t * 14)
        fr.shift = Vector((0, 0, 0.002 * s * wave(t, 4)))
        planted(fr, {"fore_R": (0.03 * s, 0, 0, 0), "hind_L": (0.05 * s, 0, 0, 0)})
        fr.add(["chest"], pitch=0.010 * wave(t, 4))
        fr.add(["neck", "neck2"], pitch=neck + 0.03 * wave(t), yaw=0.10 * wave(t, 1, 0.2))
        fr.add(["head"], pitch=-neck * 0.7, yaw=0.12 * wave(t, 1, 0.1))
        rear(fr, 0.0, 0.30 * wag * wave(t, 9) * (0.4 + 0.6 * bump(t, 0.2, 0.9)))
        return fr

    def seat():
        fr = base()
        for side, k in (("L", 1), ("R", -1)):
            fr.lie["hind_" + side] = ((164, -36, 176, 181), 9 * k)
            fr.feet["fore_" + side] = (0.02 * s, 0.0, 0.0, -0.006 * s * k)
        fr.add(["spine"], pitch=-0.10)
        fr.add(["chest"], pitch=0.18)
        lean = b.sit(fr)
        return fr, lean
    seated, lean = seat()

    def sit(t):
        fr = base(0.4, t * 14)
        fr.shift = seated.shift + Vector((0, 0, 0.002 * s * wave(t, 4)))
        fr.turn, fr.feet, fr.lie = seated.turn, dict(seated.feet), dict(seated.lie)
        fr.add(["spine"], pitch=-0.10)
        fr.add(["chest"], pitch=0.18 + 0.010 * wave(t, 4))
        up = lean - 0.08
        fr.add(["neck", "neck2"], pitch=up * 0.42 + neck * 0.5 + 0.03 * wave(t), yaw=0.16 * wave(t, 1, 0.15))
        fr.add(["head"], pitch=up * 0.58 - neck * 0.4, yaw=0.18 * wave(t, 1, 0.1), roll=0.12 * bump(t, 0.55, 0.8))
        going = wag * bump(t, 0.3, 0.95)
        b.tail_down(fr, 0.12, 0.45 * going * wave(t, 7), 0.30 * going * wave(t, 7, -0.1))
        return fr

    def flat(up):
        fr = base()
        fr.turn = (0.0, 0, 0.0 if up else 0.08)
        for side, k in (("L", 1), ("R", -1)):
            fr.lie["hind_" + side] = ((196, -22, 178, 180), 24 * k)
            fr.lie["fore_" + side] = ((-140, -20, 188, 181, 180), 5 * k)
        fr.add(["spine", "chest"], pitch=-0.10 if up else 0.05)
        b.down(fr, "hips", "spine", "chest", "thigh", "arm")
        b.paws_down(fr)
        return fr
    low, low_up = flat(False), flat(True)

    def lie(t):
        """Asleep, the chin on the ground."""
        fr = base()
        fr.shift = low.shift + Vector((0, 0, 0.004 * s * wave(t, 2)))
        fr.turn, fr.lie = low.turn, dict(low.lie)
        fr.add(["spine", "chest"], pitch=0.05 + 0.010 * wave(t, 2))
        b.chin(fr, 0.012 * s)
        fr.add(["neck", "neck2"], yaw=0.20)
        fr.add(["ear_L"], pitch=-0.3 * bump(t, 0.4, 0.46))
        b.tail_down(fr, 0.4, 0.5, 0.5)
        return fr

    def down(t):
        """Lying, the head up: it minds the street."""
        fr = base(0.55, t * 12)
        fr.shift = low_up.shift + Vector((0, 0, 0.003 * s * wave(t, 6)))
        fr.turn, fr.lie = low_up.turn, dict(low_up.lie)
        fr.add(["spine", "chest"], pitch=-0.10 + 0.008 * wave(t, 6))
        fr.add(["neck", "neck2"], pitch=0.02 + neck * 0.5 + 0.04 * wave(t), yaw=0.22 * wave(t, 1, 0.2))
        fr.add(["head"], pitch=0.06, yaw=0.20 * wave(t, 1, 0.12), roll=0.08 * bump(t, 0.6, 0.8))
        going = 0.3 * wag * wave(t, 6) * bump(t, 0.1, 0.5)
        b.tail_down(fr, 0.3, 0.25 + going, 0.25 + going)
        return fr

    def walk(t):
        fr = base(0.35, t * 3)
        gait(fr, t, WALK, 0.62, 0.36 * s, 0.055 * s, 0.45, 0.8, 0.75)
        fr.shift = Vector((0.007 * s * wave(t, 1, 0.1), 0, 0.006 * s * wave(t, 2, 0.05)))
        fr.turn = (0.012 * wave(t, 2, 0.3), 0.05 * wave(t, 1, 0.25), 0.03 * wave(t, 1, 0.1))
        fr.add(["spine", "chest"], yaw=-0.09 * wave(t, 1, 0.25))
        fr.add(["neck", "neck2"], pitch=0.10 + neck * 0.6 + 0.04 * wave(t, 2, 0.2))
        fr.add(["head"], pitch=-0.05 - neck * 0.4 - 0.03 * wave(t, 2, 0.25))
        rear(fr, 0.05, 0.16 * wave(t, 1, 0.4))
        flop(fr, 0.4, t)
        return fr

    def nose_down(bow):
        fr = base()
        for k in LEGS:
            fr.feet[k] = (0, 0, 0, 0)
        fr.shift = Vector((0, 0, -0.030 * s))
        fr.turn = (bow, 0, 0)
        fr.add(["spine", "chest"], pitch=0.28)
        return b.chin(fr, 0.022 * s, 0.30)
    for bow in np.arange(0.16, 0.52, 0.03):                # long legs and a short neck: the shoulders go down as well
        nosing = nose_down(bow)
        if nosing < 0.92:
            break
    print("  its nose to the ground: shoulders %.2f, neck %.2f" % (bow, nosing))

    def sniff(t):
        fr = base()
        gait(fr, t, WALK, 0.66, 0.24 * s, 0.035 * s, 0.40, 0.7, 0.7)
        fr.shift = Vector((0.006 * s * wave(t, 1, 0.1), 0, -0.030 * s + 0.004 * s * wave(t, 2)))
        fr.turn = (bow, 0.04 * wave(t, 1, 0.25), 0.02 * wave(t, 1))
        fr.add(["spine", "chest"], pitch=0.28, yaw=-0.08 * wave(t, 1, 0.25))
        fr.add(["neck", "neck2"], pitch=nosing + 0.03 * wave(t, 4), yaw=0.34 * wave(t))
        fr.add(["head"], pitch=-0.30 * nosing + 0.05 * wave(t, 5), yaw=0.10 * wave(t, 2))
        rear(fr, 0.15, 0.35 * wag * wave(t, 4))
        flop(fr, -0.6, t, 4)
        return fr

    def trot(t):
        fr = base(0.7, t * 2)
        gait(fr, t, TROT, 0.44, 0.40 * s, 0.085 * s, 0.55, 0.95, 0.9)
        fr.shift = Vector((0, 0, 0.016 * s * wave(t, 2, -0.02)))
        fr.turn = (0.0, 0.03 * wave(t, 1, 0.25), 0.02 * wave(t))
        fr.add(["spine", "chest"], yaw=-0.05 * wave(t, 1, 0.25))
        fr.add(["neck", "neck2"], pitch=0.04 + neck * 0.8 + 0.03 * wave(t, 2, 0.3))
        fr.add(["head"], pitch=-0.02 - neck * 0.6 - 0.03 * wave(t, 2, 0.35))
        rear(fr, 0.12, 0.12 * wave(t, 1, 0.3), 0.1)
        flop(fr, 1.0, t)
        return fr

    def run(t):
        fr = base(0.7, t)
        order = {"hind_L": 0.0, "hind_R": 0.09, "fore_L": 0.44, "fore_R": 0.56}
        gait(fr, t, order, 0.23, 0.62 * s, 0.13 * s, 0.7, 1.1, 1.0)
        up = bump(t, 0.16, 0.50)
        tuck = bump(t, 0.68, 1.12) + bump(t, -0.32, 0.12)
        fr.shift = Vector((0, 0, s * (0.05 * up - 0.04 * tuck - 0.02 * bump(t, 0.45, 0.8))))
        fr.turn = (-0.10 * bump(t, 0.05, 0.45) + 0.14 * bump(t, 0.42, 0.9) - 0.16 * tuck, 0, 0)
        fr.add(["spine", "chest"], pitch=0.46 * tuck - 0.16 * up)
        fr.add(["neck", "neck2"], pitch=0.22 - 0.28 * tuck + 0.12 * up)
        fr.add(["head"], pitch=-0.08 - 0.08 * tuck)
        rear(fr, -0.05 + 0.25 * wave(t, 1, 0.1))
        fr.add(["ear_L", "ear_R"], pitch=-0.45 * ears * (0.6 + 0.4 * wave(t, 1, 0.15)))
        return fr

    def bark(t):
        fr = still(0.0)
        a = bump(t, 0.10, 0.26) + bump(t, 0.36, 0.52) + 0.8 * bump(t, 0.70, 0.86)
        if "jaw" in b.at:
            fr.bend["jaw"] = (mouth * 0.75 * a, 0, 0)
        fr.shift = Vector((0, 0.020 * s * a, 0.012 * s * a))
        fr.add(["chest"], pitch=-0.05 * a)
        fr.add(["neck", "neck2"], pitch=-0.10 - 0.20 * a)
        fr.add(["head"], pitch=0.06 - 0.12 * a)
        fr.add(["ear_L", "ear_R"], pitch=-0.25 * ears * a)
        for n in tails:
            fr.bend.pop(n, None)
        rear(fr, 0.25, 0.10 * wave(t, 6), 0.15)
        return fr

    def shake(t):
        """The wet off its coat: a twist that runs from the head to the tail."""
        fr = base()
        a = math.sin(math.pi * t) ** 0.6
        planted(fr, {"fore_L": (-0.02 * s, 0, 0, 0.03 * s), "fore_R": (-0.02 * s, 0, 0, -0.03 * s), "hind_L": (0.02 * s, 0, 0, 0.03 * s), "hind_R": (0.02 * s, 0, 0, -0.03 * s)})
        fr.shift = Vector((0, 0, -0.025 * s * a))
        w = lambda d: wave(t, 9, -d)
        fr.turn = (0, 0, 0.16 * a * w(0.45))
        fr.add(["spine"], roll=0.20 * a * w(0.30))
        fr.add(["chest"], roll=0.26 * a * w(0.18))
        fr.add(["neck", "neck2"], pitch=0.16, roll=0.60 * a * w(0.08))
        fr.add(["head"], roll=0.35 * a * w(0.0), pitch=0.02)
        fr.add(["ear_L", "ear_R"], roll=0.8 * ears * a * w(0.05))
        fr.add(tails, yaw=0.8 * a * w(0.7), pitch=-0.1)
        return fr

    def beg(t):
        """Down in front, up behind, and the tail going: come on, play."""
        fr = base(0.6, t * 6)
        planted(fr, {"fore_L": (-0.10 * s, 0, 0, 0.03 * s), "fore_R": (-0.10 * s, 0, 0, -0.03 * s)})
        a = 0.85 + 0.15 * wave(t, 2)
        fr.turn = (0.36 * a, 0.10 * wave(t, 2), 0)
        fr.shift = Vector((0.012 * s * wave(t, 2), 0.02 * s, -0.02 * s))
        fr.add(["spine", "chest"], pitch=0.16 * a)
        fr.add(["neck", "neck2"], pitch=-0.50 * a, yaw=0.15 * wave(t, 2, 0.2))
        fr.add(["head"], pitch=-0.12, roll=0.10 * wave(t, 2))
        rear(fr, 0.55, 0.75 * wave(t, 8), 0.1)
        return fr

    rig.clip("stand", 4.0, still)
    rig.clip("sit", 5.0, sit)
    rig.clip("lie", 5.0, lie)
    rig.clip("down", 5.0, down)
    for name, seconds, make, stride, duty in (("walk", 0.86, walk, 0.36, 0.62), ("sniff", 1.10, sniff, 0.24, 0.66), ("trot", 0.46, trot, 0.40, 0.44), ("run", 0.40, run, 0.62, 0.23)):
        n = max(2, round(seconds * q * 30)) / 30
        rig.clip(name, n, make, speed=stride * s / (duty * n))
    rig.clip("bark", 1.10, bark, loop=False)
    rig.clip("shake", 1.30, shake, loop=False)
    rig.clip("beg", 1.6, beg)


# --- The dogs ------------------------------------------------------------------------------------------

DOG_LEG = 0.448                       # of the dog the strides were made for, metres


def collar(o, J, wide=0.013, proud=0.0022, among=(0.22, 0.60), turns=28):
    """A band round the neck, where that is thinnest: rays from its middle find the skin. It goes with the skin
    under it. Returns where on it a leash is hooked in, at the nape, in the game's axes."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    groups = bm.verts.layers.deform.verify()
    skin = BVHTree.FromBMesh(bm)
    old = list(bm.verts)
    near = KDTree(len(old))
    for i, v in enumerate(old):
        near.insert(v.co, i)
    near.balance()
    a, b = Vector((0, *J["N0"])), Vector((0, *J["H"]))
    axis = (b - a).normalized()
    side = Vector((1, 0, 0))
    up = side.cross(axis) if side.cross(axis).z > 0 else axis.cross(side)
    ways = [side * math.cos(t) + up * math.sin(t) for t in np.linspace(0, 2 * math.pi, turns, endpoint=False)]

    def round_it(mid):
        far = np.array([(skin.ray_cast(mid, w, 0.3)[3] or np.nan) for w in ways])
        far = np.where(np.isnan(far), np.nanmedian(far), far)
        far = np.clip(far, 0.7 * np.median(far), 1.35 * np.median(far))
        taut = far
        for _ in range(3):
            taut = np.maximum((np.roll(taut, 1) + 2 * taut + np.roll(taut, -1)) / 4, far)
        return taut
    share = min(np.linspace(*among, 9), key=lambda k: round_it(a.lerp(b, k)).mean())
    mid = a.lerp(b, share)
    rings = []
    for along, out in ((-0.5, -0.003), (-0.5, proud), (0.5, proud), (0.5, -0.003)):
        at = mid + axis * wide * along
        rings.append([bm.verts.new(at + w * (r + out)) for w, r in zip(ways, round_it(at))])
    for ring in rings:
        for v in ring:
            for g, much in old[near.find(v.co)[1]][groups].items():
                v[groups][g] = much
    o.data.materials.append(bpy.data.materials.new("collar"))
    for one_, two in zip(rings, rings[1:]):
        for i in range(turns):
            f = bm.faces.new((one_[i], one_[(i + 1) % turns], two[(i + 1) % turns], two[i]))
            f.material_index = len(o.data.materials) - 1
    bm.normal_update()
    for f in bm.faces:
        if f.material_index == len(o.data.materials) - 1 and f.normal.dot(f.calc_center_median() - mid) < 0:
            f.normal_flip()
    hook = mid + up * (round_it(mid)[turns // 4] + proud)
    bm.to_mesh(o.data)
    bm.free()
    print("  a collar at %.2f of the neck" % share)
    return [round(hook.x, 4), round(hook.z, 4), round(-hook.y, 4)]


def dog_terrier():
    """Brindle and white, somebody's: it lies on the porch and minds the street."""
    o = ours("dog_terrier", "dog_terrier", 0.60, 0, 9000, 420, size=2048, drop=("moisture", "lash", "whisker"), eyes=("iris", "pupil", "sclera"))
    k = 0.60 / 0.55                   # read off at 0.55
    J = dict(P=(0.150, 0.345), B1=(0.06, 0.345), B2=(-0.05, 0.345), N0=(-0.165, 0.350), N1=(-0.220, 0.400), H=(-0.265, 0.455), nose=(-0.435, 0.460),
             J=(-0.315, 0.425), chin=(-0.415, 0.400), ear0=(0.060, -0.275, 0.535), ear1=(0.105, -0.300, 0.505),
             tail=[(0.20, 0.370), (0.28, 0.372), (0.36, 0.372), (0.435, 0.374)],
             hip=(0.045, 0.165, 0.300), stifle=(0.068, 0.138, 0.198), hock=(0.068, 0.232, 0.125), hball=(0.068, 0.226, 0.036), htip=(0.068, 0.187, 0.010),
             blade=(0.045, -0.130, 0.365), shoulder=(0.065, -0.220, 0.265), elbow=(0.070, -0.152, 0.205), carpus=(0.070, -0.172, 0.085), fball=(0.070, -0.192, 0.032), ftip=(0.070, -0.237, 0.010))
    b = Body(o, scaled(J, k), 0.0085, DOG_LEG)
    dog_clips(b, mouth=0.6, ears=0.6)
    export("dog_terrier", o, b.rig, {"eyes": "picture", "long": round((J["htip"][1] - J["ftip"][1]) * k, 3)})


def scaled(J, k, move=None):
    move = move or (lambda p: p)

    def at(p):
        p = p if len(p) == 3 else (0.0, *p)
        return tuple(c * k for c in move(p))
    out = {}
    for n, v in J.items():
        if n == "tail":
            out[n] = [at(p)[1:] for p in v]
        else:
            out[n] = at(v) if len(v) == 3 else at(v)[1:]
    return out


def dog_retriever():
    """A yellow pup of four months, all paws and ears."""
    o = ours("dog_retriever", "dog_retriever", 0.46, 0, 9000, 360, tone=toned(0.86, 1.05, 1.08), weld=1.3e-3,
             whisker=lambda n, mid, size: n >= 40 and mid[1] < -0.36 and mid[2] < 0.345 and size.max() < 0.07 and size.min() < 0.026 and abs(mid[0]) > 0.02)
    J = dict(P=(0.175, 0.315), B1=(0.07, 0.318), B2=(-0.05, 0.315), N0=(-0.155, 0.305), N1=(-0.200, 0.345), H=(-0.245, 0.385), nose=(-0.410, 0.335),
             J=(-0.300, 0.325), chin=(-0.385, 0.285), ear0=(0.072, -0.305, 0.430), ear1=(0.095, -0.305, 0.310),
             tail=[(0.235, 0.340), (0.30, 0.345), (0.365, 0.350), (0.425, 0.353)],
             hip=(0.045, 0.188, 0.272), stifle=(0.070, 0.150, 0.188), hock=(0.068, 0.236, 0.122), hball=(0.068, 0.216, 0.032), htip=(0.068, 0.172, 0.010),
             blade=(0.045, -0.120, 0.330), shoulder=(0.068, -0.205, 0.225), elbow=(0.074, -0.132, 0.172), carpus=(0.074, -0.165, 0.075), fball=(0.074, -0.178, 0.028), ftip=(0.074, -0.222, 0.010))
    b = Body(o, J, 0.0075, DOG_LEG, close=True)
    dog_clips(b, mouth=0.5, ears=1.0, wag=1.4)
    export("dog_retriever", o, b.rig, {"eyes": "picture", "collar": collar(o, J, 0.015), "long": 0.394})


def dog_hound():
    """A tan hound pup, thin legs and long ears."""
    o = ours("dog_hound", "dog_hound", 0.44, 90, 9000, eye_at=(0.030, -0.272, 0.400, 0.0135))
    J = dict(P=(0.135, 0.265), B1=(0.06, 0.265), B2=(-0.02, 0.265), N0=(-0.100, 0.285), N1=(-0.135, 0.325), H=(-0.165, 0.365), nose=(-0.325, 0.375),
             J=(-0.225, 0.355), chin=(-0.305, 0.330), ear0=(0.052, -0.200, 0.415), ear1=(0.060, -0.205, 0.320),
             tail=[(0.185, 0.295), (0.235, 0.325), (0.280, 0.355), (0.325, 0.395)],
             hip=(0.035, 0.150, 0.235), stifle=(0.045, 0.120, 0.160), hock=(0.045, 0.225, 0.105), hball=(0.045, 0.215, 0.028), htip=(0.045, 0.178, 0.010),
             blade=(0.035, -0.075, 0.300), shoulder=(0.045, -0.135, 0.205), elbow=(0.045, -0.065, 0.145), carpus=(0.045, -0.082, 0.065), fball=(0.045, -0.095, 0.025), ftip=(0.045, -0.128, 0.010))
    b = Body(o, J, 0.0065, DOG_LEG)
    dog_clips(b, mouth=0.25, ears=1.0, wag=1.3)
    export("dog_hound", o, b.rig, {"eyes": "picture", "collar": collar(o, J, 0.013), "long": 0.306})


def dog_york():
    """Small, all hair, and not afraid of anybody."""
    o = ours("dog_york", "dog_york", 0.34, 0, 9500, 300, tone=toned(0.80, 0.92, 1.12))
    J = dict(P=(0.105, 0.190), B1=(0.05, 0.190), B2=(-0.01, 0.190), N0=(-0.065, 0.205), N1=(-0.085, 0.235), H=(-0.100, 0.265), nose=(-0.197, 0.268),
             J=(-0.130, 0.245), chin=(-0.175, 0.225), ear0=(0.035, -0.105, 0.300), ear1=(0.045, -0.120, 0.338),
             tail=[(0.150, 0.205), (0.175, 0.200), (0.192, 0.175)],
             hip=(0.030, 0.115, 0.165), stifle=(0.045, 0.098, 0.097), hock=(0.045, 0.136, 0.062), hball=(0.045, 0.122, 0.018), htip=(0.045, 0.090, 0.008),
             blade=(0.030, -0.045, 0.215), shoulder=(0.045, -0.100, 0.140), elbow=(0.045, -0.042, 0.102), carpus=(0.045, -0.057, 0.045), fball=(0.045, -0.064, 0.016), ftip=(0.045, -0.084, 0.007))
    b = Body(o, J, 0.0052, DOG_LEG)
    dog_clips(b, mouth=0.25, ears=0.12, wag=1.2)
    export("dog_york", o, b.rig, {"eyes": "picture", "collar": collar(o, J, 0.009), "long": 0.174})


def dog_dachshund():
    """Long and low."""
    o = ours("dog_dachshund", "dog_dachshund", 0.36, 0, 9000, eye_at=(0.0260, -0.287, 0.327, 0.0095), level=-2.2, tone=toned(0.50, 1.25, 1.10))
    J = dict(P=(0.198, 0.197), B1=(0.098, 0.206), B2=(-0.022, 0.201), N0=(-0.132, 0.215), N1=(-0.165, 0.261), H=(-0.193, 0.302), nose=(-0.369, 0.294),
             J=(-0.265, 0.27), chin=(-0.355, 0.251), ear0=(0.045, -0.222, 0.343), ear1=(0.075, -0.23, 0.249),
             tail=[(0.244, 0.22), (0.294, 0.234), (0.345, 0.244), (0.392, 0.257)],
             hip=(0.05, 0.212, 0.172), stifle=(0.08, 0.195, 0.115), hock=(0.085, 0.254, 0.085), hball=(0.085, 0.236, 0.021), htip=(0.085, 0.198, 0.009),
             blade=(0.045, -0.091, 0.233), shoulder=(0.07, -0.179, 0.157), elbow=(0.075, -0.098, 0.108), carpus=(0.075, -0.113, 0.049), fball=(0.075, -0.134, 0.02), ftip=(0.075, -0.172, 0.009))
    b = Body(o, J, 0.0065, DOG_LEG)
    dog_clips(b, mouth=0.25, ears=1.0)
    export("dog_dachshund", o, b.rig, {"eyes": "picture", "collar": collar(o, J, 0.012), "long": 0.369})


def dog_dobermann():
    """Black and tan, with a collar and a tag: a yard that has one needs no other sign."""
    o = ours("dog_dobermann", "dog_dobermann", 0.88, 0, 9500, 300, eyes=("blinnwhite", "blinnbrown", "blinnblack"))
    k = 0.88 / 0.80
    J = dict(P=(0.200, 0.545), B1=(0.08, 0.560), B2=(-0.10, 0.555), N0=(-0.255, 0.565), N1=(-0.315, 0.645), H=(-0.355, 0.715), nose=(-0.595, 0.700),
             J=(-0.430, 0.675), chin=(-0.545, 0.645), ear0=(0.062, -0.365, 0.765), ear1=(0.082, -0.355, 0.665),
             tail=[(0.235, 0.560), (0.360, 0.560), (0.480, 0.520), (0.595, 0.610)],
             hip=(0.055, 0.205, 0.470), stifle=(0.085, 0.155, 0.320), hock=(0.085, 0.300, 0.170), hball=(0.085, 0.265, 0.045), htip=(0.085, 0.210, 0.012),
             blade=(0.050, -0.185, 0.590), shoulder=(0.080, -0.330, 0.420), elbow=(0.085, -0.240, 0.335), carpus=(0.085, -0.270, 0.135), fball=(0.085, -0.288, 0.045), ftip=(0.085, -0.345, 0.012))
    b = Body(o, scaled(J, k), 0.013, DOG_LEG)
    dog_clips(b, mouth=0.25, ears=0.9, wag=0.6)
    export("dog_dobermann", o, b.rig, {"eyes": "picture", "long": round(0.555 * k, 3)})


# --- What cats do -----------------------------------------------------------------------------------------

CAT_LEG = 0.192                       # of the cat the strides were made for


def cat_clips(b, neck=0.0, tail=0.0, round_back=0.30):
    """neck: its head higher (-) or lower than it was modelled. tail: carried so much higher. round_back: sitting."""
    rig, s, q, J = b.rig, b.s, b.q, b.J
    n = len(rig.tail)

    def round_it(fr, twitch=0.0):
        """The tail on the ground, round to its paws."""
        turns = np.linspace(0.75, 1.10, n) * 2.9 / n
        turns[-1] += twitch
        b.tail_down(fr, *turns)

    def seat():
        fr = Frame()
        for side, k in (("L", 1), ("R", -1)):
            fr.lie["hind_" + side] = ((168, -34, 178, 181), 10 * k)
            fr.feet["fore_" + side] = (0.004 * s, 0.0, 0.0, -0.007 * s * k)
        fr.add(["spine"], pitch=round_back)
        fr.add(["chest"], pitch=0.24)
        return fr, b.sit(fr, 1.0, 0.0, 1.22)
    seated, lean = seat()

    def sit(t):
        fr = Frame()
        fr.shift = seated.shift + Vector((0, 0, 0.0008 * wave(t, 3)))
        fr.turn, fr.feet, fr.lie = seated.turn, dict(seated.feet), dict(seated.lie)
        fr.add(["spine"], pitch=round_back)
        fr.add(["chest"], pitch=0.24 + 0.012 * wave(t, 3))
        up = lean - round_back - 0.24
        fr.add(["neck", "neck2"], pitch=up * 0.25 + neck, yaw=0.22 * wave(t, 1, 0.15))
        fr.add(["head"], pitch=up * 0.75 - neck + 0.03 * wave(t, 2), yaw=0.26 * wave(t, 1, 0.1), roll=0.08 * bump(t, 0.5, 0.7))
        fr.add(["ear_L"], yaw=0.5 * bump(t, 0.2, 0.25))
        fr.add(["ear_R"], yaw=-0.5 * bump(t, 0.62, 0.68))
        round_it(fr, 0.35 * bump(t, 0.35, 0.45) + 0.4 * bump(t, 0.75, 0.85))
        return fr

    def tucked():
        fr = Frame()
        for side, k in (("L", 1), ("R", -1)):
            fr.lie["hind_" + side] = ((196, -24, 178, 180), 14 * k)
            fr.lie["fore_" + side] = ((-126, -22, 184, 184, 184), 4 * k)
        fr.add(["spine", "chest"], pitch=0.03)
        b.down(fr, "hips", "spine", "chest", "thigh", "shin", "arm")
        b.paws_down(fr)
        return fr
    low = tucked()

    def loaf(t):
        fr = Frame()
        fr.shift, fr.lie = low.shift + Vector((0, 0, 0.002 * s * wave(t, 2))), dict(low.lie)
        fr.add(["spine", "chest"], pitch=0.03 + 0.010 * wave(t, 2))
        fr.add(["neck", "neck2"], pitch=neck + 0.06 * wave(t))
        fr.add(["head"], pitch=-neck * 0.8 + 0.10 * bump(t, 0.3, 0.6))
        round_it(fr)
        return fr

    def stroll(t):
        fr = Frame()
        gait(fr, t, WALK, 0.64, 0.19 * s, 0.026 * s, 0.40, 0.8, 0.85)
        fr.shift = Vector((0.003 * s * wave(t, 1, 0.1), 0, s * (-0.006 + 0.003 * wave(t, 2, 0.05))))
        fr.turn = (0.01 * wave(t, 2, 0.3), 0.07 * wave(t, 1, 0.25), 0.03 * wave(t, 1, 0.1))
        fr.add(["spine", "chest"], yaw=-0.13 * wave(t, 1, 0.25))
        fr.add(["neck", "neck2"], pitch=neck * 0.6 + 0.04 + 0.02 * wave(t, 2, 0.2))
        fr.add(["head"], pitch=-neck * 0.5 - 0.03)
        fr.add(rig.tail[:2], pitch=-0.20 - tail, yaw=0.16 * wave(t))
        fr.add(rig.tail[2:], pitch=-0.20 + 0.10 * wave(t, 1, 0.2), yaw=0.30 * wave(t, 1, -0.15))
        return fr

    def stalk(t):
        """Low, the tail held out behind."""
        fr = stroll(t)
        fr.shift.z -= 0.035 * s
        fr.add(["neck", "neck2"], pitch=0.22)
        fr.add(["head"], pitch=-0.20)
        b.lay(fr, [(-20.0 if i == 0 else 2.0, 0.10 * wave(t, 1, -0.1 * i)) for i in range(n)])
        return fr

    def run(t):
        fr = Frame()
        order = {"hind_L": 0.0, "hind_R": 0.10, "fore_L": 0.45, "fore_R": 0.57}
        gait(fr, t, order, 0.24, 0.32 * s, 0.055 * s, 0.7, 1.1, 1.0)
        up = bump(t, 0.16, 0.50)
        tuck = bump(t, 0.68, 1.12) + bump(t, -0.32, 0.12)
        fr.shift = Vector((0, 0, s * (-0.012 + 0.028 * up - 0.018 * tuck)))
        fr.turn = (-0.12 * bump(t, 0.05, 0.45) + 0.14 * bump(t, 0.42, 0.9) - 0.20 * tuck, 0, 0)
        fr.add(["spine", "chest"], pitch=0.68 * tuck - 0.20 * up)
        fr.add(["neck", "neck2"], pitch=0.15 - 0.36 * tuck + 0.12 * up)
        fr.add(["head"], pitch=-0.05 - 0.10 * tuck)
        b.lay(fr, [(18.0 - 12.0 * i + 8.0 * wave(t, 1, -0.15 * i), 0.0) for i in range(n)])
        fr.add(["ear_L", "ear_R"], pitch=-0.6)
        return fr

    def paw_at(fr, point, start):
        """The directions of the upper arm and the forearm that bring the left fore paw to this place."""
        best, a = None, np.array(start, float)
        width = 40.0
        for _ in range(4):
            tried = []
            for u in np.linspace(-width, width, 7):
                for v in np.linspace(-width, width, 7):
                    ang = (a[0] + u * 0.35, a[1] + u, a[2] + v, a[2] + v - 38, a[2] + v - 78)
                    fr.lie["fore_L"] = (ang, -8)
                    p = rig.where(rig.pose(fr), "hand_L", J["ftip"])
                    tried.append(((p.y - point.y) ** 2 + (p.z - point.z) ** 2, a[1] + u, a[2] + v, ang))
            best = min(tried, key=lambda x: x[0])
            a[1], a[2] = best[1], best[2]
            width *= 0.36
        return np.array(best[3])

    def washing():
        fr = sit(0.0)
        fr.feet.pop("fore_L")
        up = lean - round_back - 0.24
        fr.bend["neck"] = fr.bend["neck2"] = (up * 0.12 + neck * 0.5 + 0.20, 0.05, 0)
        fr.bend["head"] = (up * 0.6 - neck * 0.5 + 0.34, 0.12, 0)
        head = rig.pose(fr)
        nose = rig.where(head, "head", (0.0, *J["nose"]))
        brow = rig.where(head, "head", (J["ear0"][0] * 0.8, J["ear0"][1] * 0.5 + J["nose"][0] * 0.5, J["ear0"][2]))
        return paw_at(fr, nose + Vector((0, 0.004 * s, -0.012 * s)), (-128, -62, 158)), paw_at(fr, brow, (-128, -40, 120))
    lick_at, wipe_at = washing()

    def wash(t):
        """Sitting, licking a front paw and wiping its face with it."""
        fr = sit(0.0)
        lick = wave(t, 10)
        wipe = bump(t, 0.55, 0.95)
        fr.feet.pop("fore_L")
        ang = lick_at + (wipe_at - lick_at) * wipe + np.array([0, 0, -7, -7, -12]) * lick * (1 - wipe)
        fr.lie["fore_L"] = (tuple(ang), -8 - 6 * wipe)
        up = lean - round_back - 0.24
        fr.bend["neck"] = fr.bend["neck2"] = (up * 0.12 + neck * 0.5 + 0.20 + 0.05 * wipe, 0.05, 0)
        fr.bend["head"] = (up * 0.6 - neck * 0.5 + 0.34 + 0.05 * lick * (1 - wipe), 0.12 + 0.10 * wipe, 0.24 * wipe * wave(t, 6))
        return fr

    def stretch(t):
        """Up from a sleep: the fore paws far out, the rump high."""
        fr = Frame()
        a = smooth(t * 3.2) * smooth((1 - t) * 3.2)
        planted(fr, {"fore_L": (-0.075 * s * a, 0, 0, 0.004 * s), "fore_R": (-0.075 * s * a, 0, 0, -0.004 * s)})
        fr.turn = (0.40 * a, 0, 0)
        fr.shift = Vector((0, 0.012 * s * a, -0.010 * s * a))
        fr.add(["spine", "chest"], pitch=0.10 * a)
        fr.add(["neck", "neck2"], pitch=neck * 0.6 - 0.45 * a)
        fr.add(["head"], pitch=-neck * 0.5 - 0.10 * a)
        fr.add(rig.tail, pitch=-0.35 * a - tail * 0.5)
        return fr

    def pace(seconds):
        return max(2, round(seconds * q * 30)) / 30
    rig.clip("sit", 6.0, sit)
    rig.clip("wash", 4.0, wash)
    rig.clip("loaf", 6.0, loaf)
    for name, seconds, make, stride, duty in (("walk", 0.62, stroll, 0.19, 0.64), ("stalk", 0.95, stalk, 0.19, 0.64), ("run", 0.32, run, 0.32, 0.24)):
        rig.clip(name, pace(seconds), make, speed=stride * s / (duty * pace(seconds)))
    rig.clip("stretch", 2.6, stretch, loop=False)


# --- The cats ----------------------------------------------------------------------------------------------

def cat_tuxedo():
    """Black, with a white shirt, bib and socks."""
    o = ours("cat_tuxedo", "cat_tuxedo", 0.42, 0, 7000, 260, drop=("cat2sg", "phonge2sg"), eyes=("blinn",), tone=toned(0.95, 1.0, 1.35))
    J = dict(P=(0.105, 0.235), B1=(0.04, 0.230), B2=(-0.06, 0.225), N0=(-0.165, 0.225), N1=(-0.190, 0.235), H=(-0.215, 0.245), nose=(-0.305, 0.225),
             ear0=(0.035, -0.255, 0.285), ear1=(0.045, -0.275, 0.305), tail=[(0.155, 0.245), (0.205, 0.295), (0.255, 0.360), (0.305, 0.415)],
             hip=(0.030, 0.115, 0.210), stifle=(0.055, 0.085, 0.140), hock=(0.058, 0.150, 0.060), hball=(0.058, 0.108, 0.016), htip=(0.058, 0.070, 0.008),
             blade=(0.025, -0.135, 0.240), shoulder=(0.033, -0.185, 0.170), elbow=(0.033, -0.125, 0.135), carpus=(0.033, -0.140, 0.050), fball=(0.033, -0.150, 0.018), ftip=(0.033, -0.175, 0.008))
    b = Body(o, J, 0.0052, CAT_LEG)
    cat_clips(b, neck=-0.45)
    export("cat_tuxedo", o, b.rig, {"eyes": "picture"})


def cat_kitten():
    """Three months old, and into everything."""
    o = ours("cat_kitten", "cat_kitten", 0.26, 180, 7000, 260, eyes=("material",))
    J = dict(P=(0.090, 0.150), B1=(0.055, 0.148), B2=(0.015, 0.145), N0=(-0.030, 0.155), N1=(-0.045, 0.170), H=(-0.060, 0.190), nose=(-0.143, 0.170),
             ear0=(0.040, -0.095, 0.215), ear1=(0.053, -0.105, 0.245), tail=[(0.115, 0.165), (0.135, 0.195), (0.135, 0.230), (0.112, 0.258)],
             hip=(0.030, 0.095, 0.130), stifle=(0.045, 0.080, 0.085), hock=(0.045, 0.122, 0.060), hball=(0.045, 0.115, 0.018), htip=(0.045, 0.090, 0.008),
             blade=(0.030, -0.020, 0.165), shoulder=(0.045, -0.055, 0.110), elbow=(0.045, -0.018, 0.075), carpus=(0.045, -0.031, 0.035), fball=(0.045, -0.036, 0.014), ftip=(0.045, -0.055, 0.007))
    b = Body(o, J, 0.0040, CAT_LEG)
    cat_clips(b)
    export("cat_kitten", o, b.rig, {"eyes": "picture"})


# --- Asleep, from life --------------------------------------------------------------------------------------

def scan(key, long):
    """Load a scan: level, the ground it lies on at z = 0, `long` metres from end to end."""
    meshes = load(key, 1.0)
    at = np.concatenate([np.array([p.center for p in o.data.polygons]) for o in meshes])
    up = np.concatenate([np.array([p.normal for p in o.data.polygons]) for o in meshes])
    area = np.concatenate([np.array([p.area for p in o.data.polygons]) for o in meshes])
    size, dice = np.ptp(at, 0).max(), np.random.default_rng(1)
    flat = np.flatnonzero(up[:, 2] > 0.75)
    best = 0.0
    for i in dice.choice(flat, 500, p=area[flat] / area[flat].sum()):
        near = (np.abs(at @ up[i] - at[i] @ up[i]) < 0.006 * size) & (up @ up[i] > 0.9)
        if area[near].sum() > best:
            best, ground = area[near].sum(), near
    for _ in range(4):
        w = area[ground]
        middle = (at[ground] * w[:, None]).sum(0) / w.sum()
        n = np.linalg.svd((at[ground] - middle) * np.sqrt(w)[:, None], full_matrices=False)[2][2]
        n = n * np.sign(n[2])
        ground = (np.abs((at - middle) @ n) < 0.006 * size) & (up @ n > 0.85)
    level = Vector(n).rotation_difference(Vector((0, 0, 1))).to_matrix().to_4x4() @ Matrix.Translation(-Vector(middle))
    for o in meshes:
        o.data.transform(level)
    v = np.concatenate([np.array([v.co for v in o.data.vertices]) for o in meshes])
    low, high = v.min(0), v.max(0)
    fit = Matrix.Scale(long / max(high[0] - low[0], high[1] - low[1]), 4) @ Matrix.Translation((-(low[0] + high[0]) / 2, -(low[1] + high[1]) / 2, 0))
    for o in meshes:
        o.data.transform(fit)
    return meshes


def paint(o):
    """The colour of every face (as the picture has it, 0 to 1)."""
    me = o.data
    im = next(n.image for m in me.materials if m and m.node_tree for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image)
    a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
    im.pixels.foreach_get(a)
    a = a.reshape(im.size[1], im.size[0], 4)
    uv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers[0].data.foreach_get("uv", uv)
    first = np.array([p.loop_start for p in me.polygons])
    uv = uv.reshape(-1, 2)
    mid = (uv[first] + uv[first + 1] + uv[first + 2]) / 3 % 1.0
    return a[(mid[:, 1] * (im.size[1] - 1)).astype(int), (mid[:, 0] * (im.size[0] - 1)).astype(int), :3]


def laid_out(o):
    """A layout for the rough skin of a scan: seen from above and from the four sides, in few large pieces."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.faces.ensure_lookup_table()
    n = len(bm.faces)
    beside = np.array([(e.link_faces[0].index, e.link_faces[1].index) for e in bm.edges if len(e.link_faces) == 2])
    a, b = np.concatenate([beside[:, 0], beside[:, 1]]), np.concatenate([beside[:, 1], beside[:, 0]])
    way = np.array([f.normal for f in bm.faces])
    for _ in range(14):                                    # the lie of the body, not of each tuft
        more = way.copy()
        np.add.at(more, a, way[b])
        way = more / np.maximum(np.linalg.norm(more, axis=1, keepdims=True), 1e-9)
    sides = np.array([(0, 0, 1), (1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0)], float)
    side = np.argmax(way @ sides.T + np.array([0.22, 0, 0, 0, 0]), 1)
    for _ in range(40):
        votes = np.zeros((n, 5))
        np.add.at(votes, (a, side[b]), 1.0)
        votes[np.arange(n), side] += 1.2
        new = votes.argmax(1)
        if (new == side).all():
            break
        side = new
    for _ in range(12):                                    # islands too small to be worth a border go to their neighbour
        up = np.arange(n)
        same = side[a] == side[b]
        while True:
            low = up.copy()
            np.minimum.at(low, a[same], up[b[same]])
            low = low[low]
            if (low == up).all():
                break
            up = low
        names, size = np.unique(up, return_counts=True)
        small = np.isin(up, names[size < 60])
        if not small.any():
            break
        votes = np.zeros((n, 5))
        out = small[a] & ~small[b]
        np.add.at(votes, (a[out], side[b[out]]), 1.0)
        move = votes.max(1) > 0
        if not move.any():
            break
        side[move] = votes[move].argmax(1)
    uv = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
    axes = {0: (0, 1, 1), 1: (1, 2, 1), 2: (1, 2, -1), 3: (0, 2, -1), 4: (0, 2, 1)}
    for f in bm.faces:
        i, j, flip = axes[int(side[f.index])]
        for l in f.loops:
            l[uv].uv = (l.vert.co[i] * flip, l.vert.co[j])
    print("  laid out in %d pieces" % len(names))
    bm.to_mesh(o.data)
    bm.free()
    for k in list(o.data.uv_layers):
        if k.name != "UVMap":
            o.data.uv_layers.remove(k)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin=0.008)
    bpy.ops.object.mode_set(mode="OBJECT")


def inside(p, outline):
    """Which points lie in this outline (seen from above)."""
    x, y, on = p[:, 0], p[:, 1], np.zeros(len(p), bool)
    for (x0, y0), (x1, y1) in zip(outline, outline[1:] + outline[:1]):
        on ^= ((y0 > y) != (y1 > y)) & (x < (x1 - x0) * (y - y0) / (y1 - y0 + 1e-12) + x0)
    return on


def asleep(name, key, long, size, faces, keep, ribs, sink, turn=0.0, tone=None, soft=2):
    """A sleeper out of a scan. long: the scan's length, metres; size: times that, to make the animal as big as it is.
    keep(places, colours): which of the faces are its own. ribs: where it breathes (x, y, radius). sink: how much of
    its lower edge goes into the floor. soft: how often the rough surface is smoothed. In the scan's own metres."""
    meshes = scan(key, long)
    high = copies(meshes)
    for h in high:
        glowing(h)
    for o in meshes:
        me = o.data
        at = np.array([p.center for p in me.polygons])
        own = keep(at, paint(o))
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f, k in zip(bm.faces, own) if not k], context="FACES")
        bm.to_mesh(me)
        bm.free()
    o = one([m for m in meshes if len(m.data.polygons)], name, 10 ** 9, 1e-3)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.verts.ensure_lookup_table()
    mine = set(parts(o.data)[0].tolist())
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in mine], context="VERTS")
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=60)
    for _ in range(5):                                     # teeth along the cut
        teeth = [f for f in bm.faces if sum(e.is_boundary for e in f.edges) > 1]
        bmesh.ops.delete(bm, geom=teeth, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for _ in range(16):                                    # the cut runs along the triangles: smooth it
        edge = {v: [e.other_vert(v) for e in v.link_edges if e.is_boundary] for v in bm.verts if v.is_boundary}
        to = {v: (v.co * 2 + sum((n.co for n in ns), Vector())) / (2 + len(ns)) for v, ns in edge.items()}
        for v, c in to.items():
            v.co = c
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    up = sum(p.normal.z * p.area for p in o.data.polygons)
    if up < 0:
        o.data.flip_normals()
    def smoothed(times):
        m = o.modifiers.new("soft", "SMOOTH")
        m.factor, m.iterations = 0.5, times
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=m.name)

    smoothed(soft)
    thin(o, faces)
    smoothed(1 + soft // 3)
    o = join([o], name)
    laid_out(o)
    img = photographed(o, high, SIZE, 0.017 * min(long, 1.3))
    bm = bmesh.new()                                       # and in under itself from its edge, in the edge's colours
    bm.from_mesh(o.data)
    uv, below = bm.loops.layers.uv.active, {}
    rim = {v: [e.other_vert(v) for e in v.link_edges if e.is_boundary] for v in bm.verts if v.is_boundary}
    whole = [v for v in rim if len(rim[v]) == 2]
    seen, long_ones = set(), set()
    for v in whole:                                        # not from the small holes a scan has at the tips of its ears
        if v in seen:
            continue
        ring, todo = [], [v]
        while todo:
            w = todo.pop()
            if w in seen:
                continue
            seen.add(w)
            ring.append(w)
            todo += rim[w]
        if len(ring) > 40:
            long_ones.update(ring)
    for e in [e for e in bm.edges if e.is_boundary and e.verts[0] in long_ones]:
        first = e.link_loops[0].vert
        ends = (e.other_vert(first), first)
        for v in ends:
            if v not in below:
                high_up = max(v.co.z, 0.0)
                near = Vector((ribs[0] - v.co.x, ribs[1] - v.co.y, 0.0))
                way = near.normalized() * min(high_up * 0.75, 0.07, near.length * 0.5)
                below[v] = bm.verts.new((v.co.x + way.x, v.co.y + way.y, -0.02 / size))
        at = {l.vert: l[uv].uv.copy() for l in e.link_loops[0].face.loops if l.vert in ends}
        for l in bm.faces.new((ends[0], ends[1], below[ends[1]], below[ends[0]])).loops:
            l[uv].uv = at[l.vert] if l.vert in at else at[ends[1] if l.vert == below[ends[1]] else ends[0]]
    bm.to_mesh(o.data)
    bm.free()
    save(name, tone(img) if tone else img)
    for h in high:
        bpy.data.objects.remove(h)
    co = np.array([v.co for v in o.data.vertices])
    away = np.hypot(co[:, 0] - ribs[0], co[:, 1] - ribs[1]) / ribs[2]
    breath = np.clip(1 - away ** 2, 0, 1) * np.clip(co[:, 2] / (co[:, 2].max() * 0.55), 0, 1)
    c = o.data.color_attributes.new("breath", "FLOAT_COLOR", "POINT")
    c.data.foreach_set("color", np.stack([breath, breath, breath, np.ones_like(breath)], 1).astype(np.float32).ravel())
    o.data.color_attributes.active_color = c
    middle = (co.min(0) + co.max(0)) / 2
    o.data.transform(Matrix.Scale(size, 4) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Translation((-middle[0], -middle[1], -sink)))
    o.data.materials.clear()
    o.data.materials.append(bpy.data.materials.new("coat"))
    for a in list(o.data.attributes):
        if a.name == "from":
            o.data.attributes.remove(a)
    for p in o.data.polygons:
        p.use_smooth = True
    # the tufts are in the picture already, with their shade: the light goes over the body as if it were smooth
    beside = np.array([e.vertices for e in o.data.edges])
    way = np.array([v.normal for v in o.data.vertices])
    for _ in range(6 + soft):
        more = way.copy()
        np.add.at(more, beside[:, 0], way[beside[:, 1]])
        np.add.at(more, beside[:, 1], way[beside[:, 0]])
        way = more / np.maximum(np.linalg.norm(more, axis=1, keepdims=True), 1e-9)
    o.data.normals_split_custom_set_from_vertices(way.tolist())
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(animals.OUT / f"{name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_materials="EXPORT",
                              export_image_format="NONE", export_animations=False, export_skins=False, export_morph=False, export_tangents=False,
                              export_vertex_color="NAME", export_vertex_color_name="breath")
    span = np.array(o.dimensions)
    print("SLEEPER", name, len(o.data.polygons), "triangles", span.round(3), (animals.OUT / f"{name}.glb").stat().st_size // 1024, "KB")


def cat_asleep_tabby():
    """Rolled up, the white paws beside its face."""
    ring = [(0.21, 0.0), (0.205, 0.08), (0.16, 0.15), (0.09, 0.205), (0.0, 0.222), (-0.10, 0.205), (-0.17, 0.16), (-0.205, 0.10), (-0.20, 0.0),
            (-0.195, -0.10), (-0.17, -0.17), (-0.145, -0.225), (-0.10, -0.235), (-0.06, -0.238), (-0.03, -0.225), (-0.02, -0.175), (0.03, -0.195), (0.10, -0.212),
            (0.15, -0.165), (0.185, -0.10)]

    def keep(p, c):
        fur = (c[:, 0] > c[:, 2] * 1.04) | (c.min(1) > 0.42)
        return inside(p, ring) & (fur | (p[:, 2] > 0.02))
    asleep("cat_asleep_tabby", "cat_asleep_tabby", 0.62, 0.92, 6500, keep, (0.06, 0.09, 0.17), 0.006)


def cat_asleep_white():
    """Black and white, flat out on its side."""
    def keep(p, c):
        near = inside(p, [(-0.47, -0.05), (-0.42, 0.04), (-0.36, 0.10), (-0.26, 0.19), (0.0, 0.20), (0.20, 0.15), (0.42, 0.06), (0.41, 0.0), (0.24, 0.05), (0.25, -0.21), (0.17, -0.23), (0.12, -0.08),
                          (0.0, -0.02), (-0.12, 0.0), (-0.22, -0.17), (-0.27, -0.15), (-0.24, -0.02)])
        return near & (p[:, 2] > 0.007)
    asleep("cat_asleep_white", "cat_asleep_white", 0.95, 0.86, 6000, keep, (-0.06, 0.09, 0.13), 0.008)


def dog_asleep_brown():
    """A big brown dog, rolled up with its nose under its hind leg."""
    ring = [(-0.435, 0.0), (-0.42, 0.12), (-0.35, 0.22), (-0.25, 0.30), (-0.12, 0.34), (0.0, 0.345), (0.12, 0.325), (0.25, 0.285), (0.36, 0.245), (0.41, 0.16), (0.415, 0.08), (0.385, -0.02),
            (0.355, -0.10), (0.335, -0.20), (0.25, -0.272), (0.12, -0.295), (0.02, -0.325), (-0.025, -0.29), (-0.03, -0.215), (-0.06, -0.18), (-0.12, -0.20), (-0.25, -0.235), (-0.33, -0.20), (-0.385, -0.12)]

    def keep(p, c):
        brown = (c[:, 0] > c[:, 2] * 1.12) & (c.max(1) < 0.72)
        return inside(p, ring) & (p[:, 2] > -0.035) & (brown | (p[:, 2] > 0.035))

    def tone(c):                                           # it lay against a red wall, and the wall is on its back
        red = np.clip((c[..., 0] / np.maximum(c[..., 1], 1e-4) - 2.9) / 0.6, 0, 1)[..., None]
        c[:] = c * (1 - red) + np.float32([0.085, 0.036, 0.017]) * red
        return c
    asleep("dog_asleep_brown", "dog_asleep_brown", 1.15, 0.84, 7500, keep, (0.12, 0.18, 0.24), 0.004, tone=tone, soft=5)


def dog_asleep_shepherd():
    """An old shepherd on its side in the road, as if nothing had ever run it over."""
    def keep(p, c):
        block = (p[:, 0] > 0.90) & (p[:, 1] < 0.135)
        near = inside(p, [(-0.30, -0.10), (0.0, -0.32), (0.25, -0.30), (0.42, -0.02), (0.85, 0.16), (1.16, 0.33), (1.18, 1.02), (0.90, 1.05), (0.72, 1.18), (0.62, 1.12), (0.60, 0.62), (0.30, 0.52),
                          (-0.10, 0.74), (-0.28, 0.60), (-0.02, 0.38), (0.0, 0.14), (-0.25, 0.06)])
        return near & ~block & (p[:, 2] > 0.013)
    asleep("dog_asleep_shepherd", "dog_asleep_shepherd", 4.2, 0.70, 7500, keep, (0.40, 0.25, 0.27), 0.015, soft=9)


BUILD = {f.__name__: f for f in (dog_terrier, dog_retriever, dog_hound, dog_york, dog_dachshund, dog_dobermann, cat_tuxedo, cat_kitten,
                                 cat_asleep_tabby, cat_asleep_white, dog_asleep_brown, dog_asleep_shepherd)}


def main():
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BUILD)
    for name in only:
        BUILD[name]()


if __name__ == "__main__":
    main()
