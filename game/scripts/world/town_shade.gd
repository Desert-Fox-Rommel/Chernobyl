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

const FEW := 3                       # surfaces: with fewer there is nothing to be saved
const FLAT: Array[String] = ["decal_", "glass_crack"]        # stains, wet leaves, cracks: flush with what they are on
const CUTS: Array[String] = ["ALPHA_SCISSOR", "ALPHA_HASH", "ALPHA_ANTIALIASING", "depth_prepass_alpha", "discard"]

static var _assigns: RegEx           # a shader that moves its mesh about


## Everything under these that has three materials or more, one of a kind or many. Returns [things, surfaces before, surfaces now].
static func attach(roots: Array[Node]) -> Vector3i:
	var made := {}                       # [mesh, what each surface is] -> Mesh
	var sum := Vector3i.ZERO
	var things: Array[Node] = []
	for root in roots:
		if root:
			things.append_array(root.find_children("*", "GeometryInstance3D", true, false))
	for part: GeometryInstance3D in things:
		var mesh := _mesh(part)
		if mesh == null or part.get_script() or mesh.get_surface_count() < FEW \
				or not part.cast_shadow in [GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED]:
			continue
		var kinds := PackedStringArray()
		var before := 0
		for s in mesh.get_surface_count():
			kinds.append(_kind(part, mesh, s))
			before += int(kinds[s] != "none")
		var key := [mesh, ",".join(kinds)]
		if not made.has(key):
			made[key] = _merge(part, mesh, kinds)
		var whole: Mesh = made[key]
		if whole == null or whole.get_surface_count() > before - 2:
			continue
		var shade := _node(part, whole)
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
		sum += Vector3i(1, before, whole.get_surface_count())
	return sum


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
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = whole
	mm.instance_count = was.instance_count
	for i in was.instance_count:
		mm.set_instance_transform(i, was.get_instance_transform(i))
	mm.visible_instance_count = was.visible_instance_count
	mm.custom_aabb = was.custom_aabb
	var many := MultiMeshInstance3D.new()
	many.multimesh = mm
	return many


static func _material(part: GeometryInstance3D, mesh: Mesh, s: int) -> Material:
	if part is MeshInstance3D:
		return part.get_active_material(s)
	return part.material_override if part.material_override else mesh.surface_get_material(s)


## What a surface does for the shadow: "none" (see-through), "own" (a picture or a shader of its own shapes it), or it is
## whole: "one" if it shows from one side, "both" from both.
static func _kind(part: GeometryInstance3D, mesh: Mesh, s: int) -> String:
	var m := _material(part, mesh, s)
	if m and FLAT.any(func(start: String) -> bool: return m.resource_name.begins_with(start)):
		return "none"
	if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
		return "own"
	if m is ShaderMaterial and m.shader:
		var code: String = m.shader.code
		if _assigns == null:
			_assigns = RegEx.create_from_string("\\bVERTEX(\\.[xyz]+)?\\s*[-+*/]?=[^=]")
		if CUTS.any(func(word: String) -> bool: return code.contains(word)) or _assigns.search(code):
			return "own"
		if code.contains("ALPHA"):
			return "none"                    # glass and films: the engine has them throw none either
		return "both" if code.contains("cull_disabled") or part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED else "one"
	if m is BaseMaterial3D:
		if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			return "none"
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return "own"
		if m.cull_mode == BaseMaterial3D.CULL_DISABLED:
			return "both"
	return "both" if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED else "one"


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
		var plain := StandardMaterial3D.new()
		plain.resource_name = "shade"
		plain.cull_mode = BaseMaterial3D.CULL_DISABLED if whole == "both" else BaseMaterial3D.CULL_BACK
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(points, normals, corners), [], {}, plain, "shade")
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
