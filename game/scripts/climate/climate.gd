class_name Climate
extends Node
## The weather over Chernobyl: what falls, how it blows, how cold it is, and
## how that changes by itself (docs/CLIMATE.md).
##
## LightingPresets lights the town and knows Sunny, Normal, Hazy and Foggy.
## This adds Windy, Drizzle, Rain, Storm and Snow to its looks
## (climate_looks.gd) and everything a look cannot show: rain that stops at the
## roofs, wet streets, water off the eaves, thunder, snow that settles and
## melts, wind in the trees and the leaves, and their sounds.
##
## Weather changes by itself every few minutes, unless a kind has been picked
## in the menu (F4, or F5 for the next one). Self-tests and screenshot tools
## get the old, still air: nothing changes there unless `-- --climate=storm` or
## another kind is given.
##
## Others ask `Climate.current` (null in the house world): `rain`, `snowing`,
## `frost`, `strength`, `temperature`, `sheltered(at)`.

## rain, snow  how hard it comes down, 0..1
## wind        1 = the light air of a still day, 3 = a storm
## gust        how uneven it blows
## warm        degrees more or less than the hour's usual
## chill       degrees the ground gets colder than the air in a still night, the more the clearer; 0 no rime
## lasts       minutes before it changes by itself
## next        what it can turn into, and how likely
const KINDS := {
	"clear": {"label": "Sunny", "rain": 0.0, "snow": 0.0, "wind": 1.0, "gust": 0.35, "warm": 1.5, "chill": 5.0, "lasts": Vector2(2.5, 4.5),
		"next": {"normal": 4.0, "windy": 2.0, "hazy": 1.0}},
	"normal": {"label": "Normal", "rain": 0.0, "snow": 0.0, "wind": 1.15, "gust": 0.4, "warm": 0.0, "chill": 3.0, "lasts": Vector2(2.0, 4.0),
		"next": {"windy": 3.0, "drizzle": 2.5, "clear": 2.0, "foggy": 1.0, "snow": 0.6}},
	"hazy": {"label": "Hazy", "rain": 0.0, "snow": 0.0, "wind": 0.7, "gust": 0.2, "warm": 0.5, "chill": 4.0, "lasts": Vector2(2.0, 3.5),
		"next": {"normal": 3.0, "clear": 2.0, "foggy": 1.0}},
	"foggy": {"label": "Foggy", "rain": 0.0, "snow": 0.0, "wind": 0.55, "gust": 0.2, "warm": -1.0, "chill": 1.0, "lasts": Vector2(2.0, 4.0),
		"next": {"normal": 2.0, "drizzle": 2.5, "windy": 1.0, "snow": 0.6}},
	"windy": {"label": "Windy", "rain": 0.0, "snow": 0.0, "wind": 2.7, "gust": 0.9, "warm": -0.5, "chill": 0.0, "lasts": Vector2(1.6, 3.0),
		"next": {"rain": 3.0, "storm": 1.5, "drizzle": 1.0, "normal": 1.5}},
	"drizzle": {"label": "Drizzle", "rain": 0.26, "snow": 0.0, "wind": 1.1, "gust": 0.4, "warm": -1.0, "chill": 0.0, "lasts": Vector2(1.6, 3.0),
		"next": {"rain": 3.5, "normal": 1.5, "foggy": 1.5}},
	"rain": {"label": "Rain", "rain": 0.66, "snow": 0.0, "wind": 1.7, "gust": 0.6, "warm": -2.0, "chill": 0.0, "lasts": Vector2(2.0, 3.6),
		"next": {"storm": 2.5, "drizzle": 2.5, "normal": 1.0}},
	"storm": {"label": "Storm", "rain": 1.0, "snow": 0.0, "wind": 3.1, "gust": 1.0, "warm": -2.5, "chill": 0.0, "lasts": Vector2(2.0, 3.2),
		"next": {"rain": 3.0, "drizzle": 1.0}},
	"snow": {"label": "Snow", "rain": 0.0, "snow": 0.75, "wind": 0.95, "gust": 0.45, "warm": -8.0, "chill": 0.0, "lasts": Vector2(2.6, 4.0),
		"next": {"normal": 2.0, "foggy": 1.0, "clear": 1.0}},
}
## In this order on F5 and in the menus.
const ORDER := ["clear", "normal", "hazy", "foggy", "windy", "drizzle", "rain", "storm", "snow"]
const SECTION := "climate"
const FIRST_NIGHT := "rainy_night_shown"         # a setting: the first start of the new night has been
const MINDS_THUNDER := "minds_thunder"        # a group: whoever is in it has thunder(metres, from)
const FIRST_CHANGE := 70.0             # seconds into a game before the weather first turns
const TURN_SECONDS := 22.0             # the light takes this long to follow weather that changes by itself

## What gets darker and shinier in the rain, by the name of its material: how
## much is left of its roughness and of its colour, and its shine when wet.
const WETTABLE := {
	"road": [0.40, 0.66, 0.62], "road_patch": [0.40, 0.66, 0.62], "paint_marking": [0.5, 0.8, 0.6], "paint_white": [0.5, 0.8, 0.6],
	"sidewalk": [0.46, 0.68, 0.58], "concrete": [0.50, 0.70, 0.55], "concrete_yard": [0.50, 0.70, 0.55],
	"photo_mill_yard_concrete": [0.50, 0.70, 0.55], "barrier_concrete": [0.6, 0.74, 0.5], "manhole": [0.5, 0.75, 0.6],
	"roof_shingle": [0.50, 0.72, 0.55], "roof_slate": [0.42, 0.70, 0.6], "roof_tin": [0.55, 0.82, 0.6],
	"wood_weathered": [0.72, 0.72, 0.45], "porch_deck": [0.62, 0.78, 0.5], "plywood": [0.75, 0.75, 0.45],
	"brick": [0.72, 0.80, 0.45], "siding": [0.78, 0.88, 0.45], "leaves": [0.55, 0.72, 0.5], "decal_leaves": [0.55, 0.72, 0.5],
	"decal_litter": [0.62, 0.70, 0.5], "leaf_mound": [0.65, 0.62, 0.5],
	"decal_crack": [0.50, 0.62, 0.6], "decal_oil": [0.35, 0.62, 0.7], "decal_tyre": [0.45, 0.42, 0.6],
	"decal_grime": [0.60, 0.70, 0.5], "decal_moss": [0.70, 0.75, 0.5], "decal_moss_strip": [0.70, 0.75, 0.5], "decal_streaks": [0.65, 0.75, 0.5],
	"m_ground_dirt": [0.6, 0.7, 0.5], "lawn_dead": [0.75, 0.75, 0.45], "lawn_leafy": [0.7, 0.75, 0.45], "grass_card": [0.8, 0.8, 0.45],
	"metal_painted": [0.8, 0.95, 0.5], "metal_rust": [0.7, 0.82, 0.5],
	# what lies about out there (small_props.gd), and the papers the wind has let go of (wind_litter.gd)
	"sp_paper_outside": [0.55, 0.60, 0.5], "sp_cardboard_outside": [0.70, 0.62, 0.45], "sp_cloth_outside": [0.75, 0.62, 0.45],
	"sp_rawwood_outside": [0.72, 0.72, 0.45], "sp_wood_outside": [0.70, 0.80, 0.5], "sp_plastic_outside": [0.55, 0.88, 0.55],
	"sp_leather_outside": [0.60, 0.75, 0.5], "sp_rubber_outside": [0.50, 0.85, 0.5], "sp_brick_outside": [0.72, 0.80, 0.45],
	"sp_rust_outside": [0.70, 0.82, 0.5], "wind_paper": [0.55, 0.62, 0.5],
}

static var current: Climate

var main: Node
var presets: LightingPresets
var heights: SkyHeights
var falling: Precipitation
var lightning: Lightning
var sound: ClimateSound
var tracks: SnowTracks
var hearths: Hearths
var breaths: Breaths
var things: WindThings                 # washing, a flag, chimes, a swing: what it moves between the houses

var kind := "normal"
var auto := true
var rain := 0.0                        # what is coming down now, eased
var snowing := 0.0
var wet := 0.0                         # how wet the streets are
var snow := 0.0                        # how much of it lies
var frost := 0.0                       # rime on grass, roofs and cars
var strength := 1.0                    # the wind now, gusts included
var gust := 0.0
var wind := Vector2(0.87, 0.49)        # the way it blows: x east, y south
var temperature := 8.0                 # degrees Celsius
var cabin := 0.0                       # the camera is in a car: metres round it where nothing falls (life/my_car.gd)

var _still := false                    # a test or a camera run: the old air, nothing changes
var _no_save := false
var _blow := 1.0                       # the wind without its gusts
var _until := 0.0                      # seconds to the next change
var _rush := 0.0                       # seconds in which rime comes and goes at once: somebody has turned the clock
var _hour_was := 0.0
var _since := 0.0                      # seconds of this weather
var _time := 0.0
var _drift := Vector2.ZERO
var _clouds := Vector2.ZERO
var _bolt_in := 6.0
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _wettable: Array = []              # [material, roughness, colour, specular, how it changes]
var _stains: Array = []                # [decal on the ground, its colour when it is dry]
var _wet_shown := -1.0
var _given := {}                       # shader value -> last number sent
var _flash_base := [0.0, Color.WHITE, 0.0]
var _flash_shown := [INF, INF]
var _level := -1
var _buttons: Array[Button] = []
var _auto_box: CheckBox
var _status: Label
var _status_timer := 0.0


## In the town only; `null` in the house world. Call after LightingPresets.attach.
static func attach(main_node: Node) -> Climate:
	var town := main_node.get_tree().get_first_node_in_group("outdoor_world") as Node3D
	var looks := main_node.get_node_or_null("LightingPresets") as LightingPresets
	if town == null or looks == null:
		return null
	var c := Climate.new()
	c.name = "Climate"
	c.main = main_node
	c.presets = looks
	c.heights = SkyHeights.read(town)
	main_node.add_child(c)
	return c


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	process_priority = 20                  # after LightingPresets and the town: the flash goes on top of their light
	_rng.randomize()
	_noise.frequency = 1.0
	ClimateLooks.add_to(presets)
	presets.dress_nights()
	falling = Precipitation.new()
	falling.setup(heights)
	add_child(falling)
	tracks = SnowTracks.new()
	tracks.setup(self, falling.lying)
	add_child(tracks)
	hearths = Hearths.new()
	add_child(hearths)
	breaths = Breaths.new()
	add_child(breaths)
	things = WindThings.new(self)
	lightning = Lightning.new()
	add_child(lightning)
	sound = ClimateSound.new()
	add_child(sound)
	add_child(things)                      # they are heard through its bus
	lightning.struck.connect(func(metres: float) -> void: sound.roll(metres, lightning.from))
	sound.heard.connect(func(metres: float, from: Vector3) -> void: get_tree().call_group(MINDS_THUNDER, "thunder", metres, from))
	var town := get_tree().get_first_node_in_group("outdoor_world")
	var leaves := town.get_node_or_null("FallingLeaves") as FallingLeaves
	if leaves:
		leaves.know(heights)
	if town.has_node("Town"):
		var grass := GrassField.sow(get_parent(), town.get_node("Town"), heights)      # blades of grass on the lawns (scripts/nature/)
		if grass:
			grass.materials.map(tracks.show_in)
	_find_wettable(town)
	_load_settings()
	_build_menu()
	_setup_input()
	temperature = _usual_temperature()
	_until = FIRST_CHANGE
	settle()
	if "--climate-selftest" in OS.get_cmdline_user_args():
		ClimateTest.run.call_deferred(self)


## Everything as it would be had this weather gone on for a while: streets wet, snow lying.
func settle() -> void:
	var k: Dictionary = KINDS[kind]
	rain = k["rain"]
	snowing = k["snow"]
	wet = smoothstep(0.0, 0.3, rain)
	snow = 1.0 if snowing > 0.0 else 0.0
	frost = _usual_frost()
	_hour_was = presets.time_hours
	_blow = 1.0 if _still else k["wind"]
	falling.flow = rain
	temperature = _usual_temperature()
	_since = 60.0
	_wet_shown = -1.0
	hearths.settle(self)
	things.settle()


# --- Which weather ---------------------------------------------------------------

## Change the weather. By hand it stays; by itself (`turn`) the light follows slowly.
func choose(which: String, by_hand := true, save := true) -> void:
	if not KINDS.has(which):
		return
	kind = which
	_since = 0.0
	if by_hand:
		auto = false
		_rush = 4.0
	_until = _minutes(which)
	presets._start_fade()
	presets.weather = which
	if by_hand:
		presets._toast_look()
	else:
		presets.fade_seconds = TURN_SECONDS
	presets._sync_ui()
	_sync()
	if save:
		_save_settings()


func next_kind() -> void:
	choose(ORDER[(ORDER.find(kind) + 1) % ORDER.size()])


func set_auto(on: bool, save := true) -> void:
	auto = on
	if on:
		_until = minf(_until, 45.0)
	_sync()
	if save:
		_save_settings()


func _minutes(which: String) -> float:
	var span: Vector2 = KINDS[which]["lasts"]
	return _rng.randf_range(span.x, span.y) * 60.0


## What this weather turns into. Snow only comes when it is cold enough for it, fog when it is not blowing.
func pick_next(from: String, roll: float) -> String:
	var choices: Dictionary = (KINDS[from]["next"] as Dictionary).duplicate()
	if choices.has("snow"):
		choices["snow"] = float(choices["snow"]) * (2.5 if _hour_temperature(presets.time_hours) < 5.0 else 0.6)
	var sum := 0.0
	for w in choices:
		sum += choices[w]
	var at := roll * sum
	for w: String in choices:
		at -= choices[w]
		if at <= 0.0:
			return w
	return choices.keys()[-1]


func _process(delta: float) -> void:
	_time += delta
	if presets.weather != kind:
		# picked in one of the older menus
		if KINDS.has(presets.weather):
			kind = presets.weather
			auto = false
			_since = 0.0
			_until = _minutes(kind)
			_sync()
			_save_settings()
	if auto and not _still:
		_until -= delta
		if _until <= 0.0:
			choose(pick_next(kind, _rng.randf()), false)
	_ease(delta)
	_blow_about(delta)
	_send()
	var cam := get_viewport().get_camera_3d()
	if cam:
		_show(cam, delta)
	_storm(delta, cam)
	_flash()
	_status_timer -= delta
	if _status_timer <= 0.0 and presets._panel and presets._panel.visible:
		_status_timer = 0.5
		_status.text = describe()


# --- Slow changes ------------------------------------------------------------------

func _ease(delta: float) -> void:
	var k: Dictionary = KINDS[kind]
	_since += delta
	# the sky darkens and the wind gets up before the first drops
	var falls: bool = _since > 5.0
	rain = move_toward(rain, float(k["rain"]) if falls or float(k["rain"]) < rain else rain, delta / 14.0)
	snowing = move_toward(snowing, float(k["snow"]) if falls or float(k["snow"]) < snowing else snowing, delta / 14.0)
	if not _still:
		_blow = move_toward(_blow, k["wind"], delta * 0.16)
	if rain > 0.02:
		wet = move_toward(wet, smoothstep(0.0, 0.3, rain), delta / 22.0)
	else:
		wet = move_toward(wet, 0.35 if snow > 0.05 and snowing < 0.02 else 0.0, delta / 150.0)
	falling.flow = move_toward(falling.flow, rain, delta / (10.0 if rain > falling.flow else 55.0))
	if snowing > 0.05:
		snow = move_toward(snow, 1.0, delta * snowing / 60.0)
	else:
		snow = move_toward(snow, 0.0, delta / (45.0 if rain > 0.1 else 110.0))
	temperature = move_toward(temperature, _usual_temperature(), delta * 0.12)
	if absf(wrapf(presets.time_hours - _hour_was, -12.0, 12.0)) > 0.25:
		_rush = 4.0
	_hour_was = presets.time_hours
	_rush = maxf(_rush - delta, 0.0)
	frost = _usual_frost() if _still else move_toward(frost, _usual_frost(), delta / (3.0 if _rush > 0.0 else 40.0))


## Late autumn, 42 degrees north: 2 at dawn, 11 in the early afternoon.
func _hour_temperature(hour: float) -> float:
	return 6.5 + 4.5 * cos((hour - 14.5) / 24.0 * TAU)


func _usual_temperature() -> float:
	var t := _hour_temperature(presets.time_hours) + float(KINDS[kind]["warm"])
	return minf(t, 0.5) if float(KINDS[kind]["snow"]) > 0.0 else t


## How thick the rime is when a night has gone on like this: it grows till the coldest hour,
## and the morning takes it. What the sun does is in _sun(): in the shade of a house some is left at ten.
func _usual_frost() -> float:
	var chill: float = KINDS[kind]["chill"]
	if chill <= 0.0:
		return 0.0
	var hour := presets.time_hours
	var coldest := hour if hour > 12.0 else minf(hour, 2.5)
	var ground := _hour_temperature(coldest) + float(KINDS[kind]["warm"]) - chill
	var left := 1.0
	if hour <= 12.0:
		left = 1.0 - (smoothstep(8.0, 13.0, hour) if _sunny() > 0.0 else smoothstep(6.5, 10.0, hour))
	return (1.0 - smoothstep(-1.5, 2.0, ground)) * left * (1.0 - smoothstep(0.1, 0.4, wet)) * (1.0 - smoothstep(0.0, 0.3, snow))


## How much sun gets through this sky.
func _sunny() -> float:
	return {"clear": 1.0, "normal": 0.9, "hazy": 0.6}.get(kind, 0.0)


## For the rime: metres towards the sun for each metre up, and how much it has melted where it shines.
## It has only just come round the houses, so their shade of a while ago is still white.
func _sun() -> Vector4:
	var hour := presets.time_hours
	if frost < 0.002 or hour > 12.0:
		return Vector4.ZERO
	var angles := LightingPresets.sun_angles(hour - 0.6)
	var thaw := smoothstep(7.2, 9.4, hour) * _sunny()
	var away := 1.0 / tan(deg_to_rad(maxf(angles.x, 4.0)))
	return Vector4(sin(deg_to_rad(angles.y)) * away, -cos(deg_to_rad(angles.y)) * away, thaw, 0.0)


## What it is like to stand about in: wind and rain make it colder than the thermometer says.
func feels_like() -> float:
	return temperature - float(KINDS[kind]["wind"]) * 1.2 - rain * 1.5


func _blow_about(delta: float) -> void:
	var uneven := 0.35 if _still else float(KINDS[kind]["gust"])
	if _still:
		strength = 1.0
		gust = 0.3
	else:
		gust = clampf(0.5 + 0.75 * _noise.get_noise_2d(_time * 0.16, 7.0) + 0.45 * _noise.get_noise_2d(_time * 0.55, 31.0), 0.0, 1.0)
		strength = _blow * lerpf(1.0, 0.62 + 0.76 * gust, uneven)
		var way := 0.51 + 0.5 * _noise.get_noise_2d(_time * 0.021, 77.0)
		wind = Vector2(cos(way), sin(way))
	_drift += wind * strength * 2.6 * delta              # BLOW in climate.gdshaderinc
	_drift = Vector2(fposmod(_drift.x, 7200.0), fposmod(_drift.y, 7200.0))        # a whole number of every box that wraps


## The wind and the wet for every shader that asks (project.godot, [shader_globals]).
func _send() -> void:
	RenderingServer.global_shader_parameter_set("climate_wind", Vector4(wind.x, wind.y, strength, gust))
	RenderingServer.global_shader_parameter_set("climate_drift", _drift)
	for pair: Array in [["climate_rain", rain], ["climate_wet", wet], ["climate_snowing", snowing], ["climate_snow", snow],
			["climate_frost", frost]]:
		if absf(float(_given.get(pair[0], -1.0)) - float(pair[1])) > 0.002:
			_given[pair[0]] = pair[1]
			RenderingServer.global_shader_parameter_set(pair[0], pair[1])
	var sun := _sun()
	if not sun.is_equal_approx(_given.get("climate_sun", Vector4.INF)):
		_given["climate_sun"] = sun
		RenderingServer.global_shader_parameter_set("climate_sun", sun)
	# what comes through the leaves of the crowns at night (foliage.gdshader)
	var above := presets.preset()
	var c := NightLook.current().from_sky(above) * (NightLook.current().leaves * above.night)
	var through := NightLook.told_colour(Vector3(c.r, c.g, c.b), 1.0)
	if not through.is_equal_approx(_given.get("climate_night_sky", Vector3.INF)):
		_given["climate_night_sky"] = through
		RenderingServer.global_shader_parameter_set("climate_night_sky", through)
	# and the edge of light round trunks and animals (RIM); by day the sun does that by itself
	var edge := NightLook.current().rim * above.night
	if absf(float(_given.get("climate_edge", -1.0)) - edge) > 0.002:
		_given["climate_edge"] = edge
		RenderingServer.global_shader_parameter_set("climate_edge", edge)


func _show(cam: Camera3D, delta: float) -> void:
	if _level != GraphicsQuality.revision:
		_level = GraphicsQuality.revision
		falling.set_quality()
	var p := presets.preset()
	var sky := TownAtmosphere.skylight(p)
	var light := Vector3(sky.r, sky.g, sky.b) + Vector3.ONE * lightning.glow * 0.5
	var at := cam.global_position
	var covered := maxf(heights.shelter(at), 1.0 if cabin > 0.0 else 0.0)
	falling.update(cam, rain, snowing, maxf(snow, frost if GraphicsQuality.value("frost") else 0.0), light, p.night)
	# Smoke and breath hang before the very sky that lights them, and are not much brighter than that.
	var thin := Vector3(sky.r, sky.g, sky.b) * lerpf(1.0, NightLook.current().smoke_light, p.night) + Vector3.ONE * lightning.glow * 0.5
	thin = NightLook.told_colour(thin, p.night)
	hearths.update(self, delta, thin)
	Things.mist().set_shader_parameter("sky_light", thin)
	breaths.update(main, breath(), covered, delta)
	falling.keep_out(cabin)
	things.update(cam, delta)
	sound.in_car = cabin > 0.0
	sound.update(delta, covered, rain, snowing, falling.flow, strength, gust, 1.0 - wet)
	if absf(wet - _wet_shown) > 0.01:
		_wet_shown = wet
		_wet_everything()
	# faster clouds in a stronger wind (they turn round the sky, the low ones ahead of the high)
	if presets._town_sky_material and not _still:
		_clouds += LightingPresets.SKY_WIND * (0.5 + strength * strength * 0.5) * delta
		presets._town_sky_material.set_shader_parameter("drift", _clouds)


# --- Lightning ------------------------------------------------------------------------

func _storm(delta: float, cam: Camera3D) -> void:
	if kind != "storm" or rain < 0.55 or _still or cam == null:
		return
	_bolt_in -= delta
	if _bolt_in <= 0.0:
		_bolt_in = _rng.randf_range(6.0, 19.0)
		lightning.strike(cam.global_position, 330.0 * exp(_rng.randf_range(0.0, 2.2)))


## A stroke lights the town for a moment. The key light, the sky and the light from it are
## LightingPresets' own: what it set is kept, and put back when the flash is over.
func _flash() -> void:
	var g := lightning.glow
	var key: DirectionalLight3D = main.moon
	var env: Environment = main.world_env.environment
	if g <= 0.004 and is_inf(_flash_shown[0]):
		return
	if is_inf(_flash_shown[0]) or not is_equal_approx(key.light_energy, _flash_shown[0]):
		_flash_base[0] = key.light_energy
		_flash_base[1] = key.light_color
	if is_inf(_flash_shown[1]) or not is_equal_approx(env.ambient_light_energy, _flash_shown[1]):
		_flash_base[2] = env.ambient_light_energy
	key.light_energy = _flash_base[0] + 3.2 * g
	key.light_color = (_flash_base[1] as Color).lerp(Color(0.78, 0.86, 1.0), clampf(g * 2.0, 0.0, 1.0))
	env.ambient_light_energy = _flash_base[2] + 1.1 * g / (1.0 - NightLook.sky_share(presets.preset()))      # the flat part of it
	_flash_shown = [key.light_energy, env.ambient_light_energy]
	if presets._town_sky_material:
		var p := presets.preset()
		var lift := Color(0.55, 0.62, 0.75) * g * 0.8
		presets._town_sky_material.set_shader_parameter("cloud_lit", p.sky_cloud_lit + lift)
		presets._town_sky_material.set_shader_parameter("cloud_shade", p.sky_cloud_shade + lift * 0.7)
	if g <= 0.004:
		key.light_energy = _flash_base[0]
		key.light_color = _flash_base[1]
		env.ambient_light_energy = _flash_base[2]
		_flash_shown = [INF, INF]


# --- Wet streets -------------------------------------------------------------------------

func _find_wettable(town: Node) -> void:
	_lay_under_snow(town)
	for d: Decal in town.find_children("*", "Decal", true, false):
		if d.cull_mask & 1 and d.global_basis.y.normalized().y > 0.7 and not heights.covered(d.global_position):
			_stains.append([d, d.modulate])
	var seen := {}
	for mi: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				_note(mi.get_active_material(s), seen)
	for mm: MultiMeshInstance3D in town.find_children("*", "MultiMeshInstance3D", true, false):
		if mm.multimesh and mm.multimesh.mesh:
			_note(mm.material_override, seen)
			for s in mm.multimesh.mesh.get_surface_count():
				_note(mm.multimesh.mesh.surface_get_material(s), seen)


## Tyre marks, cracks, oil, leaves and papers are cards a finger's breadth over the ground, and see-through things
## come after the snow: they lay on top of it. These come before it.
func _lay_under_snow(town: Node) -> void:
	var own := {}
	for card: Array in ground_cards(town):
		var m := card[2] as BaseMaterial3D
		if m.resource_name == "puddle":                        # (standing_water.gd has its own already)
			m.render_priority = Precipitation.UNDER_SNOW
			continue
		if not own.has(m):
			own[m] = m.duplicate()                             # on a wall or a windscreen it stays where it is
			own[m].render_priority = Precipitation.UNDER_SNOW
		(card[0] as MeshInstance3D).set_surface_override_material(card[1], own[m])


## [mesh, surface, material] of all cards on the ground, in the streets and in the yards beside them.
static func ground_cards(town: Node) -> Array:
	var found := []
	for named: String in ["decals*", "close_*"]:
		for mi: MeshInstance3D in town.find_children(named, "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count() if mi.mesh else 0:
				var m := mi.get_active_material(s) as BaseMaterial3D
				if m and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and (named == "decals*" or m.resource_name.begins_with("decal_")):
					found.append([mi, s, m])
	return found


func _note(m: Material, seen: Dictionary) -> void:
	if m == null or seen.has(m):
		return
	seen[m] = true
	var b := m as BaseMaterial3D
	if b and WETTABLE.has(b.resource_name):
		_wettable.append([b, b.roughness, b.albedo_color, b.metallic_specular, WETTABLE[b.resource_name]])


func _wet_everything() -> void:
	# the roads, lawns, leaves, trees and parked cars have shaders that know how damp they are (WetPaving.moisture)
	get_tree().call_group("weather_surfaces", "update_paving", presets.preset(), GraphicsQuality.value("fine_grain"))
	for w: Array in _wettable:
		var b := w[0] as BaseMaterial3D
		var how: Array = w[4]
		b.roughness = float(w[1]) * lerpf(1.0, how[0], wet)
		var c: Color = (w[2] as Color) * lerpf(1.0, how[1], wet)
		c.a = (w[2] as Color).a
		b.albedo_color = c
		b.metallic_specular = lerpf(w[3], maxf(how[2], w[3]), wet)
	for stain: Array in _stains:
		if is_instance_valid(stain[0]):
			var d := stain[0] as Decal
			var c: Color = (stain[1] as Color) * lerpf(1.0, 0.62, wet)          # as the road does; left dry they shone out of it
			c.a = d.modulate.a                                                 # (standing_water.gd's)
			d.modulate = c


# --- For the others ------------------------------------------------------------------------

## 0 in the open .. 1 indoors: how much cover there is over a point.
func sheltered(at: Vector3) -> float:
	return heights.shelter(at)


## Would somebody standing here get wet?
func rained_on(at: Vector3) -> bool:
	return rain > 0.08 and not heights.covered(at)


## What a foot comes down on out here: "snow", "wet" where water stands on something hard, "frost" on stiff grass, or "".
func underfoot(at: Vector3) -> String:
	if (snow < 0.35 and wet < 0.6 and frost < 0.35) or absf(heights.at(at.x, at.z) - at.y) > 0.4:
		return ""
	if snow >= 0.35:
		return "snow"
	if heights.is_hard(at.x, at.z):
		return "wet" if wet >= 0.6 else ""
	return "frost" if frost >= 0.35 else ""


## Is it dark enough under this sky for a driver to have the lamps on?
func gloomy() -> bool:
	return kind in ["hazy", "foggy", "rain", "storm", "snow", "drizzle"]


## Can you see your breath?
func breath() -> float:
	return clampf((9.0 - temperature) / 8.0, 0.0, 1.0)


func describe() -> String:
	var from := fposmod(rad_to_deg(atan2(-wind.x, wind.y)), 360.0)
	var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	return "%s   %d \u00b0C   wind %d km/h from %s%s" % [KINDS[kind]["label"], roundi(temperature),
		roundi(strength * strength * 3.2 + strength * 5.0), names[roundi(from / 45.0) % 8], "   changing" if auto else ""]


# --- Settings, keys, menu ---------------------------------------------------------------------

func _load_settings() -> void:
	kind = presets.weather if KINDS.has(presets.weather) else "normal"
	var config := ConfigFile.new()
	if config.load(BuildFlavor.settings_file()) == OK:
		var saved := str(config.get_value(SECTION, "kind", kind))
		if ClimateLooks.KINDS.has(saved):
			kind = saved                                   # the older kinds are kept by LightingPresets
		var on: Variant = config.get_value(SECTION, "auto", auto)
		if on is bool:
			auto = on
	var asked := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--climate=") and KINDS.has(arg.get_slice("=", 1)):
			asked = arg.get_slice("=", 1)
		elif arg in GameFeel.TEST_ARGS or arg.ends_with("-selftest") \
				or arg.begins_with("--preset=") or arg.begins_with("--weather="):
			_still = true
			_no_save = true
	if asked:
		kind = asked
		auto = false
		_still = false
		_no_save = true
	elif _still:
		kind = presets.weather
		auto = false
	elif not _no_save and presets.outdoor and not BuildFlavor.is_day() and not DisplayMode.left_alone():
		if not config.get_value(SECTION, FIRST_NIGHT, false):
			# Three in the morning, and it rains: what the town's nights were lit for. Once, whatever was
			# saved before; from then on the time and the weather are the player's again.
			kind = "rain"
			presets.time_hours = 3.0
			config.set_value(SECTION, FIRST_NIGHT, true)
			config.save(BuildFlavor.settings_file())
			presets.weather = ""
		elif not config.has_section_key(SECTION, "kind") \
				and not str(config.get_value(LightingPresets.SECTION, "weather", "")) in LightingPresets.WEATHER_CHOICES:
			kind = "rain"                                  # and it goes on raining until somebody asks for another weather
	if kind != presets.weather:
		presets.weather = kind
		presets._show_target()
		presets._sync_ui()


func _save_settings() -> void:
	if _no_save:
		return
	var config := ConfigFile.new()
	config.load(BuildFlavor.settings_file())             # keep the other sections
	config.set_value(SECTION, "kind", kind)
	config.set_value(SECTION, "auto", auto)
	if not kind in LightingPresets.WEATHER_CHOICES:
		config.set_value(LightingPresets.SECTION, "weather", "normal")
	else:
		config.set_value(LightingPresets.SECTION, "weather", kind)
	config.save(BuildFlavor.settings_file())


func _setup_input() -> void:
	if not InputMap.has_action("next_weather"):
		InputMap.add_action("next_weather")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_F5
		InputMap.action_add_event("next_weather", e)
	var hud: Label = main.get("_hud")
	if hud and not hud.text.contains("F5"):
		hud.text += "   F5 weather"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("next_weather"):
		next_kind()
		get_viewport().set_input_as_handled()


## Two more rows in the World menu (F4), under its own weather buttons.
func _build_menu() -> void:
	if presets._panel == null:
		return
	var box := presets._panel.get_child(0).get_child(0) as VBoxContainer
	var row := presets._row(box, "")
	for w: String in ClimateLooks.KINDS:
		var b := presets._toggle_button(row, ClimateLooks.KINDS[w]["label"], choose.bind(w))
		b.set_meta("weather", w)
		_buttons.append(b)
	box.move_child(row, 3)
	row = presets._row(box, "Climate")
	_auto_box = CheckBox.new()
	_auto_box.text = "CHANGES BY ITSELF   (F5: the next weather)"
	_auto_box.toggled.connect(func(on: bool) -> void: set_auto(on))
	row.add_child(_auto_box)
	box.move_child(row, 4)
	row = presets._row(box, "Outside")
	_status = Label.new()
	_status.modulate = Color(1, 1, 1, 0.75)
	row.add_child(_status)
	box.move_child(row, 5)
	presets._panel.position.y -= 50.0
	_sync()


func _sync() -> void:
	if _auto_box == null:
		return
	for b in _buttons:
		b.set_pressed_no_signal(b.get_meta("weather") == kind)
	_auto_box.set_pressed_no_signal(auto)
	_status.text = describe()
