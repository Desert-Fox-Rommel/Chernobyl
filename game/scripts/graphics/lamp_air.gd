class_name LampAir
extends Node3D
## The wet air round the street lamps, which one sees a lamp by before one sees what it lights.
##
## From High on (Forward+) the air is worked out in depth: there every lamp hangs in a small, uneven, drifting
## cloud (lamp_mist.gdshader) that catches its cone. The other qualities have no such air. There the same cone
## is worked out along each line of sight (lamp_glow.gdshader), on a card that stands across the view.
## How much of it there is: res://presets/night_look.tres.

const CARD := 15.0                  # metres: the glow has gone long before its edge
const HUNG := 2.4                   # the middle of the mist, below the lamp

var _lamps: Array[SpotLight3D] = []
var _cards: Array[MeshInstance3D] = []
var _mists: Array[FogVolume] = []
var _cloud: ShaderMaterial
var _shown := {}                    # lamp -> the strength its card was last given


func setup(lamps: Array[SpotLight3D]) -> void:
	name = "LampAir"
	add_to_group("night_look")
	_lamps = lamps
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var glow: Shader = load("res://scripts/graphics/lamp_glow.gdshader")
	for lamp in lamps:
		var mat := ShaderMaterial.new()
		mat.shader = glow
		mat.set_shader_parameter("size", CARD)
		var card := MeshInstance3D.new()
		card.name = "glow_" + String(lamp.name)
		card.mesh = quad
		card.material_override = mat
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		card.custom_aabb = AABB(Vector3.ONE * -CARD * 0.75, Vector3.ONE * CARD * 1.5)
		card.position = lamp.position
		card.visible = false
		add_child(card)
		_cards.append(card)
	if GraphicsQuality.forward_plus():
		_make_mists()
	night_look_changed()


func _make_mists() -> void:
	var noise := NoiseTexture3D.new()
	noise.width = 32
	noise.height = 32
	noise.depth = 32
	noise.seamless = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.09
	fn.fractal_octaves = 2
	noise.noise = fn
	_cloud = ShaderMaterial.new()
	_cloud.shader = load("res://scripts/graphics/lamp_mist.gdshader")
	_cloud.set_shader_parameter("noise_tex", noise)
	for lamp in _lamps:
		var mist := FogVolume.new()
		mist.name = "mist_" + String(lamp.name)
		mist.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		mist.material = _cloud
		mist.position = lamp.position + Vector3.DOWN * HUNG
		mist.visible = false
		add_child(mist)
		_mists.append(mist)


## What res://presets/night_look.tres says, now and whenever it is saved again.
func night_look_changed() -> void:
	var look := NightLook.current()
	_shown.clear()
	for i in _lamps.size():
		var lamp := _lamps[i]
		var mat := _cards[i].material_override as ShaderMaterial
		mat.set_shader_parameter("cone", cos(deg_to_rad(lamp.spot_angle)))
		mat.set_shader_parameter("edge", lamp.spot_angle_attenuation)
		mat.set_shader_parameter("reach", lamp.spot_range)
	for mist in _mists:
		mist.size = Vector3(look.lamp_mist_width, look.lamp_mist_width * 1.1, look.lamp_mist_width)
	if _cloud:
		_cloud.set_shader_parameter("density", look.lamp_mist)


## Every frame. `deep`: the renderer works the air out by itself (from High on). `thick`: the air, per metre.
func update(deep: bool, thick: float) -> void:
	for i in _lamps.size():
		var lamp := _lamps[i]
		var strength: float = lamp.get_meta("preset_halo", 0.0)
		var burns := lamp.visible and strength > 0.0
		if i < _mists.size():
			_mists[i].visible = deep and burns
		var card := _cards[i]
		card.visible = burns and not deep
		if not card.visible:
			continue
		var light := lamp.light_color.srgb_to_linear() * (lamp.light_energy * strength)
		var now := Vector4(light.r, light.g, light.b, thick)
		if _shown.get(lamp, Vector4.INF) != now:
			_shown[lamp] = now
			var mat := card.material_override as ShaderMaterial
			mat.set_shader_parameter("light", Vector3(light.r, light.g, light.b))
			mat.set_shader_parameter("thick", thick)
