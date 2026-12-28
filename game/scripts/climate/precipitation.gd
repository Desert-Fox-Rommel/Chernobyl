class_name Precipitation
extends Node3D
## Rain, snow, splashes and dripping eaves (climate.gd owns it).
##
## Everything here is moved by its shader, not by script: a handful of draw
## calls, however hard it rains. The boxes and cylinders follow the camera;
## `SkyHeights` tells the shaders where the roofs are.

const UNDER_SNOW := -110                 # the order in which cards on the ground are drawn (climate.gd)
const MOST := {"drops": 12000, "splashes": 2600, "flakes": 15000}      # on the highest graphics level (graphics_quality.gd)
const BOX := Vector3(20.0, 12.0, 20.0)
const FLAKE_BOX := Vector3(18.0, 10.0, 18.0)
const NOISE := "res://assets/town/textures/gen/grime_mask.png"
const SQUARE := 6.0                      # metres: the places on the eaves are kept by squares, and only the near ones are drawn

var heights: SkyHeights
var stats := {}
var flow := 0.0                      # how much still runs off the roofs
var lying: ShaderMaterial            # the snow on the ground

var _kept_out := 0.0
var _drops: MultiMeshInstance3D
var _splashes: MultiMeshInstance3D
var _flakes: MultiMeshInstance3D
var _drips: MultiMeshInstance3D
var _eaves := {}                     # Vector2i -> the places in that square, as a MultiMesh keeps them
var _drips_at := Vector2i(99999, 0)
var _sheets: Array[MeshInstance3D] = []
var _cover: MeshInstance3D
var _lit: Array[ShaderMaterial] = []           # these show the light of the sky
var _water: Array[ShaderMaterial] = []         # and these a lamp behind them (lit_drop.gdshaderinc)


func setup(map: SkyHeights) -> void:
	name = "Precipitation"
	heights = map
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF       # placed every frame in update()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1986
	_drops = _swarm("rain_drops", MOST["drops"], rng)
	_splashes = _swarm("rain_splashes", MOST["splashes"], rng)
	_flakes = _swarm("snow_flakes", MOST["flakes"], rng)
	(_drops.material_override as ShaderMaterial).set_shader_parameter("box", BOX)
	(_flakes.material_override as ShaderMaterial).set_shader_parameter("box", FLAKE_BOX)
	for r: float in [12.5, 24.0]:
		_sheets.append(_sheet(r))
	_make_drips(rng)
	_make_cover()
	set_quality()


func _material(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/climate/%s.gdshader" % shader)
	heights.give_to(m)
	(_water if shader.begins_with("rain") or shader == "eave_drips" else _lit).append(m)
	return m


func _add(node: GeometryInstance3D, label: String) -> void:
	node.name = label
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.visible = false
	add_child(node)


## Many small quads, each with four random numbers of its own.
func _swarm(shader: String, count: int, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	mm.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 250, 800))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _material(shader)
	_add(node, shader)
	return node


func _sheet(radius: float) -> MeshInstance3D:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = radius * 1.5
	tube.radial_segments = 32
	tube.rings = 0
	tube.cap_top = false
	tube.cap_bottom = false
	var node := MeshInstance3D.new()
	node.mesh = tube
	var m := _material("rain_sheets")
	m.set_shader_parameter("radius", radius)
	node.material_override = m
	node.extra_cull_margin = 50.0
	_add(node, "sheet_%d" % int(radius))
	return node


func _make_drips(rng: RandomNumberGenerator) -> void:
	var edges := heights.eaves()
	stats["eaves"] = edges.size()
	var lists := {}
	for e in edges:
		var square := Vector2i(floori(e.x / SQUARE), floori(e.z / SQUARE))
		if not lists.has(square):
			lists[square] = []
		lists[square].append_array([1.0, 0.0, 0.0, e.x, 0.0, 1.0, 0.0, e.y, 0.0, 0.0, 1.0, e.z, e.w, rng.randf(), rng.randf(), rng.randf()])
	for square: Vector2i in lists:
		_eaves[square] = PackedFloat32Array(lists[square])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.custom_aabb = AABB(Vector3(-110, -20, -60), Vector3(170, 60, 220))
	_drips = MultiMeshInstance3D.new()
	_drips.multimesh = mm
	_drips.material_override = _material("eave_drips")
	_add(_drips, "eave_drips")


## There are some seventy thousand places in the town where water runs off a roof. A drop is seen from thirty metres
## or so, and that takes in a few thousand: those are handed over anew when the camera has come to another square.
func _gather_drips(eye: Vector3) -> void:
	var at := Vector2i(floori(eye.x / SQUARE), floori(eye.z / SQUARE))
	if at == _drips_at:
		return
	_drips_at = at
	var reach: float = GraphicsQuality.value("drips")
	var round := ceili(reach / SQUARE)
	var near := PackedFloat32Array()
	for x in range(at.x - round, at.x + round + 1):
		for z in range(at.y - round, at.y + round + 1):
			var square := Vector2i(x, z)
			if _eaves.has(square) and Vector2(square - at).length() * SQUARE < reach + SQUARE * 1.5:
				near.append_array(_eaves[square])
	var mm := _drips.multimesh
	mm.instance_count = near.size() / 16
	if not near.is_empty():
		mm.buffer = near
	stats["drips"] = mm.instance_count


func _make_cover() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_cover = MeshInstance3D.new()
	_cover.mesh = quad
	var m := _material("snow_cover")
	m.set_shader_parameter("noise_tex", load(NOISE))
	m.render_priority = UNDER_SNOW + 10            # under every other see-through thing but what lies on the ground
	_cover.material_override = m
	lying = m
	_cover.extra_cull_margin = 16000.0
	_cover.sorting_offset = -1000.0
	_cover.layers = HouseLights.CLEAN_LAYER         # or the road's patches, cracks and stains are painted on it
	_add(_cover, "snow_cover")


## As many as the graphics level has.
func set_quality() -> void:
	_drops.multimesh.visible_instance_count = mini(GraphicsQuality.value("drops"), MOST["drops"])
	_splashes.multimesh.visible_instance_count = mini(GraphicsQuality.value("splashes"), MOST["splashes"])
	_flakes.multimesh.visible_instance_count = mini(GraphicsQuality.value("flakes"), MOST["flakes"])
	(_drips.material_override as ShaderMaterial).set_shader_parameter("reach", GraphicsQuality.value("drips"))
	_drips_at = Vector2i(99999, 0)


## No drop nearer to the camera than this: it sits in a car, and the rain is outside.
func keep_out(metres: float) -> void:
	if metres == _kept_out:
		return
	_kept_out = metres
	for m: MultiMeshInstance3D in [_drops, _flakes]:
		(m.material_override as ShaderMaterial).set_shader_parameter("cabin", metres)


## Once a frame. `rain`, `snowing` and `lying` are 0..1; `sky` is the light a drop shows; `night` 0..1: then
## it shows less of the sky and more of the lamps (res://presets/night_look.tres).
func update(cam: Camera3D, rain: float, snowing: float, lying: float, sky: Vector3, night := 0.0) -> void:
	var eye := cam.get_global_transform_interpolated()
	var ahead := -eye.basis.z
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.05 else Vector3.FORWARD
	var wet := rain > 0.005
	var white := snowing > 0.005
	_drops.visible = wet
	_splashes.visible = wet
	_flakes.visible = white
	_drips.visible = flow > 0.01
	_cover.visible = lying > 0.002
	for m in _lit:
		m.set_shader_parameter("sky_light", NightLook.told_colour(sky, night))
	var look := NightLook.current()
	for m in _water:
		m.set_shader_parameter("sky_light", NightLook.told_colour(sky * lerpf(1.0, look.rain_in_dark, night), night))
		m.set_shader_parameter("in_light", lerpf(1.0, look.rain_in_light, night))
		m.set_shader_parameter("glitter", night)
	if wet:
		(_drops.material_override as ShaderMaterial).set_shader_parameter("eye", eye.origin + ahead * BOX.x * 0.30)
		(_splashes.material_override as ShaderMaterial).set_shader_parameter("eye", eye.origin + ahead * 5.5)
	if white:
		(_flakes.material_override as ShaderMaterial).set_shader_parameter("eye", eye.origin + ahead * FLAKE_BOX.x * 0.30)
	var sheets: int = GraphicsQuality.value("rain_sheets")
	for i in _sheets.size():
		var s := _sheets[i]
		s.visible = (wet or white) and i < sheets
		if s.visible:
			s.global_position = eye.origin
			var m := s.material_override as ShaderMaterial
			m.set_shader_parameter("flakes", white and snowing > rain)
			m.set_shader_parameter("amount", maxf(rain, snowing))
	if _drips.visible:
		_gather_drips(eye.origin)
		(_drips.material_override as ShaderMaterial).set_shader_parameter("flow", flow)
