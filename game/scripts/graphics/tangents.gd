class_name Tangents
extends RefCounted
## A picture of bumps lies along a vertex's tangent. Where no picture is spread over a thing (all the corners of a
## face on one spot of it, or in one line), the tools that work the tangents out fall back on +X, and on a face that
## looks along X the tangent then lies on the normal. The shader has nothing to build its frame from: normalize(0) is
## no number. The light on such a face comes out black, and glow and bounced light carry that over the picture round
## it, as black squares or as a white haze. Here such a tangent gets a direction upright on the normal.

const ALONG := 0.01                     # the sine of the smallest angle between the two that still makes a frame

static var mended_in_place := {}        # mesh -> how many vertices, for mend_mesh()


static func lies_along(normal: Vector3, tangent: Vector3) -> bool:
	return normal.cross(tangent).length_squared() < ALONG * ALONG


static func upright_on(normal: Vector3) -> Vector3:
	return normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()


## Which vertices of a surface have no frame.
static func broken(arrays: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	if arrays[Mesh.ARRAY_TANGENT] == null or arrays[Mesh.ARRAY_NORMAL] == null:
		return out
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	if tangents.size() != normals.size() * 4:
		return out
	for i in normals.size():
		if lies_along(normals[i], Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])):
			out.append(i)
	return out


## Mend the arrays a surface is about to be made of. Returns how many vertices it was.
static func mend(arrays: Array) -> int:
	var bad := broken(arrays)
	if bad.is_empty():
		return 0
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	for i in bad:
		var t := upright_on(normals[i])
		tangents[i * 4] = t.x
		tangents[i * 4 + 1] = t.y
		tangents[i * 4 + 2] = t.z
		tangents[i * 4 + 3] = 1.0
	arrays[Mesh.ARRAY_TANGENT] = tangents
	return bad.size()


## The same for a mesh that came out of a file, where it is: its skin, its shapes and its simpler copies stay.
static func mend_mesh(mesh: ArrayMesh) -> int:
	if mesh == null:
		return 0
	if mended_in_place.has(mesh):
		return mended_in_place[mesh]
	var count := 0
	for s in mesh.get_surface_count():
		var format := mesh.surface_get_format(s)
		if format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES or not format & Mesh.ARRAY_FORMAT_TANGENT:
			continue                        # kept small, a tangent is a turn about the normal: never along it
		var arrays := mesh.surface_get_arrays(s)
		var bad := broken(arrays)
		if bad.is_empty():
			continue
		var size := mesh.surface_get_array_len(s)
		var from := RenderingServer.mesh_surface_get_format_offset(format, size, Mesh.ARRAY_TANGENT)
		var stride := RenderingServer.mesh_surface_get_format_normal_tangent_stride(format, size)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in bad:
			RenderingServer.mesh_surface_update_vertex_region(mesh.get_rid(), s, from + i * stride, _packed(upright_on(normals[i])))
		count += bad.size()
	mended_in_place[mesh] = count
	return count


## A tangent (its side +1) in the four bytes the engine keeps it in.
static func _packed(tangent: Vector3) -> PackedByteArray:
	var flat := tangent.octahedron_encode()
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_u16(0, clampi(int(flat.x * 65535.0), 0, 65535))
	bytes.encode_u16(2, clampi(int((maxf(flat.y, 1.0 / 32767.0) * 0.5 + 0.5) * 65535.0), 0, 65535))
	return bytes
