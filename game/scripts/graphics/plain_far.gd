class_name PlainFar
extends Node
## What stands far off, made simple, on the lower graphics levels ("plain_from" in graphics_quality.gd).
##
## A house in town is made of some twenty materials, number 14 of a hundred pieces and more, and each of them is an order of
## its own to the graphics driver, however little of it is to be seen. On an old PC those orders take longer than the painting,
## and across the street nobody can tell. So a house, a gate, a car gets a second body of one piece, made from the real one: a
## coarser shape, with the middle colour of each material in its corners, or what its picture shows there. From `plain_from`
## metres on that one is drawn in place of all the others (the engine changes them over: visibility_parent).
## Lamps and wire mesh keep their own materials; what is stuck on a wall stays away. The windows of number 14 are dark or
## shine, as the lamp in the room behind them.

const SHADER := preload("res://scripts/graphics/plain_far.gdshader")
## The town's pieces that get one, by the beginning of their names, if they are made of so many materials.
const PIECES: Array[String] = ["house_", "district_", "entry_", "close_", "barrier_", "mprop_", "detail_", "car_"]
const AT_LEAST := 3
const GLASS := Color(0.17, 0.19, 0.20, 0.10)        # a dark window that shows the sky; alpha: how rough
const STUCK_ON: Array[String] = ["decal_", "m_decal_", "glass_crack", "house_numbers", "plate"]
const A_FRAME := 6                   # milliseconds of each frame to make them in
const ROOMS := 16                    # lamps, as in the shader

var bodies: Array[MeshInstance3D] = []

var _root: Node3D                    # the town
var _fine := 0.1                     # metres: a shape may be so far off the real one, where it begins to stand in
var _seen := -1
var _wait := 0
var _todo: Array[Callable] = []
var _plain: ShaderMaterial
var _pictures := {}                  # texture -> a very small copy of it
var _cloth: Array = []               # of number 14: [box, colour] of each curtain and blind, while its body is made
var _rooms: Array[Light3D] = []      # the lamps in its rooms; the panes of its body know theirs by number
var _homely: ShaderMaterial          # that body's paint
var _look_in := 0.0


static func attach(main: Node, world: Node3D) -> PlainFar:
	var far := PlainFar.new()
	far.name = "PlainFar"
	far.process_mode = Node.PROCESS_MODE_ALWAYS
	far._root = world
	main.add_child(far)
	return far


func _process(delta: float) -> void:
	_look_in -= delta
	if _homely and _look_in <= 0.0:
		_look_in = 0.25
		_light_rooms()
	if _seen != GraphicsQuality.revision:
		_seen = GraphicsQuality.revision
		_wait = 2                    # until every piece knows how far off it is drawn (view_distance.gd)
	elif _wait > 0:
		_wait -= 1
		if _wait == 0:
			_begin(GraphicsQuality.value("plain_from"))
	var from := Time.get_ticks_msec()
	while not _todo.is_empty() and Time.get_ticks_msec() - from < A_FRAME:
		(_todo.pop_back() as Callable).call()
		if _todo.is_empty():
			_pictures.clear()


## Everything still to be made?
func busy() -> bool:
	return _seen != GraphicsQuality.revision or _wait > 0 or not _todo.is_empty()


func _begin(from: float) -> void:
	for body in bodies:
		if is_instance_valid(body):
			for piece: Variant in body.get_meta("pieces"):
				if is_instance_valid(piece):
					(piece as GeometryInstance3D).visibility_parent = NodePath("")
			body.queue_free()
	_homely = null
	bodies.clear()
	_todo.clear()
	if from <= 0.0:
		return
	# as many pixels as the level lets every other shape be wrong, in a picture of its size
	var lines: int = value_or(GraphicsQuality.value("lines"), 1080)
	_fine = maxf(float(GraphicsQuality.value("simpler")), 0.5) * 1.45 * from / lines
	if _plain == null:
		_plain = ShaderMaterial.new()
		_plain.shader = SHADER
	var town := _root.get_node_or_null("Town")
	if town:
		for piece: Node in town.get_children():
			if piece is MeshInstance3D and PIECES.any(func(start: String) -> bool: return String(piece.name).begins_with(start)):
				_todo.append(_single.bind(piece, from))
	var traffic := _root.get_node_or_null("StreetTraffic")
	if traffic:
		for car: Node in traffic.get_children():
			var model := car.get_node_or_null("Model") as Node3D
			if model:
				_todo.append(_car.bind(model, from, String(car.name).begins_with("ParkedCar") and not car.get("kind") in ["cruiser", "tow"]))
	var house := _root.get_node_or_null("House") as Node3D
	if house:
		_todo.append(_house.bind(house, from))


static func value_or(lines: int, otherwise: int) -> int:
	return lines if lines > 0 else otherwise


func _single(piece: MeshInstance3D, from: float) -> void:
	if not is_instance_valid(piece) or piece.mesh == null or piece.mesh.get_surface_count() < AT_LEAST:
		return
	var end := piece.visibility_range_end
	if end > 0.0 and end < from + 8.0:
		return                       # it is gone before that
	var parts: Array[MeshInstance3D] = [piece]
	var body := _make(parts, piece.get_parent() as Node3D, from)
	if body:
		body.visibility_range_end = end
		body.visibility_range_end_margin = piece.visibility_range_end_margin
		_stand_in(body, [piece])


func _car(model: Node3D, from: float, dark: bool) -> void:
	if not is_instance_valid(model):
		return
	var parts: Array[MeshInstance3D] = []
	var pieces: Array[GeometryInstance3D] = []
	var end := 0.0
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.skin != null or part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		pieces.append(part)
		if part.is_visible_in_tree() and _reaches(part, from):
			parts.append(part)
		end = maxf(end, part.visibility_range_end)
	if parts.is_empty():
		return
	var body := _make(parts, model, from, dark)
	if body:
		body.visibility_range_end = end
		body.visibility_range_end_margin = 10.0
		_stand_in(body, pieces)


## Number 14, from outside: what is in its rooms is not seen from there.
func _house(house: Node3D, from: float) -> void:
	var parts: Array[MeshInstance3D] = []
	var pieces: Array[GeometryInstance3D] = []
	for thing: GeometryInstance3D in house.find_children("*", "GeometryInstance3D", true, false):
		if thing.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		pieces.append(thing)
		var part := thing as MeshInstance3D
		if part and part.mesh and part.is_visible_in_tree() and part.skin == null:
			if part.layers & 1 and _reaches(part, from):
				parts.append(part)
			if String(part.name).begins_with("curtain_") or String(part.name).begins_with("blind_"):
				_cloth.append([(part.global_transform * part.get_aabb()).grow(0.3), _whole_tone(part.get_active_material(0))])
	_rooms.clear()
	for lamp: Light3D in house.find_children("*", "Light3D", true, false):
		if not "porch" in lamp.name and _rooms.size() < ROOMS:
			_rooms.append(lamp)
	var body := _make(parts, house, from)
	_cloth.clear()
	if body:
		body.layers &= ~HouseLights.HOME_LAYER             # the lamps in its rooms do not light its walls
		_homely = _plain.duplicate()
		body.set_surface_override_material(0, _homely)
		_light_rooms()
		_stand_in(body, pieces)


## The lamps of number 14, seen in its windows.
func _light_rooms() -> void:
	var lit := PackedVector4Array()
	lit.resize(ROOMS)
	for i in _rooms.size():
		if is_instance_valid(_rooms[i]) and _rooms[i].is_visible_in_tree():
			var c := _rooms[i].light_color.srgb_to_linear() * minf(_rooms[i].light_energy, 0.9)
			lit[i] = Vector4(c.r, c.g, c.b, 0.0)
	_homely.set_shader_parameter("rooms", lit)


## Which lamp is behind this pane (its number, from 1), and is there cloth in front of the room?
func _behind(pane: Vector3) -> Vector2:
	var best := 0
	var near := 6.5
	for i in _rooms.size():
		var to := _rooms[i].global_position - pane
		if absf(to.y) < 2.3 and Vector2(to.x, to.z).length() < near:
			near = Vector2(to.x, to.z).length()
			best = i + 1
	return Vector2(best, 0.0)


## Is it still drawn there? The smallest things are not (view_distance.gd).
static func _reaches(part: MeshInstance3D, from: float) -> bool:
	return part.visibility_range_end <= 0.0 or part.visibility_range_end > from


func _stand_in(body: MeshInstance3D, pieces: Array) -> void:
	body.set_meta("pieces", pieces)
	bodies.append(body)
	for piece: GeometryInstance3D in pieces:
		piece.visibility_parent = piece.get_path_to(body)


# --- One body out of many ------------------------------------------------------------

## `dark`: its lamps are never lit.
func _make(parts: Array[MeshInstance3D], into: Node3D, from: float, dark := false) -> MeshInstance3D:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var windows := PackedVector2Array()                  # of number 14: the lamp behind the pane
	var corners := PackedInt32Array()
	var made := ImporterMesh.new()
	var own := {}                    # a material that stays as it is -> [points, normals, uvs, colours, corners]
	var layers := 0
	var box := AABB()
	for part in parts:
		var to := into.global_transform.affine_inverse() * part.global_transform
		var mine := to * part.get_aabb()
		box = mine if box.size == Vector3.ZERO else box.merge(mine)
		layers |= part.layers
		for s in part.mesh.get_surface_count():
			var m := part.get_active_material(s)
			var tone: Variant = _tone(m, dark)
			if tone == null:
				continue
			var a := part.mesh.surface_get_arrays(s)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var index := _coarse(part.mesh, s, a)
			if index.is_empty() or a[Mesh.ARRAY_NORMAL] == null:
				continue
			# only the corners the coarser shape still has
			var place := PackedInt32Array()
			place.resize(at.size())
			place.fill(-1)
			var kept := PackedInt32Array()
			for i in index.size():
				var v := index[i]
				if place[v] < 0:
					place[v] = kept.size()
					kept.append(v)
				index[i] = place[v]
			var p := PackedVector3Array()
			var n := PackedVector3Array()
			p.resize(kept.size())
			n.resize(kept.size())
			var up: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in kept.size():
				p[i] = at[kept[i]]
				n[i] = up[kept[i]]
			p = to * p
			n = Transform3D(to.basis, Vector3.ZERO) * n
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var worn: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			if tone is Material:
				if not own.has(m):
					own[m] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
				var row: Array = own[m]
				var first: int = (row[0] as PackedVector3Array).size()
				for i in index.size():
					index[i] += first
				row[0].append_array(p)
				row[1].append_array(n)
				for v in kept:
					row[2].append(uv[v] if not uv.is_empty() else Vector2.ZERO)
					row[3].append(worn[v] if not worn.is_empty() else Color.WHITE)
				row[4].append_array(index)
				continue
			var before := points.size()
			for i in index.size():
				index[i] += before
			corners.append_array(index)
			points.append_array(p)
			normals.append_array(n)
			var coat := _coat(m, tone, kept, at, uv, worn)
			if not _rooms.is_empty() and into.name == &"House":
				var out := into.global_transform
				for i in kept.size():
					var w := Vector2.ZERO
					if tone == GLASS:
						w = _behind(out * p[i])
						for cloth: Array in _cloth:
							if (cloth[0] as AABB).has_point(out * p[i]):
								coat[i] = Color((cloth[1] as Color) * 0.8, 0.35)
								w.y = 1.0
								break
					windows.append(w)
			colours.append_array(coat)
	if corners.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	if not windows.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = windows
	arrays[Mesh.ARRAY_INDEX] = corners
	made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _plain, "plain")
	for m: Material in own:
		var row: Array = own[m]
		arrays = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = row[0]
		arrays[Mesh.ARRAY_NORMAL] = row[1]
		arrays[Mesh.ARRAY_TEX_UV] = row[2]
		arrays[Mesh.ARRAY_COLOR] = row[3]
		arrays[Mesh.ARRAY_INDEX] = row[4]
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, m, "own")
	made.generate_lods(25.0, 60.0, [])                   # of one piece now, it gets far coarser than each of its parts could
	var body := MeshInstance3D.new()
	body.name = "Plain"
	body.mesh = made.get_mesh()
	body.layers = layers
	body.custom_aabb = box           # the engine measures to its middle, and to that of the pieces
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	body.visibility_range_begin = from
	body.visibility_range_begin_margin = 1.5
	ViewDistance.leave_alone(body)
	into.add_child(body)
	return body


## The corners of the coarsest shape the surface has that is still near enough.
func _coarse(mesh: Mesh, s: int, arrays: Array) -> PackedInt32Array:
	var bytes := PackedByteArray()
	var data := RenderingServer.mesh_get_surface(mesh.get_rid(), s)
	for lod: Dictionary in data.get("lods", []):
		if float(lod["edge_length"]) <= _fine:
			bytes = lod["index_data"]
	if bytes.is_empty():
		return arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
	var wide: int = (data["index_data"] as PackedByteArray).size() / maxi(data["index_count"], 1)
	var out := PackedInt32Array()
	out.resize(bytes.size() / wide)
	for i in out.size():
		out[i] = bytes.decode_u16(i * 2) if wide == 2 else bytes.decode_u32(i * 4)
	return out


# --- Colours ------------------------------------------------------------------------

## A material that stays as it is, null for what is left out, or its colour with its roughness.
static func _tone(m: Material, dark := false) -> Variant:
	var called := m.resource_name if m else ""
	if STUCK_ON.any(func(start: String) -> bool: return called.begins_with(start)):
		return null
	if m is BaseMaterial3D:
		if called.contains("glass"):
			return GLASS
		if m.emission_enabled and not dark or called == "chainlink":
			return m
		if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			return null
		return Color(m.albedo_color, lerpf(m.roughness, 1.0, 0.1))
	if m is ShaderMaterial and m.shader:
		match m.shader.resource_path.get_file():
			"car_paint.gdshader":
				return Color(1, 1, 1, 0.42)
			"car_tyre.gdshader":
				return Color(1, 1, 1, 0.9)
			"car_glass.gdshader", "car_ice.gdshader":
				return GLASS
			"car_body.gdshader":
				return Color(m.get_shader_parameter("tint") as Color, float(m.get_shader_parameter("rough")))
			"car_lamp.gdshader" when dark:
				return Color(m.get_shader_parameter("lens") as Color, 0.3)
		return m
	return null


## One colour for all of it, as one sees it.
func _whole_tone(m: Material) -> Color:
	var tone: Variant = _tone(m)
	if not tone is Color:
		return Color(0.5, 0.5, 0.5)
	var small := _small((m as BaseMaterial3D).albedo_texture) if m is BaseMaterial3D else null
	return (tone as Color) * _middle(small) if small else (tone as Color)


## The colour of each corner that is kept.
func _coat(m: Material, tone: Color, kept: PackedInt32Array, at: PackedVector3Array, uv: PackedVector2Array, worn: PackedColorArray) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(kept.size())
	out.fill(tone)
	if tone == GLASS:
		return out
	var picture: Texture2D = null
	var wears := not worn.is_empty()
	var times := Vector2.ONE
	var shift := Vector2.ZERO
	var tiled := false
	var second := 0
	if m is BaseMaterial3D:
		picture = m.albedo_texture
		wears = wears and m.vertex_color_use_as_albedo
		times = Vector2(m.uv1_scale.x, m.uv1_scale.y)
		shift = Vector2(m.uv1_offset.x, m.uv1_offset.y)
		tiled = m.uv1_triplanar
	else:
		for named: String in ["paint_tex", "tyre_tex"]:
			if m.get_shader_parameter(named):
				picture = m.get_shader_parameter(named)
		if m.shader.resource_path.get_file() == "car_body.gdshader":
			wears = false            # there it says where the dirt is
			second = int(m.get_shader_parameter("second")) if m.get_shader_parameter("second") != null else 0
	var small := _small(picture)
	var middle := Color.WHITE
	if small:
		middle = small.get_pixel(0, 0) if small.get_width() == 1 else _middle(small)
		if not tiled and not uv.is_empty():
			var low := Vector2.INF
			var high := -Vector2.INF
			for v in kept:
				low = low.min(uv[v])
				high = high.max(uv[v])
			tiled = ((high - low) * times).abs()[((high - low) * times).abs().max_axis_index()] > 1.6      # a wall of boards, not a sheet of parts
	var srgb := GraphicsQuality.compatibility()          # OpenGL works with colours as one sees them
	var base := Color(tone.r * middle.r, tone.g * middle.g, tone.b * middle.b) if srgb else tone.srgb_to_linear() * middle.srgb_to_linear()
	var width := small.get_width() if small else 1
	var height := small.get_height() if small else 1
	var tint2: Color = m.get_shader_parameter("tint2") if second else Color.WHITE
	var belt: float = m.get_shader_parameter("belt") if second and m.get_shader_parameter("belt") != null else 1.02
	for i in kept.size():
		var v := kept[i]
		var c := base
		if small and not tiled and not uv.is_empty():
			var q := uv[v] * times + shift
			var seen := small.get_pixel(mini(int(fposmod(q.x, 1.0) * width), width - 1), mini(int(fposmod(q.y, 1.0) * height), height - 1))
			c = Color(tone.r * seen.r, tone.g * seen.g, tone.b * seen.b) if srgb else tone.srgb_to_linear() * seen.srgb_to_linear()
		elif second and at[v].y > belt:
			c = tint2 if srgb else tint2.srgb_to_linear()
		if wears:
			c = Color(c.r * worn[v].r, c.g * worn[v].g, c.b * worn[v].b)
		if not srgb:
			c = c.linear_to_srgb()
		out[i] = Color(c.r, c.g, c.b, tone.a)
	return out


## The picture, sixteen pixels wide.
func _small(picture: Texture2D) -> Image:
	if picture == null:
		return null
	if not _pictures.has(picture):
		var image := TextureDiet.thumb(picture)
		_pictures[picture] = image
	return _pictures[picture]


static func _middle(image: Image) -> Color:
	var one := image.duplicate() as Image
	one.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	return one.get_pixel(0, 0)
