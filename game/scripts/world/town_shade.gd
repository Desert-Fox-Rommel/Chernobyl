class_name TownShade
extends RefCounted
## The shadows of the town's houses, parked cars, fittings and pumpkins: each thing from one mesh, not from
## one for every material it has.
##
## A street lamp draws all that is in its reach once more for its shadows, and the moon or the sun several
## times over. On Ashgrove Street that was two of every three draw calls, a good part of them for houses of
## twenty-five materials that all throw one shadow. What is whole is copied once, when the town is ready, into
## a plain mesh that is not seen and only throws shadows. What has holes in it (wire, lattice, leaves) keeps the
## picture that cuts them. The copy hangs on the original and goes where that goes. (The walls of number 14
## have HouseShade, the cars that drive have CarLooks.shade.)
##
## `gather` does the same for things that lie together, a square of litter in ten materials, and `body` for
## people and animals.

## No shadow of their own: flush with what they are on, or clear.
const FLAT: Array[String] = ["decal_", "glass_crack", "paint_marking", "puddle", "poster_", "car_glass"]
## Cut by a picture, or see-through, but as good as whole in the shadow.
const SOLID: Array[String] = ["wine_bottles_", "window_glass", "m_glass_"]
const CUTS: Array[String] = ["ALPHA_SCISSOR", "ALPHA_HASH", "ALPHA_ANTIALIASING", "depth_prepass_alpha", "discard"]
const FINE := 0.008                  # metres: nothing smaller shows in the shadow of a body
const COARSE := 0.03                 # nor this from thirty steps off

static var _assigns: RegEx           # a shader that moves its mesh about
static var _shaders := {}            # what each shader does for the shadow


## These and everything under them that is of several materials, one of a kind or many. Returns [things, surfaces before, surfaces now].
static func attach(roots: Array[Node]) -> Vector3i:
	var sum := Vector3i.ZERO
	var things: Array[Node] = []
	for root in roots:
		if root is GeometryInstance3D:
			things.append(root)
		if root:
			things.append_array(root.find_children("*", "GeometryInstance3D", true, false))
	for part: GeometryInstance3D in things:
		var mesh := _mesh(part)
		if mesh == null or part.get_script() or not _throws(part):
			continue
		var kinds := PackedStringArray()
		for s in mesh.get_surface_count():
			kinds.append(_kind(part, mesh, s))
		var before := kinds.size() - kinds.count("none")
		if before > 0 and _left(kinds) == 0:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # all of it lies flat on something
			sum += Vector3i(1, before, 0)
			continue
		# Sheets that show from one side are kept apart from those that show from both, unless that saves next to nothing.
		if _left(kinds) > before - 2 and kinds.has("both"):
			for s in kinds.size():
				kinds[s] = "both" if kinds[s] == "one" else kinds[s]
		if _left(kinds) >= before:
			continue
		var made: Dictionary = mesh.get_meta("shades", {})       # many share a mesh: it keeps what was made of it
		var key := ",".join(kinds)
		if not made.has(key):
			made[key] = _merge(part, mesh, kinds)
			mesh.set_meta("shades", made)
		var whole: Mesh = made[key]
		if whole == null:
			continue
		var shade := _node(part, whole)
		_hang(shade, part)
		sum += Vector3i(1, before, whole.get_surface_count())
	return sum


## One shadow from several things that never move, nor any of them alone: they keep their places to `into`, which it hangs on.
static func gather(parts: Array, into: Node3D) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var corners := PackedInt32Array()
	var layers := 0
	var seen_to := 0.0
	for part: MeshInstance3D in parts:
		if not _throws(part) or range(part.mesh.get_surface_count()).any(func(s: int) -> bool: return not _kind(part, part.mesh, s) in ["one", "both"]):
			continue
		for s in part.mesh.get_surface_count():
			var a := part.mesh.surface_get_arrays(s)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(at.size()))
			var first := points.size()
			for i in index.size():
				index[i] += first
			points.append_array(part.transform * at)
			normals.append_array(Transform3D(part.transform.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			corners.append_array(index)
		layers |= part.layers
		seen_to = maxf(seen_to, part.visibility_range_end)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if corners.is_empty():
		return
	var shade := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(points, normals, corners))
	mesh.surface_set_material(0, _plain(true))
	shade.mesh = mesh
	shade.name = "Shade"
	shade.layers = layers
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shade.visibility_range_end = seen_to
	into.add_child(shade, true)


## One shadow from somebody on a skeleton, whatever they wear, and a simpler one than their body: nobody counts the
## buttons in it. `but` names the materials that throw none, `cut` those that keep the picture that shapes them.
static func body(part: MeshInstance3D, but: Array[String] = [], cut: Array[String] = []) -> void:
	if not part.mesh.has_meta("shade"):
		part.mesh.set_meta("shade", _simple(part, but, cut))
	var shade := MeshInstance3D.new()
	shade.mesh = part.mesh.get_meta("shade")
	shade.skin = part.skin
	shade.skeleton = NodePath("../" + String(part.skeleton))
	shade.custom_aabb = part.custom_aabb
	_hang(shade, part)


static func _hang(shade: GeometryInstance3D, part: GeometryInstance3D) -> void:
	shade.name = "Shade"
	shade.layers = part.layers
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shade.visibility_range_begin = part.visibility_range_begin
	shade.visibility_range_begin_margin = part.visibility_range_begin_margin
	shade.visibility_range_end = part.visibility_range_end
	shade.visibility_range_end_margin = part.visibility_range_end_margin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.add_child(shade)


static func _simple(part: MeshInstance3D, but: Array[String], cut: Array[String]) -> ArrayMesh:
	var made := ArrayMesh.new()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var near := PackedInt32Array()
	var far := PackedInt32Array()
	for s in part.mesh.get_surface_count():
		var called := String(part.mesh.surface_get_material(s).resource_name)
		if called in but or called in cut:
			continue
		var a := part.mesh.surface_get_arrays(s)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var up: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var on: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var by: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var place := PackedInt32Array()              # only the points that are left: a skeleton moves every one in every frame
		place.resize(at.size())
		place.fill(-1)
		var simpler := _simpler(part.mesh, s)
		for i in 2:
			var index := _corners(simpler, a, FINE if i == 0 else COARSE)
			for c in index.size():
				var v := index[c]
				if place[v] < 0:
					place[v] = points.size()
					points.append(at[v])
					normals.append(up[v])
					for k in range(v * 4, v * 4 + 4):
						bones.append(on[k])
						weights.append(by[k])
				index[c] = place[v]
			if i == 0:
				near.append_array(index)
			else:
				far.append_array(index)
	var arrays := _arrays(points, normals, near)
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {COARSE: far} if far.size() < near.size() else {})
	made.surface_set_material(0, _plain(true))
	for s in part.mesh.get_surface_count():
		if String(part.mesh.surface_get_material(s).resource_name) in cut:
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.mesh.surface_get_arrays(s))
			made.surface_set_material(made.get_surface_count() - 1, part.get_active_material(s))
	return made


## The simpler copies of a surface that came with the model: [[how far they stray, bytes, bytes to an index], ...].
static func _simpler(mesh: Mesh, s: int) -> Array:
	var data := RenderingServer.mesh_get_surface(mesh.get_rid(), s)
	return data.get("lods", []).map(func(lod: Dictionary) -> Array: return [lod["edge_length"], lod["index_data"], 2 if data["vertex_count"] <= 65536 else 4])


static func _corners(simpler: Array, a: Array, stray: float) -> PackedInt32Array:
	var best: Array = []
	for lod: Array in simpler:
		if lod[0] < stray and (best.is_empty() or lod[0] > best[0]):
			best = lod
	if best.is_empty():
		return a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
	var bytes: PackedByteArray = best[1]
	if best[2] == 4:
		return bytes.to_int32_array()
	var index := PackedInt32Array()
	index.resize(bytes.size() / 2)
	for i in index.size():
		index[i] = bytes.decode_u16(i * 2)
	return index


static func _plain(both: bool) -> StandardMaterial3D:
	var plain := StandardMaterial3D.new()
	plain.resource_name = "shade"
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED if both else BaseMaterial3D.CULL_BACK
	return plain


static func _throws(part: GeometryInstance3D) -> bool:
	return part.cast_shadow in [GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED]


## How many surfaces are left when all that is whole is one.
static func _left(kinds: PackedStringArray) -> int:
	return int(kinds.has("one")) + int(kinds.has("both")) + kinds.count("own")


static func _mesh(part: GeometryInstance3D) -> Mesh:
	if part is MeshInstance3D:
		return part.mesh if part.skin == null else null
	if part is MultiMeshInstance3D and part.multimesh and part.multimesh.transform_format == MultiMesh.TRANSFORM_3D:
		return part.multimesh.mesh
	return null


static func _node(part: GeometryInstance3D, whole: Mesh) -> GeometryInstance3D:
	if part is MeshInstance3D:
		var one := MeshInstance3D.new()
		one.mesh = whole
		return one
	var was: MultiMesh = (part as MultiMeshInstance3D).multimesh
	var mm := MultiMesh.new()
	mm.transform_format = was.transform_format
	mm.use_colors = was.use_colors
	mm.use_custom_data = was.use_custom_data
	mm.mesh = whole
	mm.instance_count = was.instance_count
	for i in was.instance_count:
		mm.set_instance_transform(i, was.get_instance_transform(i))
		if was.use_colors:
			mm.set_instance_color(i, was.get_instance_color(i))
		if was.use_custom_data:
			mm.set_instance_custom_data(i, was.get_instance_custom_data(i))
	mm.visible_instance_count = was.visible_instance_count
	mm.custom_aabb = was.custom_aabb
	var many := MultiMeshInstance3D.new()
	many.multimesh = mm
	return many


static func _material(part: GeometryInstance3D, mesh: Mesh, s: int) -> Material:
	if part is MeshInstance3D:
		return part.get_active_material(s)
	return part.material_override if part.material_override else mesh.surface_get_material(s)


## What a surface does for the shadow: "none" (see-through, the engine leaves it out), "flat" (it should), "own" (a picture
## or a shader of its own shapes it), or it is whole: "one" if it shows from one side, "both" from both.
static func _kind(part: GeometryInstance3D, mesh: Mesh, s: int) -> String:
	var m := _material(part, mesh, s)
	if mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
		return "own"
	var does := "one"
	var called := ""
	if m is ShaderMaterial and m.shader:
		if not _shaders.has(m.shader):
			_shaders[m.shader] = _shader(m.shader.code)
		does = _shaders[m.shader]
		called = m.resource_name if m.resource_name else m.shader.resource_path.get_file()
	elif m is BaseMaterial3D:
		called = m.resource_name
		if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			does = "none"
		elif m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			does = "own"
		elif m.cull_mode == BaseMaterial3D.CULL_DISABLED:
			does = "both"
	if does != "none" and FLAT.any(func(start: String) -> bool: return called.begins_with(start)):
		return "flat"
	if does == "own" and (called.ends_with("_glass") or SOLID.any(func(start: String) -> bool: return called.begins_with(start))):
		does = "both" if m is BaseMaterial3D and m.cull_mode == BaseMaterial3D.CULL_DISABLED else "one"
	return "both" if does == "one" and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED else does


static func _shader(code: String) -> String:
	if _assigns == null:
		_assigns = RegEx.create_from_string("\\bVERTEX(\\.[xyz]+)?\\s*[-+*/]?=[^=]")
	if CUTS.any(func(word: String) -> bool: return code.contains(word)) or _assigns.search(code):
		return "own"
	if code.contains("ALPHA"):
		return "none"                        # glass and films: the engine has them throw none either
	return "both" if code.contains("cull_disabled") else "one"


static func _merge(part: GeometryInstance3D, mesh: Mesh, kinds: PackedStringArray) -> Mesh:
	var made := ImporterMesh.new()
	for whole: String in ["one", "both"]:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var corners := PackedInt32Array()
		for s in kinds.size():
			if kinds[s] != whole:
				continue
			var a := mesh.surface_get_arrays(s)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var up: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			if up.size() != at.size():
				up.resize(at.size())
				up.fill(Vector3.UP)
			var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if index.is_empty():
				index = PackedInt32Array(range(at.size()))
			var first := points.size()
			for i in index.size():
				index[i] += first
			points.append_array(at)
			normals.append_array(up)
			corners.append_array(index)
		if corners.is_empty():
			continue
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(points, normals, corners), [], {}, _plain(whole == "both"), "shade")
	if made.get_surface_count() > 0:
		made.generate_lods(25.0, 60.0, [])
	var whole_mesh := made.get_mesh() if made.get_surface_count() > 0 else ArrayMesh.new()
	for s in kinds.size():
		if kinds[s] == "own":
			var a := mesh.surface_get_arrays(s)
			for i in Mesh.ARRAY_MAX:
				if i in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3] and a[i] != null and a[i].size() > 0:
					return null                  # a layout of its own: leave the thing as it is
			whole_mesh.add_surface_from_arrays(mesh.surface_get_primitive_type(s), a)
			whole_mesh.surface_set_material(whole_mesh.get_surface_count() - 1, _material(part, mesh, s))
	return whole_mesh


static func _arrays(points: PackedVector3Array, normals: PackedVector3Array, corners: PackedInt32Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = corners
	return arrays
