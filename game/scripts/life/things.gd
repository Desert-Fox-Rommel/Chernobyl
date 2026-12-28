class_name Things
extends RefCounted
## What the people of the town carry, and what stands about them: a paper cup,
## an umbrella, the Courier, a rake, a suitcase by a bench, the drum with a
## fire in it. Made in Blender by projects/11-street-things; one picture
## (things.jpg) colours all of them.
##
##   var cup := Things.make("cup")
##
## What is held has its origin in the fist, what stands has it on the ground.

const FILE := "res://assets/things/things.glb"
const PICTURE := "res://assets/things/things.jpg"
const BREATH := 0.26                     # how thick one puff of breath is at its thickest

static var _shapes := {}                 # name -> Mesh
static var _looks := {}                  # kind, or kind and tint -> StandardMaterial3D
static var _puff: Texture2D
static var _torn: Texture2D
static var _mist: ShaderMaterial         # everybody's breath


static func forget() -> void:
	_shapes.clear()
	_looks.clear()
	_puff = null
	_torn = null
	_mist = null


static func shape(what: String) -> Mesh:
	if _shapes.is_empty():
		var scene := (load(FILE) as PackedScene).instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_shapes[String(m.name)] = m.mesh
		scene.free()
	return _shapes.get(what)


static func look(kind: String, tint := Color.WHITE) -> StandardMaterial3D:
	var key := kind if tint == Color.WHITE else kind + tint.to_html(false)
	if _looks.has(key):
		return _looks[key]
	var m := StandardMaterial3D.new()
	m.resource_name = "thing_" + kind
	m.albedo_texture = load(PICTURE)
	m.albedo_color = tint
	m.roughness = {"gloss": 0.32, "metal": 0.42}.get(kind, 0.85)
	m.metallic = 0.9 if kind == "metal" else 0.0
	if kind in ["sheet", "canopy"]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind == "canopy":
		m.roughness = 0.6
		m.backlight_enabled = true               # a lamp above shows through the cloth
		m.backlight = Color(0.10, 0.10, 0.10)
	if kind == "glow":
		m.emission_enabled = true
		m.emission_texture = load(PICTURE)
		m.emission_energy_multiplier = 2.6
	_looks[key] = m
	return m


## A thing to hold or to put down. `tint` colours the cloth of an umbrella.
static func make(what: String, tint := Color.WHITE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = what.to_pascal_case()
	node.mesh = shape(what)
	if node.mesh:
		for s in node.mesh.get_surface_count():
			var kind := String(node.mesh.surface_get_material(s).resource_name)
			node.set_surface_override_material(s, look(kind, tint if kind == "canopy" else Color.WHITE))
	node.visibility_range_end = 55.0
	node.visibility_range_end_margin = 4.0
	if node.mesh and node.get_aabb().get_longest_axis_size() < 0.45:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF        # a cup, a torch
	else:
		TownShade.attach([node])
	return node


## A soft round spot, for smoke and breath.
static func puff() -> Texture2D:
	if _puff == null:
		var torn := FastNoiseLite.new()
		torn.seed = 7
		torn.frequency = 0.038
		torn.fractal_octaves = 3
		var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var out := Vector2(x - 31.5, y - 31.5).length() / 32.0
				var thick := 1.0 - out * 1.05 + torn.get_noise_2d(x, y) * 0.62          # no two sides alike
				img.set_pixel(x, y, Color(1, 1, 1, 0.58 * smoothstep(0.0, 0.95, thick) * smoothstep(1.0, 0.70, out)))
		img.generate_mipmaps()
		_puff = ImageTexture.create_from_image(img)
	return _puff


## Noise that repeats, for the edges of smoke and breath.
static func torn() -> Texture2D:
	if _torn == null:
		var noise := FastNoiseLite.new()
		noise.seed = 11
		noise.frequency = 0.022
		noise.fractal_octaves = 4
		var img := noise.get_seamless_image(128, 128)
		img.generate_mipmaps()
		_torn = ImageTexture.create_from_image(img)
	return _torn


## The cloud before a mouth in the cold (climate/breath.gdshader). `size`: across, when it is gone; `cold` 0..1.
static func breath(size: float, cold: float) -> CPUParticles3D:
	var p := vapour(Color(1, 1, 1, 0.0), size, 22, 1.5, 0.12)
	p.spread = 11.0
	p.damping_min = 0.9
	p.damping_max = 1.4
	(p.mesh as QuadMesh).material = mist()
	breath_as_cold(p, cold)
	return p


static func breath_as_cold(p: CPUParticles3D, cold: float, thin := 1.0) -> void:
	p.color_ramp.set_color(1, Color(1, 1, 1, BREATH * thin * smoothstep(0.0, 0.9, cold)))


static func mist() -> ShaderMaterial:
	if _mist == null:
		_mist = ShaderMaterial.new()
		_mist.shader = load("res://scripts/climate/breath.gdshader")
		_mist.set_shader_parameter("noise_tex", torn())
	return _mist


## Something thin that drifts off: tobacco smoke, the smoke of a drum, the exhaust of a car.
static func vapour(colour: Color, size: float, amount: int, life: float, rise: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 16.0
	p.initial_velocity_min = rise * 0.6
	p.initial_velocity_max = rise
	p.gravity = Vector3(0, rise * 0.25, 0)
	p.damping_min = 0.3
	p.damping_max = 0.8
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(colour, 0.0), colour, Color(colour, 0.0)])
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = puff()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 30.0
	return p


## Fine drops low over a dark road take the light the fog takes, or they are as dark as the road.
## (Its colour is then the fog's: make the vapour white.)
static func lit_like_fog(p: CPUParticles3D) -> void:
	var env := p.get_world_3d().environment
	if env == null:
		return
	var m := (p.mesh as QuadMesh).material as StandardMaterial3D
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = env.fog_light_color.lightened(0.10)
