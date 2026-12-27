@tool
class_name NightLook
extends Resource
## How the town looks at night, all of it in one place: res://presets/night_look.tres.
##
## Open that file in the inspector (or in a text editor), change a number, save.
## A game that was started from the editor shows the change within a second; the
## next start of any other build has it. By day none of this is used, and dusk
## and dawn go gradually from the one to the other (LightingPreset.night).
##
## docs/NIGHT_LIGHT.md goes through it with pictures, and says what to try first.

const FILE := "res://presets/night_look.tres"

## Moonlight that has come through cloud: grey, with a little blue in it.
@export_group("Moon")
@export var moon_color := Color(0.73, 0.81, 0.93)
## On a clear night. The weather takes its share off this.
@export_range(0.0, 3.0, 0.01) var moon_energy := 0.72
## What each weather lets through, 0 to 1.
@export var moon_through: Dictionary[String, float] = {"clear": 1.0, "hazy": 0.82, "normal": 0.78, "windy": 0.62,
	"foggy": 0.34, "drizzle": 0.38, "rain": 0.32, "storm": 0.24, "snow": 0.55}
## The width of the moon in the sky, in degrees, as the shadows show it: under
## a clear sky (hard edges) and behind a lid of cloud (soft ones).
@export var moon_width := Vector2(1.1, 7.0)
## How sharply wet and smooth things catch it: under a clear sky, and behind cloud. (Behind a closed lid there is
## no moon to be seen in a pane; the bright cloud all round is, and that comes with the sky.)
@export var moon_glint := Vector2(0.75, 0.0)
## How far off it still throws shadows (metres): High and Ultra, and the two lower qualities.
@export var moon_shadows := Vector2(58.0, 32.0)
## The same under a closed lid of cloud, where they are soft and faint: a share of it. (They are what costs most out there.)
@export_range(0.2, 1.0, 0.01) var moon_shadows_cloud := 0.65

## The whole sky is a lamp too, a wide and weak one: it lights what faces up more
## than what faces sideways, and hardly anything under a roof.
@export_group("Sky")
## The cloud where the moon gets into it, and where it does not.
@export var cloud_light := Color(0.262, 0.283, 0.312)
@export var cloud_dark := Color(0.118, 0.131, 0.152)
## How bright the clouds are in each weather (1: as above).
@export var cloud_through: Dictionary[String, float] = {"clear": 0.80, "hazy": 0.95, "normal": 0.95, "windy": 0.92,
	"foggy": 0.92, "drizzle": 1.0, "rain": 0.92, "storm": 0.74, "snow": 1.35}
## How patchy they are: thin places that wander, brighter and darker by so much.
@export_range(0.0, 1.0, 0.01) var cloud_patches := 0.55
## Low over the roofs.
@export var horizon := Color(0.196, 0.212, 0.236)
## The clear sky between the clouds.
@export var open_sky := Color(0.050, 0.062, 0.088)
## The town's own lamps on the underside of the cloud, low all round.
@export var town_glow := Color(0.080, 0.071, 0.060)
## How much of the sky's light arrives on roofs, ground and walls (1: exactly
## as much as one sees up there).
@export_range(0.0, 6.0, 0.01) var sky_fill := 3.6
## What the wet ground sends back up, under eaves and branches.
@export_range(0.0, 2.0, 0.01) var ground_bounce := 0.60
## How much of the sky comes through a leaf: what one sees of a crown from below.
@export_range(0.0, 1.0, 0.01) var leaves := 0.25
## The last bit, from everywhere: no shadow is ever quite black.
@export var shadow_fill_color := Color(0.30, 0.34, 0.41)
@export_range(0.0, 1.0, 0.001) var shadow_fill := 0.075
## The same in the rooms, away from the lamps and the windows.
@export var room_fill_color := Color(0.20, 0.24, 0.32)
@export_range(0.0, 2.0, 0.01) var room_fill := 0.42

@export_group("Street lamps")
## Colour temperature in kelvin: 2800 is a warm bulb, 3200 a halogen lamp.
@export_range(1800.0, 6500.0, 10.0) var lamp_kelvin := 3000.0
## No two lamps are the same: so many kelvin more or less, and so much brighter or duller.
@export_range(0.0, 900.0, 10.0) var lamp_kelvin_spread := 200.0
@export_range(0.0, 0.6, 0.01) var lamp_uneven := 0.16
@export_range(0.0, 60.0, 0.1) var lamp_energy := 17.0
@export_range(4.0, 40.0, 0.1) var lamp_reach := 22.0
## How fast the light falls off: 1 slowly, 2 fast.
@export_range(0.1, 4.0, 0.01) var lamp_falloff := 1.25
## The lamp shines down in a cone: degrees from its middle to its edge, and how soft that edge is.
@export_range(30.0, 85.0, 0.5) var lamp_cone := 82.0
@export_range(0.1, 4.0, 0.01) var lamp_edge := 2.6
## The short lamps along the footpaths, as a share of the others.
@export_range(0.0, 1.0, 0.01) var foot_lamp := 0.45
## How sharply wet things catch them.
@export_range(0.0, 4.0, 0.01) var lamp_glint := 1.0
## The width of the lamp's glass, in metres: how soft its shadows are.
@export_range(0.0, 1.0, 0.01) var lamp_width := 0.26
## How many of the nearest lamps throw shadows, on each quality.
@export var lamp_shadows: Dictionary[String, int] = {"low": 0, "medium": 1, "high": 4, "ultra": 6}

@export_group("Porches and windows")
@export_range(1800.0, 6500.0, 10.0) var porch_kelvin := 2750.0
@export_range(0.0, 10.0, 0.01) var porch_energy := 1.5
@export_range(2.0, 14.0, 0.1) var porch_reach := 7.5
## The light a lit window throws out on the porch, the steps and the lawn.
@export_range(0.0, 10.0, 0.01) var window_energy := 1.9
@export_range(2.0, 14.0, 0.1) var window_reach := 8.0
## How many windows throw light at once (the nearest ones), on each quality.
@export var window_lights: Dictionary[String, int] = {"low": 2, "medium": 4, "high": 8, "ultra": 12}

@export_group("Wet ground")
## How much darker the soaked asphalt is.
@export_range(0.0, 0.9, 0.01) var wet_darkening := 0.50
## The film of water between the stones, and the standing water: 0 a mirror, 1 chalk.
@export_range(0.02, 1.0, 0.01) var film_roughness := 0.34
@export_range(0.02, 1.0, 0.01) var puddle_roughness := 0.06
## How much of the low ground stands under water, 0 to 1.
@export_range(0.0, 1.0, 0.01) var puddles := 0.72
## The long streaks that lamps, lit windows and headlights far down the street draw in the wet.
@export_range(0.0, 4.0, 0.01) var reflections := 1.0
## The rings the drops make, and how far off one sees them.
@export_range(0.0, 3.0, 0.01) var ripples := 1.0
@export_range(2.0, 60.0, 0.5) var ripple_reach := 17.0

@export_group("Air")
## What far things fade into.
@export var haze_color := Color(0.176, 0.194, 0.222)
## How thick the air is in each weather, per metre.
@export var haze: Dictionary[String, float] = {"clear": 0.0040, "hazy": 0.0115, "normal": 0.0080, "windy": 0.0050,
	"foggy": 0.034, "drizzle": 0.0095, "rain": 0.0100, "storm": 0.0130, "snow": 0.0115}
## The mist that lies on the ground in patches (High and Ultra). Rain washes it out of the air.
@export var ground_mist: Dictionary[String, float] = {"clear": 0.16, "hazy": 0.34, "normal": 0.24, "windy": 0.05,
	"foggy": 0.80, "drizzle": 0.10, "rain": 0.04, "storm": 0.02, "snow": 0.06}
## High and Ultra work the air out in depth, this far (metres).
@export_range(16.0, 200.0, 1.0) var haze_reach := 72.0
## How much the lamps, the moon and the sky light the air there.
@export_range(0.0, 8.0, 0.01) var lamp_in_air := 1.15
@export_range(0.0, 8.0, 0.01) var moon_in_air := 0.5
@export_range(0.0, 4.0, 0.01) var sky_in_air := 0.7
## The mist that hangs round every lamp: how thick, and how wide (metres).
@export_range(0.0, 0.5, 0.001) var lamp_mist := 0.055
@export_range(1.0, 16.0, 0.1) var lamp_mist_width := 5.2
## The same on the other qualities, where it is drawn as a glow in the air.
@export_range(0.0, 4.0, 0.01) var lamp_glow := 1.0
## The rain where a lamp shines through it, and where nothing does.
@export_range(0.0, 6.0, 0.01) var rain_in_light := 1.6
@export_range(0.0, 2.0, 0.01) var rain_in_dark := 0.55

## Where things stand on the ground, under eaves, between boards and in hedges.
@export_group("Shade in corners")
@export_range(0.1, 4.0, 0.01) var contact_radius := 1.15
@export_range(0.0, 6.0, 0.01) var contact_strength := 1.9
@export_range(0.0, 4.0, 0.01) var contact_detail := 0.80
## How much of it also shows where a lamp shines.
@export_range(0.0, 1.0, 0.01) var contact_in_light := 0.18

@export_group("Picture")
## What the film takes for white, in kelvin. With daylight film (6500) a 3000 K lamp is orange; a camera that
## is set for the night is lower, and shows it as the warm white one remembers.
@export_range(3000.0, 6500.0, 10.0) var film_kelvin := 4800.0
## The lens: High and Ultra, and the two lower qualities.
@export_range(0.1, 6.0, 0.01) var exposure := 1.0
@export_range(0.1, 6.0, 0.01) var exposure_low := 1.0
## The brightest light that is still not pure white, and how steep the picture is (AgX).
@export_range(1.0, 40.0, 0.1) var white := 14.0
@export_range(0.5, 2.0, 0.01) var steepness := 1.19
## The bloom: how much, and how bright a thing must be to have any.
@export_range(0.0, 2.0, 0.01) var bloom := 0.22
@export_range(0.0, 8.0, 0.01) var bloom_from := 1.25
@export_range(0.0, 2.0, 0.01) var saturation := 0.96
@export_range(0.5, 1.5, 0.01) var contrast := 1.0
## The grade: dark parts a little cooler, bright ones a little warmer.
@export var shadow_tint := Color(0.965, 1.0, 1.045)
@export var light_tint := Color(1.022, 1.0, 0.972)
@export_range(0.0, 1.0, 0.01) var vignette := 0.10
@export_range(0.0, 0.1, 0.001) var grain := 0.010

static var _shown: NightLook
static var _stamp := 0


static func current() -> NightLook:
	if _shown == null:
		_shown = load(FILE) as NightLook if ResourceLoader.exists(FILE) else null
		if _shown == null:
			_shown = NightLook.new()
		_from_command_line(_shown)
		_stamp = FileAccess.get_modified_time(FILE)
	return _shown


## True once after the file has been saved again (an exported game has no such file to look at).
static func saved_again() -> bool:
	var stamp := FileAccess.get_modified_time(FILE)
	if stamp == _stamp or stamp == 0:
		return false
	_stamp = stamp
	var again := ResourceLoader.load(FILE, "", ResourceLoader.CACHE_MODE_REPLACE) as NightLook
	if again == null:
		return false
	_shown = again
	return true


## `-- --night=lamp_energy:14,exposure:1.2` tries something out without touching the file.
static func _from_command_line(look: NightLook) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night="):
			for pair in a.substr(8).split(",", false):
				var value: Variant = str_to_var(pair.substr(pair.find(":") + 1))
				look.set(pair.get_slice(":", 0), value)


# --- The night looks ---------------------------------------------------------------

## The times of LightingPresets that are night. Dawn (06:00) and sunset (17:00) stay as they were made.
const NIGHTS := ["0300", "2000"]


## Write this into the night looks of every weather. The town only: the house
## world keeps the light it was built for, so these are copies of its looks.
func dress(looks: Dictionary) -> void:
	for id: String in NIGHTS:
		for kind: String in moon_through:
			var key := "%s_%s" % [id, kind]
			var p: LightingPreset = looks.get(key)
			if p == null:
				continue
			if p.resource_path != "":
				p = p.duplicate()
				looks[key] = p
			_dress(p, kind, id == "2000")


func _dress(p: LightingPreset, kind: String, evening: bool) -> void:
	var lid := overcast(kind)
	var bright := float(cloud_through.get(kind, 1.0)) * (1.06 if evening else 1.0)
	var thick := float(haze.get(kind, 0.01))
	p.night = 1.0
	p.key_color = moon_color
	p.outdoor_key_energy = moon_energy * float(moon_through[kind]) * (0.85 if evening else 1.0)
	p.outdoor_key_volumetric_fog_energy = moon_in_air
	p.key_angular_distance = lerpf(moon_width.x, moon_width.y, lid)
	p.sky_cloud_lit = lighter(cloud_light, bright)
	p.sky_cloud_shade = lighter(cloud_dark, bright)
	p.sky_horizon_color = lighter(horizon, bright)
	p.sky_top_color = lighter(open_sky.lerp(cloud_dark, lid), bright)
	p.sky_town_glow = lighter(town_glow, 0.55 + 0.45 * lid)
	p.sky_light_glow = lerpf(0.5, 1.1, lid)
	p.outdoor_volumetric_fog_density = thick
	p.outdoor_distance_fog_density = thick
	p.outdoor_volumetric_fog_emission = Color.BLACK
	p.outdoor_distance_fog_color = lighter(haze_color, bright)
	p.outdoor_street_fog_energy = lamp_in_air
	p.outdoor_street_halo_low = lamp_glow
	p.volumetric_fog_length = haze_reach
	p.volumetric_fog_gi_inject = sky_in_air
	p.outdoor_exposure_high = exposure
	p.outdoor_exposure_low = exposure_low
	p.glow_intensity = bloom
	p.glow_bloom = 0.0
	p.saturation = saturation
	p.contrast = contrast


## 0 under an open sky, 1 under a closed lid of cloud.
static func overcast(kind: String) -> float:
	return {"clear": 0.0, "hazy": 0.45, "normal": 0.55, "windy": 0.75}.get(kind, 1.0)


# --- Light from the sky -------------------------------------------------------------
#
# By day the shade in the streets has one flat colour, made for each look. At night it
# comes from the sky as it is drawn: the engine takes it from the small picture of the
# sky that also serves the reflections (AT_CUBEMAP_PASS in sky.gdshader), and the bounced
# light of High and Ultra (SDFGI) reads the same one. How strong it is there is set in
# that picture, for nothing else can: Godot scales it with the visible sky only. At dusk
# it goes down to nothing first and up again as sky light, so nothing jumps.

const FROM_SKY := 0.9
const TURN := 0.35


## How much of the shade is the sky's: 0 by day, FROM_SKY at night.
static func sky_share(p: LightingPreset) -> float:
	return FROM_SKY * smoothstep(TURN, 1.0, p.night)


## Does the bounced light count the sky?
static func sky_counts(p: LightingPreset) -> bool:
	return p.night > TURN


## How bright the sky is in the small picture: 1 as one sees it.
func sky_gain(p: LightingPreset) -> float:
	if p.night <= TURN:
		return 1.0 - p.night / TURN
	return sky_fill / FROM_SKY * (p.night - TURN) / (1.0 - TURN)


## The light of the whole sky on something that floats in it, for what the engine does not
## light itself (rain, smoke, breath). Linear.
func from_sky(p: LightingPreset) -> Color:
	var cloud := p.sky_cloud_shade.srgb_to_linear().lerp(p.sky_cloud_lit.srgb_to_linear(), 0.42)
	return cloud.lerp(p.sky_horizon_color.srgb_to_linear(), 0.3) * sky_fill


# --- The picture --------------------------------------------------------------------

## What Godot has these at, and the day keeps.
const DAY_WHITE := 16.29
const DAY_STEEPNESS := 1.25
const DAY_BLOOM_FROM := 1.0
const DAY_GRADE := {"shadow_tint": Color(0.957, 1.0, 1.046), "light_tint": Color(1.028, 1.0, 0.969), "vignette": 0.165, "grain": 0.014}


func develop(env: Environment, p: LightingPreset) -> void:
	env.tonemap_agx_white = lerpf(DAY_WHITE, white, p.night)
	env.tonemap_agx_contrast = lerpf(DAY_STEEPNESS, steepness, p.night)
	env.glow_hdr_threshold = lerpf(DAY_BLOOM_FROM, bloom_from, p.night)
	env.volumetric_fog_ambient_inject = sky_in_air * p.night      # the haze itself is lit by the whole sky


## The last pass over the picture (post_fx.gdshader): its tint, its corners, its grain.
func grade(film: ShaderMaterial, night: float) -> void:
	for what: String in DAY_GRADE:
		var value: Variant = lerp(DAY_GRADE[what], get(what), night)
		film.set_shader_parameter(what, Vector3(value.r, value.g, value.b) if value is Color else value)


## Short contacts seat objects on the floor; large-scale shade is left to the bounced light, so that a dull
## corner does not get darkened twice. At night the sky is the only light in there, and the shade is deeper.
func corners(env: Environment, high: bool, night: float) -> void:
	env.ssao_radius = lerpf(0.82 if high else 1.2, contact_radius, night)
	env.ssao_intensity = lerpf(1.46 if high else 1.6, contact_strength, night)
	env.ssao_detail = lerpf(0.68 if high else 0.5, contact_detail, night)
	env.ssao_light_affect = lerpf(0.14 if high else 0.0, contact_in_light, night)


## A colour made brighter or darker as light is, not as paint is.
static func lighter(c: Color, by: float) -> Color:
	var l := c.srgb_to_linear() * by
	l.a = 1.0
	return l.linear_to_srgb()


# --- Colour of light --------------------------------------------------------------

## The colour of something that glows at so many kelvin (Tanner Helland's fit to
## the CIE's table; good to a hundredth between 1800 and 6500).
static func kelvin(k: float) -> Color:
	var t := clampf(k, 1000.0, 6600.0) / 100.0
	var g := (99.4708025861 * log(t) - 161.1195681661) / 255.0
	var b := 0.0 if t <= 19.0 else (138.5177312231 * log(t - 10.0) - 305.0447927307) / 255.0
	return Color(1.0, clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0))


## The same as this film shows it.
func on_film(k: float) -> Color:
	var light := kelvin(k).srgb_to_linear()
	var for_white := kelvin(film_kelvin).srgb_to_linear()
	var c := Color(light.r / for_white.r, light.g / for_white.g, light.b / maxf(for_white.b, 0.01))
	var most := maxf(c.r, maxf(c.g, c.b))
	return Color(c.r / most, c.g / most, c.b / most).linear_to_srgb()


## The lamp of this name: always the same colour and strength, a little different from the next one's.
func lamp_colour(called: String) -> Color:
	return on_film(lamp_kelvin + lamp_kelvin_spread * own(called, 1))


func lamp_strength(called: String) -> float:
	return 1.0 + lamp_uneven * own(called, 2)


## −1 to 1 from a name.
static func own(called: String, which: int) -> float:
	return float(hash("%s/%d" % [called, which]) % 2001) / 1000.0 - 1.0
