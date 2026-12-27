class_name WindThings
extends Node3D
## What the wind has hold of between the houses (climate.gd adds it): washing, a flag on
## a porch, wind chimes, fern baskets, a porch swing, a tyre on a rope, the sign of the
## bookshop, a loose shutter on the empty villa, the ropes of a flagpole without a flag,
## and the ribbons tied round the poles for Elian Vale.
##
## In the light air of a still day they hardly stir. When it gets up they swing, creak
## and clank, and one hears a gust go down the street. One walks through the washing, the
## seat of the swing gives way, E gives a push, a shot sets things going.
##
## The swing, the sign and the shutter are part of the town's models: _lift_out() takes
## them out of there. The rest is res://assets/wind/wind.glb (projects/12-wind).

const DIR := "res://assets/wind/"
const NEAR := 80.0                     # metres: further off nothing is moved
const HEARD := 42.0
const SOUNDS := {"chime": 6, "swing": 4, "sign": 4, "flap": 5, "shutter": 3, "pole": 4}

## The washing. `from`, `to`: the ends of the line; `sag`: how far it hangs in the middle. `day`: it is put out
## in the morning and taken in again. What hangs on it, from the left.
const LINES := [
	# 2 Garden Lane, three men: it has been out for days
	{"from": Vector3(-20.10, 1.747, -36.338), "to": Vector3(-16.10, 1.747, -36.338), "sag": 0.184, "pieces": ["suit", "shirt", "jeans", "shirt_blue"]},
	{"from": Vector3(-20.10, 1.747, -35.178), "to": Vector3(-16.10, 1.747, -35.178), "sag": 0.184, "pieces": ["tee", "socks", "jeans", "towel_a"]},
	# 10 Garden Lane: out in the morning when it is dry, in again at dusk
	{"from": Vector3(6.40, 1.747, -40.298), "to": Vector3(10.40, 1.747, -40.298), "sag": 0.184, "pieces": ["sheet", "sheet"], "day": true},
	{"from": Vector3(6.40, 1.747, -39.718), "to": Vector3(10.40, 1.747, -39.718), "sag": 0.184, "pieces": ["pillow", "towel_b", "pillow", "cloth"], "day": true},
	# but for the nightgown, which nobody has thought of
	{"from": Vector3(6.40, 1.747, -39.138), "to": Vector3(10.40, 1.747, -39.138), "sag": 0.184, "pieces": ["gown"], "at": 0.36},
	# behind number 14: the sheet that was there, and what else was in the basket
	{"from": Vector3(-2.27, 1.44, -16.40), "to": Vector3(-2.27, 1.44, -11.20), "sag": 0.18, "pieces": ["pillow", "sheet", "towel_a"], "at": 0.56},
]
const PUT_OUT := Vector2(8.2, 17.0)
## Poles and a tree with a ribbon: where, how thick at that height, which way the bow looks (degrees; 0 is south).
const RIBBONS := [
	[Vector3(-4.2, 1.60, 9.5), 0.141, 200.0], [Vector3(15.0, 1.60, 9.5), 0.141, 150.0], [Vector3(-0.8, 1.60, 20.6), 0.141, 20.0],
	[Vector3(-0.8, 1.60, 51.5), 0.141, 90.0], [Vector3(-11.0, 1.35, 23.0), 0.272, 190.0],
]
const POLE := Vector3(14.0, 0.0, 20.5)         # the hospital's, and its ropes: from the cleat to the top
const ROPES := Vector2(0.90, 8.33)
const CLEAR := 0.0345                          # chimes: the clapper and a tube touch at this distance


## Five tubes round a clapper that hangs on one thread with a sail.
class Chimes extends Hanging:
	const RING := 0.045
	const DISC := -0.115
	const STRIKE := 0.2065                     # below the disc

	var tubes: Array[Hanging] = []
	var sail: Hanging
	var struck: Callable                       # (tube, metres a second)

	func ring(k: int) -> Vector2:
		return Vector2.from_angle(TAU * k / 5.0 + 0.3) * RING

	func ring_out(delta: float, air: Vector2, restless: float) -> void:
		step(delta, air, restless)
		var left := minf(delta, 0.1)
		while left > 0.0001:
			var h := minf(left, 0.012)
			left -= h
			sail.step(h, air, restless)
			for tube in tubes:
				tube.step(h, air)
			var clapper := Vector2(tan(sail.lean.x), tan(sail.lean.y)) * STRIKE
			for k in tubes.size():
				var tube := tubes[k]
				var gap := ring(k) + tube.lean * STRIKE - clapper
				var far := gap.length()
				if far >= WindThings.CLEAR or far < 0.001:
					continue
				var way := gap / far
				sail.lean -= way * (WindThings.CLEAR - far) / STRIKE
				var speed := (sail.rate - tube.rate).dot(way) * STRIKE
				if speed > 0.0:
					sail.rate -= way * speed * 1.25 / STRIKE
					tube.rate += way * speed * 0.55 / STRIKE
					if speed > 0.025:
						struck.call(k, speed)


## A line of washing: one mesh, leant over and rippled by washing.gdshader.
class Washing extends MeshInstance3D:
	var half := 2.0
	var day := false
	var out := true
	var lean := 0.0
	var rate := 0.0
	var way := 0.0                             # the way somebody is pushing through it, 0 when nobody is
	var much := 0.0
	var paint: ShaderMaterial

	func step(delta: float, air: Vector2, player: Vector3) -> void:
		var across := air.x * global_basis.z.x + air.y * global_basis.z.z
		var h := minf(delta, 0.05)
		rate += ((atan(across * 0.085) - lean) * 11.0 - rate * 1.5) * h
		lean = clampf(lean + rate * h, -1.15, 1.15)
		var here := global_transform.affine_inverse() * player
		var by := absf(here.x) < half + 0.3 and here.y > -2.6 and here.y < 0.4
		if way == 0.0 and by and absf(here.z) < 0.42:
			way = -signf(here.z) if here.z != 0.0 else 1.0
		elif way != 0.0 and (not by or here.z * way > 0.62 or here.z * way < -0.7):
			rate += way * 0.9 * much                 # it falls back behind them, and swings
			way = 0.0
		much = move_toward(much, 1.0 if way != 0.0 else 0.0, delta * (7.0 if way != 0.0 else 4.0))
		paint.set_shader_parameter("swing", lean)
		paint.set_shader_parameter("body", Vector4(here.x, here.z, way if way != 0.0 else signf(here.z), much))


static var current: WindThings

var hung: Array[Hanging] = []
var washing: Array[Washing] = []
var chimes: Chimes
var shutter: Node3D
var ajar := 0.0                                # the shutter: 0 flat on the wall .. 165 degrees
var bangs := 0
var notes := 0
var heard := {}                                # what -> how often, for the test
var soaked := 0.0

var _climate: Climate
var _town: Node3D
var _shapes := {}
var _wets: Array[ShaderMaterial] = []          # what gets wet in the rain
var _picture: Texture2D
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _swinging := 0.0                           # the shutter, radians a second
var _flag: ShaderMaterial
var _flag_at := Vector3.ZERO
var _stands := 0.0
var _beat := 0.0
var _flap_in := 1.0
var _ropes: ShaderMaterial
var _rope := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]          # the two bellies, then how fast they go
var _clank_in := 0.0
var _voices := {}
var _eye := Vector3.ZERO
var _cam: Camera3D
var _soaked_shown := -1.0
var _creak_in := {}


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _init(climate: Climate) -> void:
	name = "WindThings"
	_climate = climate
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.seed = 1998
	_noise.frequency = 1.0


func _ready() -> void:
	_town = get_tree().get_first_node_in_group("outdoor_world").get_node_or_null("Town")
	if _town == null:
		return
	_picture = load(DIR + "wind.jpg")
	var scene := (load(DIR + "wind.glb") as PackedScene).instantiate()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_shapes[String(part.name)] = part.mesh
	scene.free()
	_swing()
	_sign()
	_shutter()
	_ghost()
	_tyre()
	_ferns()
	_chimes()
	_flag_out()
	_halyards()
	_ribbons()
	_washing()
	settle()


# --- Hanging it all up ---------------------------------------------------------------------------

func _look(shader: String, wet := true, given := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/climate/%s.gdshader" % shader)
	m.set_shader_parameter("picture", _picture)
	for what: String in given:
		m.set_shader_parameter(what, given[what])
	if wet:
		_wets.append(m)
	return m


func _part(what: String, look: Material, seen: float, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = what
	mi.mesh = _shapes[what]
	mi.material_override = look
	mi.visibility_range_end = seen
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _hang(thing: Hanging, label: String, at: Vector3, parts: Array[Node3D]) -> Hanging:
	thing.name = label
	add_child(thing)
	thing.hang(Transform3D(Basis.IDENTITY, at), hung.size())
	for part in parts:
		if part:
			thing.add_child(part)
	hung.append(thing)
	return thing


## Take what lies in the boxes [[material, box], ...] out of a mesh of the town: it comes back as a mesh of its
## own, with its origin at `at`, and leaves nothing behind. The town keeps its meshes from one visit to the
## next, so the piece is kept with the mesh it was taken from.
func _lift_out(from: MeshInstance3D, label: String, boxes: Array, at: Vector3) -> MeshInstance3D:
	if from == null or not from.mesh is ArrayMesh:
		push_warning("WindThings: no mesh for %s" % label)
		return null
	var mesh := from.mesh as ArrayMesh
	var piece: ArrayMesh = mesh.get_meta(label) if mesh.has_meta(label) else null
	if piece == null:
		piece = ArrayMesh.new()
		var world := from.global_transform
		for s in mesh.get_surface_count():
			var mine: Array = boxes.filter(func(b: Array) -> bool: return b[0] == mesh.surface_get_material(s).resource_name).map(func(b: Array) -> AABB: return b[1])
			if mine.is_empty():
				continue
			var part := _pick(mesh.surface_get_arrays(s), world, mine, at)
			if part.is_empty():
				continue
			piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[0])
			piece.surface_set_material(piece.get_surface_count() - 1, mesh.surface_get_material(s))
			_collapse(mesh, s, part[1])
			var shade := mesh.shadow_mesh
			if shade and s < shade.get_surface_count():
				var same := _pick(shade.surface_get_arrays(s), world, mine, at)
				if same:
					_collapse(shade, s, same[1])
		mesh.set_meta(label, piece)
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = piece
	mi.visibility_range_end = from.visibility_range_end if from.visibility_range_end > 0.0 else 90.0
	return mi


## [the arrays of the triangles inside the boxes, the vertices they had], or nothing.
func _pick(a: Array, world: Transform3D, boxes: Array, at: Vector3) -> Array:
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var inside := PackedByteArray()
	inside.resize(pts.size())
	for i in pts.size():
		var p := world * pts[i]
		inside[i] = int(boxes.any(func(b: AABB) -> bool: return b.has_point(p)))
	var now := {}                              # the vertex there -> the vertex here
	var order := PackedInt32Array()
	for t in range(0, index.size(), 3):
		if inside[index[t]] and inside[index[t + 1]] and inside[index[t + 2]]:
			for k in 3:
				var i := index[t + k]
				if not now.has(i):
					now[i] = now.size()
				order.append(now[i])
	if now.is_empty():
		return []
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var old := PackedInt32Array(now.keys())
	for kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if a[kind] == null:
			continue
		var each: int = a[kind].size() / pts.size()
		var kept: Variant = a[kind].duplicate()
		kept.resize(old.size() * each)
		for n in old.size():
			for e in each:
				kept[n * each + e] = a[kind][old[n] * each + e]
		out[kind] = kept
	for n in old.size():
		out[Mesh.ARRAY_VERTEX][n] = world * pts[old[n]] - at
		if out[Mesh.ARRAY_NORMAL] != null:
			out[Mesh.ARRAY_NORMAL][n] = world.basis * (out[Mesh.ARRAY_NORMAL][n] as Vector3)
	out[Mesh.ARRAY_INDEX] = order
	old.sort()
	return [out, old]


## Draw these vertices together in one point: their triangles are gone, at every level of detail.
func _collapse(mesh: ArrayMesh, s: int, old: PackedInt32Array) -> void:
	var format := mesh.surface_get_format(s)
	if format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES:
		push_warning("WindThings: %s is compressed" % mesh.resource_name)
		return
	var stride := RenderingServer.mesh_surface_get_format_vertex_stride(format, mesh.surface_get_array_len(s))
	var point := PackedByteArray()
	point.resize(stride)
	var home: Vector3 = mesh.get_aabb().get_center()
	for k in 3:
		point.encode_float(k * 4, home[k])
	var first := 0
	while first < old.size():
		var last := first
		while last + 1 < old.size() and old[last + 1] == old[last] + 1:
			last += 1
		var row := PackedByteArray()
		for n in last - first + 1:
			row.append_array(point)
		mesh.surface_update_vertex_region(s, old[first] * stride, row)
		first = last + 1


func _swing() -> void:
	var at := Vector3(22.30, 2.55, 0.90)
	var box := AABB(Vector3(21.6, 0.4, 0.55), Vector3(1.4, 2.16, 0.65))
	var seat := _lift_out(_town.get_node_or_null("mprop_8_7"), "swing", [["chrome_dull", box], ["wood_weathered", box]], at)
	var h := Hanging.new()
	h.long = 1.85
	h.light = 0.010
	h.loss = 0.22
	h.ways = Vector2(0, 1)
	h.most = 0.30
	h.girth = 0.28
	h.wide = 0.68
	h.hint = "Push the swing"
	_hang(h, "PorchSwing", at, [seat])


func _sign() -> void:
	var at := Vector3(29.27, 4.665, -0.05)
	var board := AABB(Vector3(29.2, 3.9, -0.26), Vector3(0.14, 0.82, 1.06))
	var eyes := AABB(Vector3(29.2, 4.40, 0.30), Vector3(0.14, 0.26, 0.5))
	var h := Hanging.new()
	h.long = 0.45
	h.light = 0.045
	h.loss = 0.35
	h.ways = Vector2(1, 0)
	h.most = 0.75
	_hang(h, "BookshopSign", at, [_lift_out(_town.get_node_or_null("house_L9"), "sign", [["door", board], ["trim", board], ["metal_rust", eyes]], at)])


func _shutter() -> void:
	var hinge := Vector3(-21.71, 4.7, 23.17)
	var box := AABB(Vector3(-22.12, 3.80, 23.095), Vector3(0.445, 1.85, 0.095))
	shutter = _lift_out(_town.get_node_or_null("house_L10"), "shutter", [["trim", box], ["interior_dark", box]], hinge)
	if shutter:
		add_child(shutter)
		shutter.position = hinge


func _foot(tree: String) -> Vector4:
	for t: Array in TownTrees.standing:
		if t[2] == tree:
			var at := (t[1] as Transform3D).origin
			return Vector4(at.x, at.y, at.z, 1.0)
	return Vector4.ZERO


func _ghost() -> void:
	var was := _town.get_node_or_null("mprop_9_7") as Node3D
	if was:
		was.visible = false
	var at := Vector3(24.30, 3.36, 5.61)
	var h := Hanging.new()
	h.long = 0.95
	h.light = 0.055
	h.loss = 0.45
	h.twist = 0.8
	_hang(h, "SheetGhost", at, [_part("ghost", _look("flutter", true, {"reach": 0.11, "foot": _foot("tree_2"), "hook": at}), 60.0)])


func _tyre() -> void:
	# round the bough, which goes up as it goes out
	var bough := Vector3(0.67, 0.64, -0.37).normalized()
	var up := (Vector3.UP - bough * bough.y).normalized()
	var at := Vector3(-7.52, 2.77, 6.34) - up * 0.0625
	var tied := {"foot": _foot("tree_0"), "hook": at, "rough": 0.9}
	var hitch := _part("tyre_hitch", _look("hung", true, tied), 40.0, false)
	add_child(hitch)
	hitch.transform = Transform3D(Basis(bough, up * 1.25, bough.cross(up) * 1.25), at)
	var h := Hanging.new()
	h.long = 2.40
	h.light = 0.006
	h.loss = 0.10
	h.most = 0.85
	h.twist = 0.35
	h.girth = 0.30
	h.hint = "Push the tyre"
	_hang(h, "TyreSwing", at, [_part("tyre", _look("hung", true, tied), 60.0)])


## The baskets of house_fronts.gd: each has its hook for its origin.
func _ferns() -> void:
	for basket: Node3D in get_tree().get_first_node_in_group("outdoor_world").find_children("HangingFern*", "Node3D", true, false):
		var at := basket.global_position
		var h := Hanging.new()
		h.long = 0.52
		h.light = 0.022
		h.open = 0.8
		h.loss = 0.7
		h.twist = 0.5
		_hang(h, "Fern%d" % hung.size(), at, [])
		basket.reparent(h)


func _chimes() -> void:
	var at := Vector3(1.25, 2.58, 2.215)           # beside the steps of 14, on the beam of the porch
	var wood := _look("hung", false, {"rough": 0.7})
	var tubes := _look("hung", false, {"rough": 0.34, "metal": 0.35, "dye": Vector3(1.1, 1.1, 1.1)})
	chimes = Chimes.new()
	chimes.long = 0.30
	chimes.light = 0.012
	chimes.loss = 0.8
	chimes.open = 0.7
	chimes.struck = _rung
	_hang(chimes, "WindChimes", at, [_part("chimes_top", wood, 24.0, false)])
	for k in 5:
		var tube := Hanging.new()
		tube.long = 0.11 + 0.03 * (4 - k)
		tube.light = 0.004
		tube.loss = 0.9
		chimes.add_child(tube)
		var ring := chimes.ring(k)
		tube.hang(Transform3D(Basis.IDENTITY, Vector3(ring.x, Chimes.DISC, ring.y)), k)
		tube.add_child(_part("chimes_tube_%d" % k, tubes, 24.0, false))
		chimes.tubes.append(tube)
	chimes.sail = Hanging.new()
	chimes.sail.long = 0.50
	chimes.sail.light = 0.03
	chimes.sail.loss = 0.45
	chimes.sail.twist = 1.4
	chimes.sail.most = 0.6
	chimes.add_child(chimes.sail)
	chimes.sail.hang(Transform3D(Basis.IDENTITY, Vector3(0, Chimes.DISC, 0)), 9)
	chimes.sail.add_child(_part("chimes_sail", wood, 24.0, false))


func _flag_out() -> void:
	_flag_at = Vector3(17.265, 1.42, 2.075)
	var way := Vector3(0.0, cos(deg_to_rad(43.0)), sin(deg_to_rad(43.0)))
	var staff := _part("flag_staff", _look("hung", true, {"rough": 0.6}), 70.0)
	_flag = _look("flag", true, {"staff": way, "tip": way * 1.67, "through": 0.4})
	var cloth := _part("flag", _flag, 110.0)
	cloth.custom_aabb = AABB(Vector3(-1.9, -0.8, -1.2), Vector3(3.8, 3.0, 4.2))
	for part: MeshInstance3D in [staff, cloth]:
		add_child(part)
		part.position = _flag_at


## Two new ropes on the hospital's flagpole, for the ones that hung there stiff.
func _halyards() -> void:
	var old := AABB(Vector3(13.86, 0.75, 20.42), Vector3(0.13, 7.65, 0.13))
	var gone := _lift_out(_town.get_node_or_null("house_L5"), "halyard", [["wire", old]], POLE)
	if gone:
		gone.free()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 44
	for rope in 2:
		var out := Vector2(-1.0, 0.25 if rope == 0 else -0.35).normalized()
		for i in rows + 1:
			var f := float(i) / rows
			var y := lerpf(ROPES.x, ROPES.y, f)
			var middle := out * lerpf(0.085, 0.062, f)
			for k in 4:
				var a := TAU * k / 4.0
				st.set_uv2(Vector2(f, rope))
				st.set_normal(Vector3(cos(a), 0, sin(a)))
				st.add_vertex(Vector3(middle.x + cos(a) * 0.0055, y, middle.y + sin(a) * 0.0055))
	for rope in 2:
		for i in rows:
			for k in 4:
				var a := (rope * (rows + 1) + i) * 4 + k
				var b := (rope * (rows + 1) + i) * 4 + (k + 1) % 4
				for v: int in [a, a + 4, b, b, a + 4, b + 4]:
					st.add_index(v)
	_ropes = ShaderMaterial.new()
	_ropes.shader = load("res://scripts/climate/halyard.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "Halyards"
	mi.mesh = st.commit()
	mi.material_override = _ropes
	mi.visibility_range_end = 55.0
	mi.extra_cull_margin = 0.6
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = POLE


func _ribbons() -> void:
	var look := _look("flutter", true, {"reach": 0.06, "quick": 1.7, "through": 0.35})
	for r: Array in RIBBONS:
		var band := _part("ribbon", look, 50.0, false)
		add_child(band)
		var wide: float = (r[1] + 0.004) / 0.14
		band.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(r[2])).scaled(Vector3(wide, minf(wide, 1.35), wide)), r[0])


func _washing() -> void:
	var old := get_tree().get_first_node_in_group("outdoor_world").find_child("clothesline_sheet", true, false) as Node3D
	if old:
		old.visible = false
	for line: Dictionary in LINES:
		var a: Vector3 = line["from"]
		var b: Vector3 = line["to"]
		var w := Washing.new()
		w.name = "Washing"
		w.half = a.distance_to(b) / 2.0
		w.day = line.get("day", false)
		w.mesh = _peg_out(line["pieces"], w.half, line["sag"], line.get("at", 0.5))
		w.paint = _look("washing")
		w.material_override = w.paint
		w.custom_aabb = AABB(Vector3(-w.half, -1.9, -1.6), Vector3(w.half * 2.0, 2.4, 3.2))
		w.visibility_range_end = 95.0
		add_child(w)
		w.transform = Transform3D(Basis(Vector3.UP, -atan2(b.z - a.z, b.x - a.x)), (a + b) / 2.0)
		washing.append(w)


## Everything on one line as one mesh, with fewer triangles the further off it is.
func _peg_out(pieces: Array, half: float, sag: float, where: float) -> Mesh:
	var widths: Array = pieces.map(func(what: String) -> float: return (_shapes[what] as Mesh).get_aabb().size.x)
	var spare: float = half * 2.0 - 0.24 - widths.reduce(func(sum: float, wide: float) -> float: return sum + wide, 0.0)
	var gap := clampf(spare / maxf(pieces.size() - 1.0, 1.0), 0.03, 0.16)
	var x: float = -half + 0.12 + (spare - gap * (pieces.size() - 1)) * where
	var pts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var own := PackedFloat32Array()
	var index := PackedInt32Array()
	for n in pieces.size():
		var shape: Mesh = _shapes[pieces[n]]
		var a := shape.surface_get_arrays(0)
		var box := shape.get_aabb()
		var to := x - box.position.x
		var first := pts.size()
		var heavy: float = {"jeans": 0.62, "towel_a": 0.8, "towel_b": 0.8, "suit": 0.8, "sheet": 1.15, "socks": 1.2, "gown": 1.2}.get(pieces[n], 1.0)
		var local: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var loose: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i in local.size():
			var p := local[i]
			var along := (p.x + to) / half
			own.append_array([maxf(-p.y, 0.0), fposmod(n * 0.37 + half * 0.21 + where, 1.0), heavy, loose[i].b])
			pts.append(Vector3(p.x + to, p.y - sag * (1.0 - along * along), p.z))
		normals.append_array(a[Mesh.ARRAY_NORMAL])
		uvs.append_array(a[Mesh.ARRAY_TEX_UV])
		cols.append_array(loose)
		for i: int in a[Mesh.ARRAY_INDEX]:
			index.append(first + i)
		x += widths[n] + gap
	var all: Array = []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = pts
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_TEX_UV] = uvs
	all[Mesh.ARRAY_COLOR] = cols
	all[Mesh.ARRAY_CUSTOM0] = own
	all[Mesh.ARRAY_INDEX] = index
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, null, "washing", Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	maker.generate_lods(60.0, 25.0, [])
	return maker.get_mesh()


# --- What the wind does -----------------------------------------------------------------------------

## Everything as this hour and this weather have it.
func settle() -> void:
	soaked = _climate.wet
	for w in washing:
		w.out = _wanted_out(w)
		w.visible = w.out
		w.lean = 0.0


func _wanted_out(w: Washing) -> bool:
	if not w.day:
		return true
	var hour := _climate.presets.time_hours
	return hour > PUT_OUT.x and hour < PUT_OUT.y and _climate.rain < 0.05 and _climate.snowing < 0.05 and _climate.wet < 0.3 and _climate.snow < 0.1


## The wind at one place. It pushes with the square of its speed, and it is never the same in two places.
func _air(number: float) -> Vector2:
	var uneven := _noise.get_noise_2d(_time * 0.55, number) * 0.55 + _noise.get_noise_2d(_time * 1.9, number + 40.0) * 0.3
	var blow := maxf(_climate.strength * (1.0 + uneven), 0.0)
	return _climate.wind.rotated(_noise.get_noise_2d(_time * 0.4, number + 80.0) * 0.6) * blow * blow


func update(cam: Camera3D, delta: float) -> void:
	_time += delta
	_cam = cam
	_eye = cam.global_position
	_get_wet(delta)
	if _climate._still:
		return
	var player := _climate.main.get("player") as Node3D
	var feet := player.global_position if player else Vector3(0, -99, 0)
	for h in hung:
		if _eye.distance_squared_to(h.global_position) > NEAR * NEAR:
			continue
		var air := _air(h.which)
		var restless := _noise.get_noise_2d(_time * 0.6, h.which + 120.0) * 2.0
		if h == chimes:
			if _eye.distance_squared_to(h.global_position) < HEARD * HEARD:
				# under the porch roof it goes round in eddies, and not so hard
				var eddy := air.normalized().rotated(_noise.get_noise_2d(_time * 2.0, 300.0) * 4.0)
				chimes.ring_out(delta, eddy * sqrt(air.length()) * (1.0 + _noise.get_noise_2d(_time * 2.3, 330.0)), restless)
			continue
		h.step(delta, air, restless)
		if h.give_way(feet, 0.27, delta):
			h.place()
		if h.ended > 0.03:
			_creak(h)
	for w in washing:
		if _eye.distance_squared_to(w.global_position) > 110.0 * 110.0:
			continue
		if w.out != _wanted_out(w) and not _watched(w.global_position):
			w.out = not w.out
			w.visible = w.out
		if w.out:
			w.step(delta, _air(w.position.z), feet)
	_fly(delta)
	_slap(delta)
	_bang(delta)


func _watched(at: Vector3) -> bool:
	return _eye.distance_to(at) < 60.0 and (-_cam.global_basis.z).angle_to(at - _eye) < 1.1


## Rain soaks it in a minute; it takes an hour of the town's time to dry. What is wet freezes stiff.
func _get_wet(delta: float) -> void:
	soaked = move_toward(soaked, 1.0 if _climate.rain > 0.1 else 0.0, delta / (45.0 if _climate.rain > 0.1 else 200.0))
	var stiff := smoothstep(-0.5, -4.0, _climate.temperature) * maxf(soaked, _climate.snow * 0.6)
	var shown := soaked + 2.0 * stiff
	if absf(shown - _soaked_shown) < 0.02:
		return
	_soaked_shown = shown
	for m in _wets:
		m.set_shader_parameter("soaked", soaked)
	for w in washing:
		w.paint.set_shader_parameter("stiff", stiff)


func _creak(h: Hanging) -> void:
	var due: float = _creak_in.get(h, 0.0)
	if _time < due:
		return
	var at := h.weight()
	match String(h.name):
		"PorchSwing":
			_sound("swing", h.global_position, lerpf(-22.0, -5.0, clampf(h.ended / 0.22, 0.0, 1.0)))
			_creak_in[h] = _time + 0.5
		"TyreSwing":
			_sound("swing", h.global_position, lerpf(-26.0, -10.0, clampf(h.ended / 0.4, 0.0, 1.0)), 0.62)
			_creak_in[h] = _time + 0.9
		"BookshopSign":
			if h.ended > 0.12:
				_sound("sign", at, lerpf(-22.0, -4.0, clampf(h.ended / 0.5, 0.0, 1.0)))
				_creak_in[h] = _time + _rng.randf_range(0.3, 1.1)


func _rung(k: int, speed: float) -> void:
	notes += 1
	_sound("chime", chimes.global_position + Vector3(0, -0.35, 0), lerpf(-24.0, -5.0, clampf(sqrt(speed / 0.35), 0.0, 1.0)), 1.0, k)


## The flag: it hangs in its folds, or it stands out and beats.
func _fly(delta: float) -> void:
	if _eye.distance_squared_to(_flag_at) > 120.0 * 120.0:
		return
	var air := _air(5.0)
	var blow := sqrt(air.length())
	_stands = move_toward(_stands, smoothstep(0.75, 2.9, blow), delta * (0.9 if blow > 1.2 else 0.45))
	_beat = fposmod(_beat + (3.0 + 5.2 * blow) * delta, TAU * 100.0)
	_flag.set_shader_parameter("stands", _stands)
	_flag.set_shader_parameter("beat", _beat)
	_flag.set_shader_parameter("wind_way", Vector3(air.x, 0, air.y).normalized() if air.length() > 0.01 else Vector3.RIGHT)
	_flap_in -= delta * blow
	if _flap_in < 0.0:
		_flap_in = _rng.randf_range(0.9, 3.0)
		if _stands > 0.45:
			_sound("flap", _flag_at + Vector3(0.6, 1.2, 1.2), lerpf(-20.0, -5.0, clampf(_stands * blow / 3.2, 0.0, 1.0)))


## The ropes of the flagpole belly out, swing back and slap it.
func _slap(delta: float) -> void:
	if _eye.distance_squared_to(POLE) > 60.0 * 60.0:
		return
	_clank_in -= delta
	var h := minf(delta, 0.033)
	for n in 2:
		var air := _air(60.0 + 7.0 * n)
		var out := Vector2(-1.0, 0.25 if n == 0 else -0.35).normalized()
		var at: Vector2 = _rope[n]
		var goes: Vector2 = _rope[2 + n]
		goes += ((air * 0.013 - at) * (52.0 + 9.0 * n) - goes * 0.7) * h
		at += goes * h
		var into := -(at.dot(out)) - 0.022                     # towards the pole, beyond the room there is
		if into > 0.0 and at.length() < 0.16:
			at += out * into
			var speed := -goes.dot(out)
			if speed > 0.0:
				goes += out * speed * 1.45
				if speed > 0.10 and _clank_in <= 0.0:
					_clank_in = _rng.randf_range(0.10, 0.35)
					_sound("pole", POLE + Vector3(0, 3.0, 0), lerpf(-24.0, -4.0, clampf(speed / 1.1, 0.0, 1.0)))
		_rope[n] = at.limit_length(0.35)
		_rope[2 + n] = goes
		var second := goes * 0.035
		_ropes.set_shader_parameter("first" if n == 0 else "second", Vector4(at.x, at.y, second.x, second.y))


## The shutter on the upper floor of number 13, whose catch has gone.
func _bang(delta: float) -> void:
	if shutter == null or _eye.distance_squared_to(shutter.position) > NEAR * NEAR:
		return
	var air := _air(33.0).rotated(_noise.get_noise_2d(_time * 0.2, 210.0) * 4.0)          # along a wall it goes round in circles
	if air.length() < 3.0 and absf(_swinging) < 0.02:
		return                                 # its hinges are rusty
	var h := minf(delta, 0.05)
	_swinging += (air.x * sin(ajar) - air.y * cos(ajar)) * 0.45 * h - _swinging * 0.9 * h
	ajar += _swinging * h
	var end := deg_to_rad(165.0)
	if ajar < 0.0 or ajar > end:
		var hard := absf(_swinging)
		ajar = clampf(ajar, 0.0, end)
		_swinging *= -0.2
		if hard > 0.5:
			bangs += 1
			_sound("shutter", shutter.position + Vector3(-0.2, 0, 0), lerpf(-14.0, 1.0, clampf(hard / 2.5, 0.0, 1.0)))
	shutter.basis = Basis(Vector3.UP, -ajar)


func _sound(what: String, at: Vector3, db: float, pitch := 1.0, which := -1) -> void:
	heard[what] = int(heard.get(what, 0)) + 1
	if _eye.distance_squared_to(at) > HEARD * HEARD:
		return
	var file := "%s_%d" % [what, which if which >= 0 else _rng.randi() % int(SOUNDS[what])]
	if not _voices.has(file):
		_voices[file] = load(DIR + "audio/%s.ogg" % file)
	var p := AudioStreamPlayer3D.new()
	p.stream = _voices[file]
	p.bus = "Weather"                          # dull from indoors, like the rest of it
	p.volume_db = db
	p.pitch_scale = pitch * _rng.randf_range(0.97, 1.03)
	p.unit_size = 5.0
	p.max_distance = HEARD + 6.0
	add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)


## A shot goes by: what it hits swings.
func shot(from: Vector3, way: Vector3, reach: float) -> void:
	var to := from + way * reach
	var push := Vector2(way.x, way.z)
	for h in hung:
		var at := h.weight()
		if Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) < (0.14 if h == chimes else 0.34):
			h.push(push, 0.9 / h.long)
			if h == chimes:
				chimes.sail.push(push, 9.0)
	for w in washing:
		if not w.out:
			continue
		var over: Variant = Plane(w.global_basis.z, w.global_position).intersects_segment(from, to)
		if over != null:
			var on := w.global_transform.affine_inverse() * (over as Vector3)
			if absf(on.x) < w.half and on.y < 0.0 and on.y > -1.4:
				w.rate += signf(way.dot(w.global_basis.z)) * 0.7
