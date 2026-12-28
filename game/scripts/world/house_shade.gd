class_name HouseShade
extends RefCounted
## The shadows of number 14, from two dozen meshes instead of six hundred surfaces.
##
## Every lamp in the house, the street lamps outside it and each stretch of
## moonlight draw all that is in their reach again for their shadows, most of them
## every frame: at the gate that was twelve of seventeen thousand draw calls. Only
## the doors ever move. So the rest is copied once, when the house is ready, into
## plain meshes that are not seen and only throw shadows, one to a corner of a
## room; the originals no longer do. The shadows are the same ones.
##
## A lamp in a room has a few of these corners in its reach. A lamp in the street
## has them all, and gets the house in one piece instead (`outdoors`). What is
## small in the rooms is only in the sun's and the moon's way: they come in
## through the windows, and their light on a table shows every bottle.

const CELL := Vector3(3.5, 2.7, 3.5)
const LARGE := 5.0                   # metres: walls and floors go together, whatever corner they are in
const INSIDE := AABB(Vector3(0.055, -0.12, -7.94), Vector3(7.19, 5.89, 7.88))      # between the outer walls
const FURNITURE := 1.2               # metres: nothing smaller in the rooms throws a shadow from the street's lamps
const FINE := 0.02                   # and the furniture is this exact for them
const NEAR := 12.0                   # metres from the middle of the house: from farther off nobody sees what is small in there


## `moves` says of a node whether it can move. Returns [surfaces, meshes made of them].
static func attach(house: Node3D, moves: Callable) -> Vector2i:
	var corners := {}                    # [corner, seen from both sides] -> [points, normals, index]
	var into := house.global_transform.affine_inverse()
	var street := {}                     # the same for the lamps outside: [walls, seen from both sides] -> ...
	var small := {}                      # and what is small in the rooms, for the sun and the moon
	var layers := 0
	var taken := 0
	for part: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.skin or not part.is_visible_in_tree() or moves.call(part) \
				or not part.cast_shadow in [GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED] or not _plain(part):
			continue
		var at := into * part.global_transform
		var box := at * part.get_aabb()
		var corner := Vector3i((box.get_center() / CELL).floor()) if box.size.length() < LARGE else Vector3i(99, floori(box.get_center().y / CELL.y), 99)
		var mirrored := at.basis.determinant() < 0.0
		var indoors := INSIDE.encloses(house.global_transform * box) and corner.x != 99
		var hidden := indoors and (box.size.length() < FURNITURE or String(part.name).begins_with("clutter") or String(part.name).begins_with("picture"))
		for s in part.mesh.get_surface_count():
			if _clear(part.get_active_material(s)):
				continue
			# a sheet that shows from one side only throws a shadow from that side only
			var both := part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED or _both_sides(part.get_active_material(s))
			var a := part.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			if normals.size() != points.size():
				normals.resize(points.size())
				normals.fill(Vector3.UP)
			var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if index.is_empty():
				index = PackedInt32Array(range(points.size()))
			points = at * points
			normals = Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * normals
			if mirrored:
				index.reverse()
			_add(corners, [corner, both], points, normals, index)
			if indoors:
				index = TownShade._corners(TownShade._simpler(part.mesh, s), a, TownShade.FINE if hidden else FINE)
				if mirrored:
					index.reverse()
			_add(small if hidden else street, [corner.x == 99, both], points, normals, index)
			taken += 1
		layers |= part.layers
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var home := HouseLights.HOME_LAYER
	for key: Array in corners:
		var made := ImporterMesh.new()
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, TownShade._arrays(corners[key][0], corners[key][1], corners[key][2]), [], {}, TownShade._plain(key[1]), "shade")
		if key[0].x != 99:                                       # the walls stay exact, or light finds a way past them
			made.generate_lods(25.0, 60.0, [])
		_node(house, "Shade_%d_%d_%d%s" % [key[0].x, key[0].y, key[0].z, "_both" if key[1] else ""], made.get_mesh(), home if layers & home else layers)
	if layers & home:
		_node(house, "Shade_street", _whole(street), HouseLights.STREET_LAYER)
		_node(house, "Shade_small", _whole(small), HouseLights.SMALL_LAYER).visibility_range_end = NEAR
	return Vector2i(taken, corners.size())


static func _whole(pieces: Dictionary) -> ArrayMesh:
	var whole := ArrayMesh.new()
	for key: Array in pieces:
		whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, TownShade._arrays(pieces[key][0], pieces[key][1], pieces[key][2]))
		whole.surface_set_material(whole.get_surface_count() - 1, TownShade._plain(key[1]))
	return whole


static func _add(into: Dictionary, key: Array, points: PackedVector3Array, normals: PackedVector3Array, index: PackedInt32Array) -> void:
	if not into.has(key):
		into[key] = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
	var all: Array = into[key]
	var first: int = all[0].size()
	var corners := index.duplicate()
	for i in corners.size():
		corners[i] += first
	all[0].append_array(points)
	all[1].append_array(normals)
	all[2].append_array(corners)


static func _node(house: Node3D, called: String, mesh: Mesh, layers: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = called
	node.mesh = mesh
	node.layers = layers
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	house.add_child(node)
	return node


## Last of all, when every thing has its shadow and every lamp hangs: the lamps in the street, the porch lamp and the moon
## draw the house in one piece. Of what stands in the rooms the lamps draw only the doors, which can let their light in; the
## sun and the moon draw the rest too. The rooms' own lamps never see that piece (HouseLights.confine), nor does the lamp
## in the player's hand.
static func outdoors(house: Node3D, moves: Callable, lights: Array[Node], in_hand: Light3D) -> void:
	for part: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		var shade := part.get_node_or_null("Shade") as MeshInstance3D
		if shade and not moves.call(part) and INSIDE.encloses(part.global_transform * part.get_aabb()):
			shade.layers = HouseLights.HOME_LAYER | HouseLights.SMALL_LAYER
	for light: Light3D in lights:
		if light == in_hand:
			light.shadow_caster_mask &= ~(HouseLights.STREET_LAYER | HouseLights.SMALL_LAYER)
		elif light is DirectionalLight3D:
			light.shadow_caster_mask &= ~HouseLights.HOME_LAYER
		elif light.shadow_caster_mask & 1:
			light.shadow_caster_mask &= ~(HouseLights.HOME_LAYER | HouseLights.SMALL_LAYER)


static func _both_sides(m: Material) -> bool:
	return m is BaseMaterial3D and m.cull_mode == BaseMaterial3D.CULL_DISABLED


## Glass that is more clear than not lets the light by. (The porch lamp stands in a glass box,
## and thrown as a solid shadow that box kept all of its light in.)
static func _clear(m: Material) -> bool:
	return m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_color.a < 0.5


## Nothing with holes cut by a picture (it takes that picture to throw the shadow), and
## nothing that bends.
static func _plain(part: MeshInstance3D) -> bool:
	for s in part.mesh.get_surface_count():
		var m := part.get_active_material(s)
		if part.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		if m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_texture:
			return false
		if m is ShaderMaterial and (m.shader.code.contains("ALPHA") or m.shader.code.contains("discard") or m.shader.code.contains("VERTEX")):
			return false
	return true
