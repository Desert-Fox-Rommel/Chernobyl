class_name PowerLines
extends RefCounted
## One continuous tube even when a strand is smaller than a screen pixel.
## The original glTF normals are flat, with splits at every facet. Smooth
## only the wires so the shader can expand all copies of a point together.

const PALE := preload("res://scripts/world/shaders/wire.gdshader")
const SOLID := preload("res://scripts/world/shaders/wire_solid.gdshader")      # for Forward+ and its TAA


static func filter_span(line: MeshInstance3D) -> void:
	if line.mesh == null:
		return
	var source := line.mesh
	var mesh := ArrayMesh.new()
	for s in source.get_surface_count():
		var material := source.surface_get_material(s) as StandardMaterial3D
		var arrays := source.surface_get_arrays(s)
		var cable := material != null and material.resource_name == "wire"
		if cable:
			_smooth(arrays)
		Tangents.mend(arrays)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		# The mill bundle also includes a wooden pole.
		if not cable:
			mesh.surface_set_material(s, source.surface_get_material(s))
			continue
		var jacket := ShaderMaterial.new()
		jacket.resource_name = "wire"
		jacket.shader = SOLID if GraphicsQuality.forward_plus() else PALE
		jacket.set_shader_parameter("jacket", material.albedo_texture)
		jacket.set_shader_parameter("relief", material.normal_texture)
		jacket.set_shader_parameter("finish", material.roughness_texture)
		var radius := 0.019 if "west" in line.name else (0.016 if "mill" in line.name else 0.013)
		jacket.set_shader_parameter("radius", radius)
		mesh.surface_set_material(s, jacket)
	mesh.resource_name = source.resource_name
	line.mesh = mesh


static func _smooth(arrays: Array) -> void:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var joined := {}
	for i in v.size():
		joined[v[i]] = joined.get(v[i], Vector3.ZERO) + n[i]
	for i in v.size():
		var total: Vector3 = joined[v[i]]
		if not total.is_zero_approx():
			n[i] = total.normalized()
	arrays[Mesh.ARRAY_NORMAL] = n
