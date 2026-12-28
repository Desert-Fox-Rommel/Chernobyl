extends SceneTree
## The town at night from the same places every time, to compare one state of
## the light with another (docs/NIGHT_LIGHT.md).
##
## With a graphics card, straight from the game:
##
##   godot --path game --script res://tools/night_views.gd -- --world=town --no-title
##       --out=<folder> [--only=home_gate,junction] [--weather=rain,foggy] [--hour=3,20]
##
## Without one, Mesa's software Vulkan can draw Forward+, but not the whole town:
## every mesh gets its shaders as soon as it is loaded, and they fill 16 GB. So
## what the pictures show is put on file first (drawn by nobody, so any renderer
## will do), and then drawn on its own:
##
##   godot --path game --rendering-method gl_compatibility --script res://tools/night_views.gd --
##       --world=town --no-title --quality=high --keep=<folder> --near=45 --only=home_gate,junction
##   godot --path game --fixed-fps 60 --script res://tools/night_views.gd -- --from=<folder>/rain_3.scn --out=<folder>
##
## (--fixed-fps: a frame takes seconds there. Without it every drop is somewhere else in each, and the smoothing
## of the edges over time takes them for noise and leaves no rain in the picture.)
##
## --view=name:px,py,pz:tx,ty,tz:fov   another place
## --view=name:near@who,far,high,side:fov   beside an animal (Duchess, "The Judge", deer); side in degrees, 0 from the south
## --frames=24                         drawn before the picture is taken
## --set=env.<property>:<value>        something of the environment (or key.<property>, the moon) to try out
## --night=<property>:<value>,…        something of res://presets/night_look.tres to try out
## --memory                            how much every frame takes while it is drawn
## --note                              how the picture came out: black, burnt out, middle, colour

## Name: where the camera stands, what it looks at, field of view.
const VIEWS := {
	"home_gate": [Vector3(1.8, 1.62, 11.6), Vector3(3.4, 2.5, -0.2), 72.0],
	"ashgrove_east": [Vector3(1.6, 1.62, 15.4), Vector3(24.0, 2.4, 10.6), 72.0],
	"ashgrove_west": [Vector3(13.0, 1.62, 15.8), Vector3(-20.0, 2.8, 12.2), 72.0],
	"junction": [Vector3(3.2, 1.62, 27.0), Vector3(1.6, 2.4, 6.0), 72.0],
	"side_street": [Vector3(5.6, 1.65, 27.0), Vector3(1.2, 2.2, 50.0), 72.0],
	"front_door": [Vector3(1.75, 1.62, -0.3), Vector3(2.6, 1.3, 18.0), 74.0],
	"porch_across": [Vector3(20.5, 1.62, 10.4), Vector3(19.4, 2.2, -0.5), 70.0],
	"garden_lane": [Vector3(-34.0, 1.62, -25.6), Vector3(-12.0, 1.9, -32.0), 72.0],
	"kerb": [Vector3(-8.0, 1.1, 15.5), Vector3(6.0, 0.2, 9.6), 70.0],
	"market": [Vector3(-48.6, 1.62, 11.8), Vector3(-61.0, 2.4, -4.0), 74.0],
}
const COPIED := ["MeshInstance3D", "MultiMeshInstance3D", "OmniLight3D", "SpotLight3D", "DirectionalLight3D", "FogVolume",
	"ReflectionProbe", "WorldEnvironment", "Decal", "Label3D", "Sprite3D", "CanvasLayer", "ColorRect"]

var main: Node
var _town: Node
var _failing: Array[Light3D] = []            # the street lamps that flicker
var cam: Camera3D
var out := "user://night"
var frames := 24


func _initialize() -> void:
	_run.call_deferred()


func arg(name: String, otherwise := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(a.find("=") + 1)
	return otherwise


func _run() -> void:
	out = arg("out", out)
	frames = int(arg("frames", str(frames)))
	DirAccess.make_dir_recursive_absolute(out)
	if arg("from"):
		for file in arg("from").split(",", false):
			await _draw_piece(file)
		quit()
		return
	var keep := arg("keep")
	if keep:
		DirAccess.make_dir_recursive_absolute(keep)
		RenderingServer.render_loop_enabled = false
		GraphicsQuality.stand_in = arg("as", "forward_plus")
	await _open_town()
	for hour in arg("hour", "3").split(",", false):
		for kind in arg("weather", "rain").split(",", false):
			_set_look(float(hour), kind)
			if keep:
				var views := _views()
				for v: Array in views:                              # what depends on where one stands
					await _look_from(v)
					v.append(WetGlints.current._paving.shone.duplicate())
					v.append(_lights())
					v.append(_air())
				await _look_from(views[0])
				for i in 12:
					await process_frame
				_keep_piece("%s/%s_%s.scn" % [keep, kind, hour], float(arg("near", "45")), views)
				continue
			for v: Array in _views():
				await _look_from(v)
				await _picture("%s_%s_%s" % [v[0], kind, hour], main.world_env.environment, main.get("moon"))
	quit()


func _views() -> Array:
	var wanted := arg("only", "" if arg("view") else ",".join(VIEWS.keys())).split(",", false)
	var list := []
	for v in wanted:
		if VIEWS.has(v):
			list.append([v] + VIEWS[v])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view="):
			var p := a.substr(7).split(":")
			if p[1].begins_with("near@"):
				list.append([p[0]] + _beside(p[1].substr(5).split(",")) + [float(p[2])])
			else:
				list.append([p[0], _vector(p[1]), _vector(p[2]), float(p[3])])
	return list


## Where to stand and where to look. The animals hold still from then on, or the next picture would find the grass.
func _beside(data: PackedStringArray) -> Array:
	var wild := main.find_child("Wildlife", true, false) as Wildlife
	wild.process_mode = Node.PROCESS_MODE_DISABLED
	for a: Animal in wild.animals:
		if a.visible and (a.kind == data[0] or String(a.name) == data[0]):
			var at := a.global_position + Vector3(0, 0.6 if a.kind == "deer" else 0.15, 0)
			var way := deg_to_rad(float(data[3]))
			return [at + Vector3(sin(way) * float(data[1]), float(data[2]), cos(way) * float(data[1])), at]
	push_error("nobody called %s is out" % data[0])
	return [Vector3.UP, Vector3.ZERO]


func _vector(text: String) -> Vector3:
	var p := text.split_floats(",")
	return Vector3(p[0], p[1], p[2])


# --- The game --------------------------------------------------------------------------------

func _open_town() -> void:
	var started := Time.get_ticks_msec()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	main.tree_entered.connect(func() -> void: current_scene = main)
	root.add_child(main)
	while not main.has_node("GameFeel"):
		await process_frame
	cam = Camera3D.new()
	cam.far = 600.0
	cam.near = 0.03
	cam.cull_mask = 0xFFFFF & ~HouseLights.ACTOR_LAYER
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	main.add_child(cam)
	cam.make_current()
	var traffic: Node = main.find_child("StreetTraffic", true, false)
	if traffic:
		traffic.set_physics_process(false)
	var player: CharacterBody3D = main.get("player")
	player.set_physics_process(false)
	for n in ["_hud", "_prompt"]:
		if main.get(n):
			main.get(n).visible = false
	var toast := main.get_node("LightingPresets").get("_toast") as Label
	if toast:
		toast.self_modulate.a = 0.0
	for i in 10:
		await process_frame
	_town = main.find_child("World", true, false)
	_failing = _town._flicker.duplicate()
	_town._flicker.clear()
	print("NIGHT town open after %d ms" % (Time.get_ticks_msec() - started))


func _set_look(hour: float, kind: String) -> void:
	var presets: LightingPresets = main.get_node("LightingPresets")
	var climate: Climate = main.get_node("Climate")
	presets.time_hours = hour
	climate.choose(kind, true, false)
	presets._show_target()
	climate.settle()
	var folk := main.find_child("Townsfolk", true, false)
	if folk:
		folk._hours(true)
	if HomeWindows.current and HomeWindows.current.awake():
		HomeWindows.current.settle()
	var wild := main.find_child("Wildlife", true, false)
	if wild:
		wild.process_mode = Node.PROCESS_MODE_INHERIT


func _look_from(v: Array) -> void:
	cam.fov = v[3]
	cam.look_at_from_position(v[1], v[2])
	cam.make_current()
	var player: CharacterBody3D = main.get("player")
	player.global_position = cam.global_position - Vector3(0, 1.6, 0)
	for i in 3:
		await process_frame
	if player.get("flashlight"):
		(player.get("flashlight") as Light3D).visible = false
	for n in main.find_children("*", "", true, false):          # in the rooms the eye has got used to it
		if n is HouseDaylight:
			n._update(10.0, true)
	for lamp in _failing:                                       # caught as they are most of the time
		_town._light_failing(lamp, 0.95)
	if WindowSpill.current:
		WindowSpill.current.settle()
	if WetGlints.current:
		WetGlints.current.settle()


const LAMP := ["visible", "light_energy", "light_color", "shadow_enabled", "omni_range", "spot_range", "spot_attenuation", "spot_angle", "spot_angle_attenuation",
	"directional_shadow_max_distance"]
const AIR := ["ambient_light_energy", "ambient_light_color", "ambient_light_sky_contribution", "adjustment_contrast", "tonemap_exposure"]


## Which lamps burn from here, and which throw shadows: the nearest do, and windows take their lamps along.
func _lights() -> Dictionary:
	var list := {}
	for l: Light3D in main.find_children("*", "Light3D", true, false):
		var is_now := {"at": l.global_transform}
		for p: String in LAMP:
			if p in l:
				is_now[p] = l.is_visible_in_tree() if p == "visible" else l.get(p)
		list[String(main.get_path_to(l))] = is_now
	return list


## In a room the eye gets another light in the shade than out in the street.
func _air() -> Dictionary:
	var values := {}
	for p: String in AIR:
		values[p] = (main.world_env.environment as Environment).get(p)
	return values


# --- A piece of it on file -------------------------------------------------------------------

## Everything the views show, on its own: no scripts, nobody moving, and every
## mesh and material a copy. (A mesh from an imported file would bring that whole
## file along, and its shaders.)
func _keep_piece(file: String, reach: float, views: Array) -> void:
	_meshes.clear()                  # the last weather's roads and drops are no use in this one
	_materials.clear()
	_kinds.clear()
	var piece := Node3D.new()
	piece.name = "Piece"
	var count := {}
	var layers := {}                 # the post pass is a rectangle on a layer of its own
	for n: Node in main.find_children("*", "", true, false):
		var kind := n.get_class()
		if not kind in COPIED:
			continue
		if n is Node3D and not (n as Node3D).is_visible_in_tree() and not n is Light3D:
			continue
		if n is CanvasLayer and not n.get_parent() is GraphicsExtras or n is ColorRect and not n.get_parent().get_parent() is GraphicsExtras:
			continue
		if (n is GeometryInstance3D or n is Decal) and not _seen(n, views, reach):
			continue
		var copy: Node = ClassDB.instantiate(kind)
		copy.name = String(n.name).replace("@", "_")
		for p in n.get_property_list():
			var name: String = p["name"]
			if p["usage"] & PROPERTY_USAGE_STORAGE and not name in ["script", "skin", "skeleton", "name", "owner", "mesh", "multimesh", "material_override"] \
					and not name.begins_with("metadata/") and not name.begins_with("surface_material_override/"):
				copy.set(name, n.get(name))
		if n is MeshInstance3D or n is MultiMeshInstance3D:
			_copy_mesh(n, copy)
		if n is FogVolume and n.material is ShaderMaterial:
			copy.set_meta("fog", _fog_values(n.material))
		if n is Node3D:
			(copy as Node3D).transform = (n as Node3D).global_transform
			(copy as Node3D).top_level = false
			(copy as Node3D).visible = (n as Node3D).is_visible_in_tree()
		if n is Light3D:
			copy.set_meta("path", String(main.get_path_to(n)))
		if n is CanvasLayer:
			layers[n] = copy
		(layers[n.get_parent()] if n is ColorRect else piece).add_child(copy, true)
		count[kind] = int(count.get(kind, 0)) + 1
	var climate := Climate.current
	var values := {"climate_wind": Vector4(climate.wind.x, climate.wind.y, climate.strength, climate.gust), "climate_drift": climate._drift}
	for k: String in climate._given:
		values[k] = climate._given[k]
	piece.set_meta("values", values)
	piece.set_meta("views", views)
	piece.set_meta("quality", main.get("quality"))
	for n: Node in piece.find_children("*", "", true, false):
		n.owner = piece
	var packed := PackedScene.new()
	var fault := packed.pack(piece)
	if fault == OK:
		fault = ResourceSaver.save(packed, file)
	piece.free()
	print("NIGHT kept %s: %s, %d materials of %d kinds, %.0f MB%s" % [file.get_file(), count, _materials.size(), _kinds.size(),
			FileAccess.get_file_as_bytes(file).size() / 1048576.0, "" if fault == OK else ", error %d" % fault])
	if "--kinds" in OS.get_cmdline_user_args():
		var names := _kinds.keys()
		names.sort()
		for k: String in names:
			print("NIGHT   %5d  %s" % [_kinds[k], k])


## In one of the pictures, or so close beside it that its shadow may fall in.
func _seen(g: VisualInstance3D, views: Array, reach: float) -> bool:
	var box: AABB = g.global_transform * g.get_aabb()
	if box.size.length() < 0.001:
		return false
	if g is GeometryInstance3D and g.extra_cull_margin > 1000.0:
		return true                                         # lies over the whole picture, like the snow
	for v: Array in views:
		var eye: Vector3 = v[1]
		var away := eye.distance_to(eye.clamp(box.position, box.end))
		if away > reach or away > 22.0 and box.size.length() < 0.35 or away > 30.0 and g is Decal:
			continue
		# The pieces are kept from a small square window; the pictures are 16:9, and what stands at their sides belongs in.
		cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(v[3]) * 0.5) * 16.0 / 9.0))
		cam.look_at_from_position(v[1], v[2])
		var inside := true
		for side: Plane in cam.get_frustum():
			inside = inside and side.distance_to(box.get_support(-side.normal)) <= 3.0
		if inside:
			return true
	return false


var _meshes := {}
var _materials := {}
var _kinds := {}


## A copy of the mesh with the materials it is drawn with on its surfaces.
func _copy_mesh(from: GeometryInstance3D, to: GeometryInstance3D) -> void:
	var single := from as MeshInstance3D
	var many := from as MultiMeshInstance3D
	var mesh: Mesh = single.mesh if single else many.multimesh.mesh if many.multimesh else null
	if mesh == null:
		return
	if single and single.skin and single.get_node_or_null(single.skeleton):
		mesh = single.bake_mesh_from_current_skeleton_pose()        # somebody, as they stand
	var list := []
	for i in mesh.get_surface_count():
		var m := from.material_override
		if m == null and single:
			m = single.get_surface_override_material(i)
			if m == null and i < single.mesh.get_surface_count():
				m = single.mesh.surface_get_material(i)
		list.append(m if m else mesh.surface_get_material(i))
	var key := [mesh, list]
	if not _meshes.has(key):
		var copy := ArrayMesh.new()
		for i in mesh.get_surface_count():
			var drawn_as := RenderingServer.PRIMITIVE_TRIANGLES
			if mesh is ArrayMesh:
				drawn_as = (mesh as ArrayMesh).surface_get_primitive_type(i) as RenderingServer.PrimitiveType
			elif mesh is ImmediateMesh:
				drawn_as = RenderingServer.mesh_get_surface(mesh.get_rid(), i)["primitive"]
			var m: Material = list[i]
			var arrays := _all_arrays(mesh.surface_get_arrays(i), m)
			# what its own arrays (CUSTOM0 to 3) are made of: the washing on the line has some
			var own := (mesh as ArrayMesh).surface_get_format(i) & 0x1FFE000 if mesh is ArrayMesh else 0
			copy.add_surface_from_arrays(drawn_as as Mesh.PrimitiveType, arrays, [], {}, own)
			copy.surface_set_material(i, _copy_material(m))
			var made_for := "%s | %d" % [_kind_of(copy.surface_get_material(i)), copy.surface_get_format(i) & 0x1FFF]
			_kinds[made_for] = int(_kinds.get(made_for, 0)) + 1
		copy.custom_aabb = mesh.get_aabb()
		_meshes[key] = copy
	if single:
		(to as MeshInstance3D).mesh = _meshes[key]
	else:
		var copies := many.multimesh.duplicate() as MultiMesh
		copies.mesh = _meshes[key]
		(to as MultiMeshInstance3D).multimesh = copies


## The software renderer needs some 20 MB for every pairing of a shader with a
## vertex format. Give all the same arrays, and there are few pairings.
func _all_arrays(arrays: Array, m: Material) -> Array:
	var n: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for i in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1):
		if arrays[i] != null and arrays[i].size() > 0:
			return arrays
	if arrays[Mesh.ARRAY_NORMAL] == null:
		var up := PackedVector3Array()
		up.resize(n)
		up.fill(Vector3.UP)
		arrays[Mesh.ARRAY_NORMAL] = up
	if arrays[Mesh.ARRAY_TANGENT] == null:
		var along := PackedFloat32Array()
		along.resize(n * 4)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in n:
			var t := normals[i].cross(Vector3.UP if absf(normals[i].y) < 0.9 else Vector3.RIGHT).normalized()
			along[i * 4] = t.x
			along[i * 4 + 1] = t.y
			along[i * 4 + 2] = t.z
			along[i * 4 + 3] = 1.0
		arrays[Mesh.ARRAY_TANGENT] = along
	else:
		Tangents.mend(arrays)                 # these copies have bumps on everything
	var plain := m is BaseMaterial3D and not (m as BaseMaterial3D).vertex_color_use_as_albedo
	if arrays[Mesh.ARRAY_COLOR] == null or plain:
		var white := PackedColorArray()
		white.resize(n)
		white.fill(Color.WHITE)
		arrays[Mesh.ARRAY_COLOR] = white
	for i: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if arrays[i] == null:
			var nowhere := PackedVector2Array()
			nowhere.resize(n)
			arrays[i] = nowhere
	if arrays[Mesh.ARRAY_INDEX] == null:
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(n))
	return arrays


## A standard material has its shader made for the features it uses. Those that
## change nothing (a black glow, a white map) are switched on, and what hardly
## shows in a street at night (rims, clear coats, skin) off, so that many share one.
func _copy_material(m: Material) -> Material:
	if m == null:
		return null
	if _materials.has(m):
		return _materials[m]
	var n := m.duplicate() as Material
	_materials[m] = n
	n.next_pass = _copy_material(m.next_pass)
	var s := n as StandardMaterial3D
	if s:
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		s.vertex_color_use_as_albedo = true
		s.cull_mode = BaseMaterial3D.CULL_DISABLED if s.cull_mode == BaseMaterial3D.CULL_BACK else s.cull_mode
		if s.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL:
			s.normal_enabled = true
			if not s.emission_enabled:
				s.emission_enabled = true
				s.emission = Color.BLACK
				s.emission_texture = null
			if not s.ao_enabled:
				s.ao_enabled = true
				s.ao_texture = null
			s.rim_enabled = false
			s.clearcoat_enabled = false
			s.subsurf_scatter_enabled = false
			s.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			s.uv1_triplanar = false
			if s.roughness_texture == null:
				s.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			if s.metallic_texture == null:
				s.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			if s.ao_texture == null:
				s.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			if s.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and not s.backlight_enabled:
				s.backlight_enabled = true
				s.backlight = Color.BLACK
	return n


func _kind_of(m: Material) -> String:
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var path := (m as ShaderMaterial).shader.resource_path
		return path.get_file() if path else "shader %d" % (m as ShaderMaterial).shader.get_instance_id()
	var words := "standard"
	if m is BaseMaterial3D:
		for p in ["transparency", "blend_mode", "cull_mode", "shading_mode", "backlight_enabled", "roughness_texture_channel", "metallic_texture_channel", "ao_texture_channel",
				"billboard_mode", "proximity_fade_enabled", "distance_fade_mode", "diffuse_mode", "alpha_antialiasing_mode", "grow", "no_depth_test", "detail_enabled"]:
			if int(m.get(p)):
				words += " %s=%d" % [p, int(m.get(p))]
	return words


## Compatibility does not know what a fog shader has to be set (it has no such air), and so would keep nothing of it.
func _fog_values(m: ShaderMaterial) -> Dictionary:
	var values := {}
	var word := RegEx.create_from_string("uniform\\s+\\w+\\s+(\\w+)")
	for found in word.search_all(m.shader.code):
		var value: Variant = m.get_shader_parameter(found.get_string(1))
		if value != null:
			values[found.get_string(1)] = value
	return values


## And back again, in the renderer that has it.
static func give_fog(piece: Node3D) -> void:
	for n in piece.get_children():
		if n is FogVolume and n.has_meta("fog"):
			var values: Dictionary = n.get_meta("fog")
			for k: String in values:
				(n.material as ShaderMaterial).set_shader_parameter(k, values[k])


## The lamps the wet street shows from this place.
static func give_glints(piece: Node3D, view: Array) -> void:
	if view.size() < 5:
		return
	var shone: Dictionary = view[4]
	for n in piece.get_children():
		if n is MeshInstance3D and n.mesh:
			for i in n.mesh.get_surface_count():
				var m := n.get_active_material(i) as ShaderMaterial
				if m and m.shader and m.shader.resource_path.ends_with("/paving.gdshader"):
					for k: String in shone:
						m.set_shader_parameter(k, shone[k])


## The rain is where the camera is, as in Precipitation.update(), and so is the grass.
static func bring_rain(piece: Node3D, eye: Transform3D) -> void:
	var ahead := Vector3(-eye.basis.z.x, 0.0, -eye.basis.z.z).normalized()
	var before := {"rain_drops": Precipitation.BOX.x * 0.30, "rain_splashes": 5.5, "snow_flakes": Precipitation.FLAKE_BOX.x * 0.30}
	for n in piece.get_children():
		var label := String(n.name)
		if n is GeometryInstance3D and before.has(label):
			for i in (n as MultiMeshInstance3D).multimesh.mesh.get_surface_count():
				var m := (n as MultiMeshInstance3D).multimesh.mesh.surface_get_material(i) as ShaderMaterial
				if m:
					m.set_shader_parameter("eye", eye.origin + ahead * float(before[label]))
		elif label.begins_with("sheet_"):
			(n as Node3D).position = eye.origin
		elif label.begins_with("grass_") and n is MultiMeshInstance3D:
			((n as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("eye", eye.origin)


## The lamps and the shade as they are from this place.
static func give_place(piece: Node3D, env: Environment, view: Array) -> void:
	if view.size() < 7:
		return
	for l in piece.get_children():
		if l is Light3D and l.has_meta("path"):
			var then: Dictionary = view[5].get(l.get_meta("path"), {})
			for p: String in then:
				if p == "at":
					l.transform = then[p]
				else:
					l.set(p, then[p])
	for p: String in view[6]:
		env.set(p, view[6][p])


func _draw_piece(file: String) -> void:
	var started := Time.get_ticks_msec()
	if "--memory" in OS.get_cmdline_user_args():
		_watch()
	var piece := (load(file) as PackedScene).instantiate() as Node3D
	var quality: String = arg("quality", piece.get_meta("quality"))
	var values: Dictionary = piece.get_meta("values")
	for k: String in values:
		RenderingServer.global_shader_parameter_set(k, values[k])
	GraphicsQuality.choose(quality)
	GraphicsQuality.configure_view(root, "taa")
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU:
		root.msaa_3d = Viewport.MSAA_DISABLED            # multisampled, it leaves the bounced light out
	GraphicsQuality.configure_shadows(root)
	GraphicsQuality.configure_effects(root)
	# Few frames are drawn. The bounced light takes some forty of them to arrive; told to hurry, it is there in ten.
	RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_5_FRAMES)
	RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_64)
	give_fog(piece)
	var world: WorldEnvironment = null
	var key: DirectionalLight3D = null
	for n in piece.get_children():
		if n is WorldEnvironment:
			world = n
		elif n is DirectionalLight3D and n.visible and key == null:
			key = n
	root.add_child(piece)
	cam = Camera3D.new()
	cam.far = 600.0
	cam.near = 0.03
	cam.cull_mask = 0xFFFFF & ~HouseLights.ACTOR_LAYER
	root.add_child(cam)
	cam.make_current()
	print("NIGHT %s loaded after %d ms, %d MB" % [file.get_file(), Time.get_ticks_msec() - started, _memory()])
	var only := arg("only").split(",", false)
	for v: Array in piece.get_meta("views"):
		if only and not v[0] in only:
			continue
		cam.fov = v[3]
		cam.look_at_from_position(v[1], v[2])
		give_glints(piece, v)
		bring_rain(piece, cam.global_transform)
		give_place(piece, world.environment, v)
		await _picture("%s_%s" % [v[0], file.get_file().get_basename()], world.environment, key)
	piece.queue_free()
	cam.queue_free()
	await process_frame


# --- Pictures --------------------------------------------------------------------------------

func _picture(label: String, env: Environment, key: Light3D) -> void:
	env.volumetric_fog_temporal_reprojection_amount = 0.8          # few frames are drawn: let the fog settle sooner
	var from := Time.get_ticks_msec()
	var times := PackedInt32Array()
	for i in frames:
		_overrides(env, key)
		var t := Time.get_ticks_msec()
		await RenderingServer.frame_post_draw
		times.append(Time.get_ticks_msec() - t)
		if "--memory" in OS.get_cmdline_user_args():
			print("NIGHT   frame %d after %d ms, %d MB (textures %d, buffers %d); pipelines: %d for what is drawn, %d for surfaces, %d for meshes, %d specialised" % [i, times[-1], _memory(),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576,
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576,
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)])
	times.sort()
	var picture := root.get_texture().get_image()
	picture.save_png("%s/%s.png" % [out, label])
	var calls := func(kind: RenderingServer.ViewportRenderInfoType) -> int:
		return RenderingServer.viewport_get_render_info(root.get_viewport_rid(), kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("NIGHT %s after %d s: %d ms a frame, %d draw calls and %d for shadows, %d MB for the screen, %d MB in all" % [label,
			(Time.get_ticks_msec() - from) / 1000, times[times.size() / 2],
			calls.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE), calls.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
			_memory()])
	if "--note" in OS.get_cmdline_user_args():
		note(picture)


func _memory() -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return 0
	var words := f.get_buffer(4096).get_string_from_ascii()
	return int(words.substr(words.find("VmRSS:") + 6, 14)) / 1024


func _watch() -> void:
	while true:
		await create_timer(2.0).timeout
		print("NIGHT   %d s, %d MB, of it %d in textures and %d in buffers" % [Time.get_ticks_msec() / 1000, _memory(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576])


func _overrides(env: Environment, key: Light3D) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			var p := a.substr(6)
			var on: Object = env if p.begins_with("env.") else key
			p = p.substr(p.find(".") + 1)
			on.set(p.get_slice(":", 0), str_to_var(p.substr(p.find(":") + 1)))


## How a picture came out, in what the screen shows (0..1).
static func note(picture: Image) -> void:
	var small := picture.duplicate() as Image
	small.convert(Image.FORMAT_RGB8)
	small.resize(320, 180, Image.INTERPOLATE_BILINEAR)
	var d := small.get_data()
	var light := PackedFloat32Array()
	var sum := Vector3.ZERO
	for i in range(0, d.size(), 3):
		var c := Vector3(d[i], d[i + 1], d[i + 2]) / 255.0
		sum += c
		light.append(c.dot(Vector3(0.2126, 0.7152, 0.0722)))
	light.sort()
	var n := light.size()
	sum /= n
	print("NIGHT   black %.1f %%  burnt out %.2f %%  tenth %.3f  middle %.3f  ninth tenth %.3f  mean %.3f %.3f %.3f" % [100.0 * light.bsearch(0.022) / n,
			100.0 * (n - light.bsearch(0.97)) / n, light[n / 10], light[n / 2], light[n * 9 / 10], sum.x, sum.y, sum.z])
