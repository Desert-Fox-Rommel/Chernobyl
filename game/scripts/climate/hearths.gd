class_name Hearths
extends MultiMeshInstance3D
## Smoke from the chimneys under which somebody lives (climate.gd adds it).
##
## It tells who is up: the oven of the bakery is lit at half past two in the
## morning, the stoves of the houses when people rise and when they come home,
## and in the night the embers. The colder it is the more they burn. On a still
## day the smoke stands over the roofs, in a wind it lies flat and is torn.
##
## chimney_smoke.gdshader moves every puff; it only has to be told the way the
## air has gone in the last seconds.
##
## The stack of the mill is here too. Nobody has lit anything under it since 1995.

const PUFFS := 40                    # to a chimney
const LIFE := 11.0                   # seconds a puff lasts; as in the shader
const EVERY := 0.5                   # seconds between two readings of the air's way
const READINGS := 24
const ALOFT := 1.12                  # it blows harder over the roofs than between them

## The top of the flue (x, y, z), how wide it is, how it burns between fires, and the fires: from, to, how well.
const CHIMNEYS := {
	"bakery": {"at": Vector3(-60.35, 8.87, -15.93), "wide": 1.25, "low": 0.0, "lit": [[2.4, 10.5, 1.0], [10.5, 15.5, 0.45]]},
	"16": {"at": Vector3(16.50, 9.60, -4.10), "wide": 1.0, "low": 0.42, "lit": [[5.9, 9.2, 1.0], [15.8, 23.2, 0.95]]},
	"15": {"at": Vector3(-8.70, 7.66, 30.20), "wide": 0.8, "low": 0.30, "lit": [[7.2, 10.0, 0.8], [17.2, 24.0, 0.9]]},
	"garden 2": {"at": Vector3(-23.33, 9.53, -38.00), "wide": 1.0, "low": 0.25, "lit": [[5.2, 8.4, 0.9], [16.4, 22.0, 1.0]]},
	"garden 6": {"at": Vector3(-4.28, 9.38, -37.88), "wide": 1.0, "low": 0.15, "lit": [[8.4, 11.0, 0.7], [17.8, 24.0, 0.85]]},
	"garden 10": {"at": Vector3(15.60, 10.16, -41.03), "wide": 1.0, "low": 0.28, "lit": [[6.2, 9.4, 1.0], [15.2, 22.6, 1.0]]},
	"mill": {"at": Vector3(-30.0, 44.0, 149.3), "wide": 3.6, "low": 0.0, "lit": []},
}

var fires := PackedFloat32Array()    # how well each burns now, 0..1
var steam := 0.0                     # seconds the stack of the mill goes on smoking

var _paint: ShaderMaterial
var _past := PackedVector2Array()    # where the air was, newest first
var _here := Vector2.ZERO
var _since := 0.0
var _tick := 0.0


func _init() -> void:
	name = "Hearths"


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-160, -5, -140), Vector3(320, 90, 420))
	_paint = ShaderMaterial.new()
	_paint.shader = load("res://scripts/climate/chimney_smoke.gdshader")
	_paint.set_shader_parameter("noise_tex", Things.torn())
	var quad := QuadMesh.new()
	quad.material = _paint
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = PUFFS * CHIMNEYS.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := 0
	for c in CHIMNEYS.size():
		var data: Dictionary = CHIMNEYS.values()[c]
		for i in PUFFS:
			mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, data["at"]))
			mm.set_instance_custom_data(n, Color((i + rng.randf() * 0.7) / PUFFS, rng.randf(), data["wide"], c))
			n += 1
	multimesh = mm
	fires.resize(8)
	_past.resize(READINGS)


## The mill's stack smokes again, for that many seconds.
func steam_up(seconds: float) -> void:
	steam = seconds


## How well a chimney ought to draw at this hour when it is that cold.
static func burning(chimney: Dictionary, hour: float, temperature: float) -> float:
	var well: float = chimney["low"]
	for fire: Array in chimney["lit"]:
		var into := hour - float(fire[0]) + (24.0 if hour < float(fire[0]) and hour + 24.0 < float(fire[1]) else 0.0)
		var left := float(fire[1]) - float(fire[0]) - into
		if into > 0.0 and left > 0.0:
			well = maxf(well, float(fire[2]) * smoothstep(0.0, 0.4, into) * smoothstep(0.0, 0.5, left))
	return well * clampf((13.5 - temperature) / 7.0, 0.35, 1.15)


## Everything as if it had been like this for a while.
func settle(climate: Climate) -> void:
	for i in READINGS:
		_past[i] = _here - climate.wind * climate.strength * 2.6 * ALOFT * EVERY * i
	_since = 0.0
	_tick = 0.0
	update(climate, 1000.0, Vector3.ZERO, true)


func update(climate: Climate, delta: float, sky: Vector3, at_once := false) -> void:
	if not at_once:
		_here += climate.wind * climate.strength * 2.6 * ALOFT * delta
		_since += delta
		while _since >= EVERY:
			_since -= EVERY
			_past.insert(0, _here)
			_past.resize(READINGS)
		steam = maxf(steam - delta, 0.0)
		_paint.set_shader_parameter("sky_light", sky)
	var gone := PackedVector2Array()
	for p in _past:
		gone.append(_here - p)
	_paint.set_shader_parameter("gone", gone)
	_paint.set_shader_parameter("since", _since)
	_tick -= delta
	if _tick > 0.0 and not at_once:
		return
	_tick = 0.5
	var hour: float = climate.presets.time_hours
	var any := false
	for c in CHIMNEYS.size():
		var who: String = CHIMNEYS.keys()[c]
		var want := burning(CHIMNEYS[who], hour, climate.temperature)
		if who == "mill":
			want = smoothstep(0.0, 25.0, steam) * 0.9
		fires[c] = want if at_once else move_toward(fires[c], want, 0.5 / 14.0)
		any = any or fires[c] > 0.01
	visible = any
	_paint.set_shader_parameter("fires", fires)


## Does smoke come out of it now?
func burns(who: String) -> bool:
	return fires[CHIMNEYS.keys().find(who)] > 0.05
