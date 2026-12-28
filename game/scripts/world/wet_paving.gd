class_name WetPaving
extends RefCounted
## Only the actual paving receives water. Shared road materials also occur
## on buildings and drains, so leave the imported surfaces themselves alone.

const ROOT := "res://assets/finishes/"
# Albedo set, gain, amount of water held, surface frequency. Then the night's rain: how rough the film lies on
# it against the road's (trowelled concrete is finer), how much darker it soaks, and the water it holds by then.
const TYPES := {
	"road": ["macadam", 1.04, 1.0, 1.0, 1.0, 1.0, 1.0],
	"road_patch": ["macadam", 0.73, 0.78, 1.34, 0.86, 1.0, 0.86],
	"sidewalk": ["aggregate", 0.86, 0.52, 1.0, 0.70, 1.16, 0.74],
	"concrete_yard": ["aggregate", 0.93, 0.86, 1.07, 0.74, 1.12, 0.92],
}
const REFLECTION := "res://scripts/world/shaders/road_reflection.gdshader"
var _reflections: Dictionary[String, ShaderMaterial] = {}
var _materials: Dictionary[String, ShaderMaterial] = {}
var soaked := 0.0                    # 0..1: how much water lies on the street
var pools := StandingWater.new()     # where it stands, for the puddles that lie there on a dry day
var shone := {}                      # the lamps it shows from afar: count, at, light (graphics/wet_glints.gd)


func dress(town: Node3D) -> void:
	var paved: Array[AABB] = []
	for node: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		var cut := node.name == &"road_patches"
		if not node.mesh or not (cut or node.name.begins_with("ground_")):
			continue
		for i in node.mesh.get_surface_count():
			var source := node.get_active_material(i) as StandardMaterial3D
			if not source or source.resource_name not in TYPES:
				continue
			var key := source.resource_name
			if key == "road_patch" and not cut:
				continue
			node.set_surface_override_material(i, surface(key))
			paved.append(node.global_transform * node.get_aabb())
	pools.gather(town.get_parent_node_3d(), paved)
	for key in _materials:
		_give_pools(_materials[key])


func _give_pools(m: ShaderMaterial) -> void:
	if pools.map:
		m.set_shader_parameter("pools", pools.map)
		m.set_shader_parameter("pools_within", Vector4(pools.area.position.x, pools.area.position.y, pools.area.size.x, pools.area.size.y))


func surface(key: String) -> ShaderMaterial:
	if not _materials.has(key):
		_materials[key] = _make(key)
	return _materials[key]


static func moisture(preset: LightingPreset) -> float:
	# The afternoon sun dries the porous surface first. Use the same
	# continuous values as the clouds so changing weather never pops.
	var damp := clampf(0.64 + 0.36 * preset.sky_clouds - 0.26 * preset.sky_sun_disc, 0.0, 1.0)
	# After a shower the water is still there when the sun comes back.
	return lerpf(damp, 1.0, Climate.current.wet) if Climate.current else damp


## `lying` 0..1: how far the street has the water of res://presets/night_look.tres, at night and wherever it has rained.
## `night`: how far it soaks as dark as it is told there (by day wet stone is still stone).
func weather(wetness: float, detailed: bool, lying := 0.0, night := 0.0) -> void:
	# Forward+ has native screen reflections from High on. Skip the
	# extra draw on dry roads or on the lower graphics levels.
	var gl := GraphicsQuality.compatibility()
	var rain := smoothstep(0.56, 0.93, wetness)
	var look := NightLook.current()
	var bank := lerpf(0.62, 0.20, look.puddles)
	soaked = rain * lying
	# On Forward+ a puddle is water at any hour, with the sky in it, and from High on the houses and the trees.
	var up := 1.0 if GraphicsQuality.forward_plus() else smoothstep(0.05, 0.45, soaked)
	pools.put_away(up)
	var wet := {
		"moisture": wetness, "detailed": detailed, "soaked": soaked,
		"still_rough": lerpf(0.16, look.puddle_roughness, maxf(lying, up)),
		"pools_up": up, "banks": Vector2(0.29, 0.56).lerp(Vector2(bank - 0.05, bank + 0.11), lying),
		"ring_strength": look.ripples, "ring_reach": look.ripple_reach
	}
	for key in _materials:
		var base := _materials[key]
		for name: String in wet:
			base.set_shader_parameter(name, wet[name])
		var spec: Array = TYPES[key]
		base.set_shader_parameter("darkens", lerpf(0.50, minf(look.wet_darkening * spec[5], 0.95), night))
		base.set_shader_parameter("film_rough", look.film_roughness * spec[4])
		base.set_shader_parameter("retention", lerpf(spec[2], spec[6], soaked))
		if not (gl and rain > 0.0 and GraphicsQuality.value("road_mirror")) or key == "sidewalk":
			if base.next_pass:
				base.next_pass = null
			continue
		if not _reflections.has(key):
			var layer := ShaderMaterial.new()
			layer.shader = load(REFLECTION)
			layer.render_priority = -122
			layer.set_shader_parameter("water", base.get_shader_parameter("water"))
			_give_pools(layer)
			_reflections[key] = layer
		var reflection := _reflections[key]
		reflection.set_shader_parameter("rain", rain)
		reflection.set_shader_parameter("pools_up", up)
		reflection.set_shader_parameter("retention", base.get_shader_parameter("retention"))
		if base.next_pass != reflection:
			base.next_pass = reflection


## The lamps it shows from afar, `count` of them: where each is and how wide, its light and how far it reaches.
func shine(count: int, at: PackedVector4Array, light: PackedVector4Array) -> void:
	shone = {"glint_count": count, "glint_at": at, "glint_light": light}
	for key in _materials:
		for name: String in shone:
			_materials[key].set_shader_parameter(name, shone[name])


func _make(key: String) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = load("res://scripts/world/shaders/paving.gdshader")
	surface.resource_name = key
	var spec: Array = TYPES[key]
	var path: String = ROOT + spec[0]
	surface.set_shader_parameter("aggregate", load(path + ".png"))
	surface.set_shader_parameter("relief", load(path + "_n.png"))
	surface.set_shader_parameter("response", load(path + "_orm.png"))
	surface.set_shader_parameter("water", load(ROOT + "rainfall.png"))
	surface.set_shader_parameter("gain", spec[1])
	surface.set_shader_parameter("retention", spec[2])
	surface.set_shader_parameter("frequency", spec[3])
	_give_pools(surface)
	return surface
