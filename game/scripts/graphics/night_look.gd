@tool
class_name NightLook
extends Resource
## How the town looks at night, all of it in one place: res://presets/night_look.tres.
##
## Open that file in the inspector (or in a text editor), change a number, save.
## A game that was started from the editor shows the change within a second; the
## next start of any other build has it. By day none of this is used, but for the
## water in the street and the group "By day on Forward+"; dusk and dawn go gradually
## from the one to the other (LightingPreset.night).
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
## How sharply wet and smooth things catch it under a clear sky. (Behind cloud there is no moon to be seen in a pane;
## the bright cloud all round is, and that comes with the sky.)
@export_range(0.0, 2.0, 0.01) var moon_glint := 0.75
## How far off it still throws shadows (metres), on High. The other levels have a share of it ("moon_reach" in
## graphics_quality.gd).
@export_range(8.0, 200.0, 1.0) var moon_shadows := 58.0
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
## How far thick mist hides their shapes, 0 to 1.
@export_range(0.0, 1.0, 0.01) var cloud_veil := 0.65
## Low over the roofs.
@export var horizon := Color(0.196, 0.212, 0.236)
## The clear sky between the clouds.
@export var open_sky := Color(0.050, 0.062, 0.088)
## The town's own lamps on the underside of the cloud, low all round.
@export var town_glow := Color(0.080, 0.071, 0.060)
## How much of the sky's light arrives on roofs, ground and walls (1: exactly
## as much as one sees up there).
@export_range(0.0, 6.0, 0.01) var sky_fill := 3.6
## So many times as much under a clear sky: that is darker, but moonlit air and ground light up the shade.
@export_range(0.5, 4.0, 0.01) var sky_fill_clear := 2.0
## So much of it on Low and Medium: nothing there keeps it out of the corners, and a wall that gets all of it looks lit.
@export_range(0.2, 1.5, 0.01) var sky_fill_low := 0.75
## Dusk and dawn stay as they were made, but their shade has at least so many times the light it has in the night
## beside them: under an open sky, and under a closed lid of cloud.
@export var evening_shade := Vector2(1.6, 2.1)
## Under a closed lid there is no red in the evening: it has the night's own sky, so many times as bright.
@export_range(1.0, 6.0, 0.01) var evening_sky := 2.6
## And one side of that sky is the lighter one, where the sun went down or will come up: at least so many times the
## night's moon.
@export_range(0.0, 3.0, 0.01) var evening_side := 1.0
## What the wet ground sends back up, under eaves and branches.
@export_range(0.0, 2.0, 0.01) var ground_bounce := 0.60
## How much of the sky comes through a leaf: what one sees of a crown from below.
@export_range(0.0, 1.0, 0.01) var leaves := 0.25
## The thin edge that the moon, or a lamp behind it, draws round a trunk, a crown, an animal, somebody in the street.
@export_range(0.0, 1.0, 0.01) var rim := 0.16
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
## The lamp shines down in a cone: degrees from its middle to its edge, and how soft that edge is. (The last few degrees cost a
## lot: 82 throw twice the shadows of 78, from things the light does not reach.)
@export_range(30.0, 85.0, 0.5) var lamp_cone := 78.0
@export_range(0.1, 4.0, 0.01) var lamp_edge := 3.5
## On a dark day the weather lights them. One sees that they burn: how much of what they shine on, 0 to 1. (The same goes
## for headlights then. Under 0.3 they throw no shadows, which saves drawing them.)
@export_range(0.0, 1.0, 0.01) var lamps_by_day := 0.15
## The short lamps along the footpaths, as a share of the others.
@export_range(0.0, 1.0, 0.01) var foot_lamp := 0.45
## How sharply wet things catch them.
@export_range(0.0, 4.0, 0.01) var lamp_glint := 1.0
## The width of the lamp's glass, in metres: how soft its shadows are.
@export_range(0.0, 1.0, 0.01) var lamp_width := 0.26

@export_group("Porches and windows")
@export_range(1800.0, 6500.0, 10.0) var porch_kelvin := 2750.0
@export_range(0.0, 10.0, 0.01) var porch_energy := 1.5
@export_range(2.0, 14.0, 0.1) var porch_reach := 7.5
## The light a lit window throws out on the porch, the steps and the lawn.
@export_range(0.0, 10.0, 0.01) var window_energy := 1.9
@export_range(2.0, 14.0, 0.1) var window_reach := 8.0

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
## The drops it is made of (from High on): white throws every light back as it came, a lamp's warm and the sky's cool.
@export var haze_drops := Color(0.86, 0.86, 0.86)
## How thick the air is in each weather, per metre.
@export var haze: Dictionary[String, float] = {"clear": 0.0040, "hazy": 0.0115, "normal": 0.0080, "windy": 0.0050,
	"foggy": 0.034, "drizzle": 0.0095, "rain": 0.0100, "storm": 0.0130, "snow": 0.0115}
## The mist that lies on the ground in patches (from High on). Rain washes it out of the air.
@export var ground_mist: Dictionary[String, float] = {"clear": 0.16, "hazy": 0.34, "normal": 0.24, "windy": 0.05,
	"foggy": 0.80, "drizzle": 0.10, "rain": 0.04, "storm": 0.02, "snow": 0.06}
## From High on the air is worked out in depth, this far (metres).
@export_range(16.0, 200.0, 1.0) var haze_reach := 72.0
## How much the lamps, the moon and the sky light the air there.
@export_range(0.0, 8.0, 0.01) var lamp_in_air := 1.15
@export_range(0.0, 8.0, 0.01) var moon_in_air := 0.5
@export_range(0.0, 4.0, 0.01) var sky_in_air := 0.55
## The mist that hangs round every lamp: how thick, and how wide (metres).
@export_range(0.0, 0.5, 0.001) var lamp_mist := 0.055
@export_range(1.0, 16.0, 0.1) var lamp_mist_width := 5.2
## The same on the other qualities, where it is drawn as a glow in the air.
@export_range(0.0, 4.0, 0.01) var lamp_glow := 1.0
## The rain where a lamp shines through it, and where nothing does.
@export_range(0.0, 6.0, 0.01) var rain_in_light := 3.2
@export_range(0.0, 2.0, 0.01) var rain_in_dark := 0.42
## Smoke over the chimneys, and breath: how much of the light on a white wall they show.
@export_range(0.0, 2.0, 0.01) var smoke_light := 0.42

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
## The lens: from High on, and on the two lower levels.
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

## The days were made on the simpler one of the engine's two renderers (OpenGL). That one adds the sun to the finished
## picture, behind the film, where it comes out about twice as strong as the same sun does on Forward+: from Medium on
## the town lay in a dull light at noon. There the sun, and what is left of it behind cloud, is so many times as strong
## as the look says ...
@export_group("By day on Forward+")
@export_range(0.5, 4.0, 0.01) var day_sun := 2.2
## ... the light in the shade from High on, where it comes from the sky and houses and trees stand in its way. Under a
## closed lid of cloud it is all the light there is, and a wall gets half of what the road gets ...
@export var day_shade: Dictionary[String, float] = {"clear": 1.35, "hazy": 1.6, "normal": 1.9, "windy": 1.8,
	"foggy": 1.5, "drizzle": 2.6, "rain": 2.7, "storm": 2.7, "snow": 1.5}
## ... in the evening, when the sun is low and most of the street has none of it, at least so much ...
@export_range(0.5, 4.0, 0.01) var day_shade_low_sun := 2.4
## ... and on Medium, where it is one colour from everywhere.
@export_range(0.5, 4.0, 0.01) var day_shade_medium := 1.0
## And where the sun shines the film is steeper: bright things brighter, dark ones darker. (Under a closed lid it stays as it was.)
@export_range(0.5, 2.0, 0.01) var day_steepness := 1.4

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
const SKY_COLOURS := ["sky_top_color", "sky_horizon_color", "sky_cloud_lit", "sky_cloud_shade", "outdoor_distance_fog_color"]
const LIGHTS := ["key_color", "outdoor_key_energy", "outdoor_key_volumetric_fog_energy", "key_angular_distance", "key_elevation_deg",
	"street_energy_scale", "outdoor_street_fog_energy", "outdoor_street_halo_low"]


## The looks on either side of the night, with the night and the day each of them stands between.
const BESIDE := {"0600": ["0300", "1000"], "1700": ["2000", "1300"]}


## Write this into the night looks of every weather. The town only: the house
## world keeps the light it was built for, so these are copies of its looks.
func dress(looks: Dictionary) -> void:
	for key: String in looks:
		var p: LightingPreset = looks[key]
		if p.resource_path != "":
			looks[key] = p.duplicate()
		var clear: LightingPreset = looks.get(key.get_slice("_", 0) + "_clear")
		if clear and p.street_lights_on and not clear.street_lights_on:
			(looks[key] as LightingPreset).lamps_show = lamps_by_day
	for id: String in NIGHTS:
		for kind: String in moon_through:
			var p: LightingPreset = looks.get("%s_%s" % [id, kind])
			if p:
				_dress(p, kind, id == "2000")
	for p: LightingPreset in looks.values():
		if p.night == 0.0:
			p.shade_light = _flat(p)
	for id: String in BESIDE:
		for kind: String in moon_through:
			var p: LightingPreset = looks.get("%s_%s" % [id, kind])
			var dark: LightingPreset = looks.get("%s_%s" % [BESIDE[id][0], kind])
			var day: LightingPreset = looks.get("%s_%s" % [BESIDE[id][1], kind])
			if p and dark and day:
				_lead_over(p, dark, day, kind)
	for key: String in looks:
		_as_bright(looks[key], key.get_slice("_", 1))


func _dress(p: LightingPreset, kind: String, evening: bool) -> void:
	var lid := overcast(kind)
	var bright := float(cloud_through.get(kind, 1.0)) * (1.06 if evening else 1.0)
	var thick := float(haze.get(kind, 0.01))
	p.night = 1.0
	p.air_light = 1.0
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
	p.volumetric_fog_albedo = haze_drops
	p.outdoor_exposure_high = exposure
	p.outdoor_exposure_low = exposure_low
	p.glow_intensity = bloom
	p.glow_bloom = 0.0
	p.saturation = saturation
	p.contrast = contrast
	p.shade_light = sky_fill * lerpf(sky_fill_clear, 1.0, smoothstep(0.0, 0.5, lid)) / FROM_SKY * _brightness(p)
	if GraphicsQuality.compatibility():
		p.outdoor_key_energy = _late(p.outdoor_key_energy, p.shade_light * sky_fill_low)


## A day as bright on Forward+ as it was made on the other renderer. An evening under a closed lid has its light from the
## night beside it, which was made on this one; and an hour before sunrise there is no sun yet, only a glow in the east
## that throws no shadows, and that is as strong on both.
func _as_bright(p: LightingPreset, kind: String) -> void:
	var before_the_sun := not p.key_shadows and p.key_elevation_deg < 10.0
	var by_day := 0.0 if before_the_sun else 1.0 - lamplit(p)
	p.sun_gain = lerpf(1.0, day_sun, by_day)
	var shade := float(day_shade.get(kind, 1.5))
	shade = lerpf(maxf(shade, day_shade_low_sun), shade, smoothstep(8.0, 24.0, p.key_elevation_deg))
	p.shade_gain = lerpf(1.0, shade, by_day)


## An evening or an early morning is never darker than the night beside it. (The looks were made for a night that was
## black: at five in the rain one saw less than at midnight.) What they were made with is kept for the next time.
func _lead_over(p: LightingPreset, dark: LightingPreset, day: LightingPreset, kind: String) -> void:
	if p.has_meta("made"):
		_give_back(p, p.get_meta("made"))
	else:
		p.set_meta("made", (SKY_COLOURS + LIGHTS).map(func(what: String) -> Variant: return p.get(what)))
	var closed := overcast(kind) > 0.7
	if closed:
		for what: String in SKY_COLOURS:
			p.set(what, lighter(dark.get(what), evening_sky))
		_lighter_side(p, evening_side * dark.outdoor_key_energy / p.outdoor_exposure_high)
		p.street_energy_scale = dark.street_energy_scale                         # the lamps have long been warm by then
		p.outdoor_street_fog_energy = lamp_in_air
		p.outdoor_street_halo_low = lamp_glow
	var wanted := (evening_shade.y if closed else evening_shade.x) * dark.shade_light / p.outdoor_exposure_high
	p.shade_light = maxf(_flat(p), minf(wanted, 0.8 * day.shade_light))      # (a foggy noon is not bright either)
	p.air_light = 0.5 if closed else 0.0


## The sun is all but down and the cloud is thick, but the sky on its side stays the lighter one: as wide as the
## moon is there, from a third of the way up, with little of the red. (Without it a white fence was darker at five
## than at three in the night.) The mist keeps the light it had.
func _lighter_side(p: LightingPreset, at_least: float) -> void:
	var was := p.outdoor_key_energy
	if was >= at_least:
		return
	p.outdoor_key_energy = at_least
	p.outdoor_key_volumetric_fog_energy *= was / at_least
	p.key_color = moon_color.lerp(p.key_color, 0.35)
	p.key_angular_distance = moon_width.y
	p.key_elevation_deg = maxf(p.key_elevation_deg, 28.0)


## 1 while the lamps are the light of the street: all night, and on an evening or a morning under a closed lid, when
## they burn as at night. What is wet shows them then.
static func lamplit(p: LightingPreset) -> float:
	return maxf(p.night, minf(p.air_light * 2.0, 1.0))


## A look as it was made, before all this.
static func as_made(p: LightingPreset) -> LightingPreset:
	if not p.has_meta("made"):
		return p
	var m: LightingPreset = p.duplicate()
	_give_back(m, p.get_meta("made"))
	m.remove_meta("made")                      # what is mixed from it is made with something else
	return m


static func _give_back(p: LightingPreset, made: Array) -> void:
	var what: Array = SKY_COLOURS + LIGHTS
	for i in what.size():
		p.set(what[i], made[i])


## So many times the flat light it was made with a look has in the shade: more than 1 for an evening that was too
## dark. (On the two lower levels such looks are exposed longer, so they take less.)
static func lift(p: LightingPreset) -> float:
	return maxf(1.0, p.shade_light / maxf(_flat(p), 0.001) * minf(1.0, p.outdoor_exposure_high / p.outdoor_exposure_low))


## What the look has for the shade by itself: one colour, from everywhere. Linear.
static func _flat(p: LightingPreset) -> float:
	return p.ambient_color.srgb_to_linear().get_luminance() * p.outdoor_ambient_energy


## 0 under an open sky, 1 under a closed lid of cloud.
static func overcast(kind: String) -> float:
	return {"clear": 0.0, "hazy": 0.45, "normal": 0.55, "windy": 0.75}.get(kind, 1.0)


## The same of a look that may be half way from one weather to the next: its moon is as wide as the cloud is thick.
func lid(p: LightingPreset) -> float:
	var span := moon_width.y - moon_width.x
	return clampf((p.key_angular_distance - moon_width.x) / span, 0.0, 1.0) if span > 0.05 else smoothstep(0.55, 0.95, p.sky_clouds)


## How far the mist hides the clouds: hardly in rain, nearly all of them in a thick fog.
func veil(p: LightingPreset) -> float:
	return cloud_veil * p.night * smoothstep(0.012, 0.034, p.outdoor_distance_fog_density)


# --- Light from the sky -------------------------------------------------------------
#
# Light in the shade comes from the sky as it is drawn: the engine takes it from the small
# picture of the sky that also serves the reflections (AT_CUBEMAP_PASS in sky.gdshader).
# How strong it is there is set in that picture, for nothing else can: Godot scales it
# with the visible sky only.
#
# From High on there is bounced light (SDFGI), and that takes the place of every other light
# in the shade: it reads the sky at all hours, or a street under a bright grey sky lies in
# the dark. The two lower levels have one flat colour by day, made for each look, and go
# over to the sky in the dusk.

const FROM_SKY := 0.9


## How much of the shade is the sky's where nothing is bounced: 0 by day, FROM_SKY at night.
static func sky_share(p: LightingPreset) -> float:
	return FROM_SKY * turned(p)


## The same as 0 to 1: how far the shade has gone over from its one flat colour to the sky.
static func turned(p: LightingPreset) -> float:
	return smoothstep(0.15, 0.45, p.night)


## How bright the sky is in the small picture: 1 as one sees it, more or less than that so that the shade gets the
## light it should have. `bounced`: from High on. (The others have it there before the shade begins to use it.)
static func sky_gain(p: LightingPreset, bounced: bool) -> float:
	var gain := p.shade_light / _brightness(p)
	if bounced:
		return gain * shade_gain(p, true)
	gain *= current().sky_fill_low * (DARKER if GraphicsQuality.compatibility() else 1.0)
	return told(lerpf(1.0, gain, smoothstep(0.0, 0.2, p.night)))


## So many times as strong as the look says is the sun ...
static func sun_gain(p: LightingPreset) -> float:
	return p.sun_gain if GraphicsQuality.forward_plus() else 1.0


## ... and the light in the shade: from High on (`bounced`), and on Medium.
static func shade_gain(p: LightingPreset, bounced: bool) -> float:
	if not GraphicsQuality.forward_plus():
		return 1.0
	return p.shade_gain if bounced else lerpf(current().day_shade_medium, 1.0, lamplit(p))


## The colour of the whole sky as it is drawn, roughly, and how bright that is. Linear.
static func _whole_sky(p: LightingPreset) -> Color:
	var cloud := p.sky_cloud_shade.srgb_to_linear().lerp(p.sky_cloud_lit.srgb_to_linear(), 0.42)
	var open := p.sky_horizon_color.srgb_to_linear().lerp(p.sky_top_color.srgb_to_linear(), 0.5)
	return open.lerp(cloud, smoothstep(0.2, 0.9, p.sky_clouds))


static func _brightness(p: LightingPreset) -> float:
	return maxf(_whole_sky(p).get_luminance(), 0.001)


## The light of the whole sky on something that floats in it, for what the engine does not
## light itself (rain, smoke, breath). Linear.
func from_sky(p: LightingPreset) -> Color:
	var cloud := p.sky_cloud_shade.srgb_to_linear().lerp(p.sky_cloud_lit.srgb_to_linear(), 0.42)
	return cloud.lerp(p.sky_horizon_color.srgb_to_linear(), 0.3) * sky_fill


# --- The Compatibility renderer -----------------------------------------------------
#
# Two things are different there. Its shaders work with colours as they are shown (sRGB) where the others work with
# light: three times as bright came out as eleven times, and a faint glow as nothing. And a light that throws shadows
# is added to the finished picture, behind the film, where the same moon makes twice the difference.

## So much light, or so many times as much, as a shader has to be told of it.
static func told(light: float) -> float:
	return pow(maxf(light, 0.0), 1.0 / 2.2) if GraphicsQuality.compatibility() else light


## The same of a colour of light that a shader gives out by itself. (By day these were chosen as they are.)
static func told_colour(light: Vector3, night: float) -> Vector3:
	return light.lerp(Vector3(told(light.x), told(light.y), told(light.z)), night)


## Wet boards and grass are darker there than they should be, by about so much: colours are multiplied as sRGB too.
const DARKER := 1.45


## The moon added late: as strong as it has to be to make the difference on something white, `shade` being the light
## that is there already, that a moon of this `energy` would have made on the film.
func _late(energy: float, shade: float) -> float:
	var more := energy * moon_color.srgb_to_linear().get_luminance()
	return energy * _from_screen(_to_screen(shade + more) - _to_screen(shade)) / more if more > 0.0001 else energy


## The dark half of the film's curve, 0 to 1 as on the screen, and the way back. (AgX as Godot has it.)
func _to_screen(light: float) -> float:
	var x := pow(light, steepness)
	return Color(x / (x + _toe()), 0.0, 0.0).linear_to_srgb().r


func _from_screen(shown: float) -> float:
	var y := Color(shown, 0.0, 0.0).srgb_to_linear().r
	return pow(y * _toe() / (1.0 - y), 1.0 / steepness)


func _toe() -> float:
	return (1.0 / 0.1841865 - 1.0) * pow(0.1841865, steepness)


# --- The picture --------------------------------------------------------------------

## What Godot has these at, and the day keeps. (On Forward+ its curve is day_steepness.)
const DAY_WHITE := 16.29
const DAY_STEEPNESS := 1.25
const DAY_BLOOM_FROM := 1.0
const DAY_GRADE := {"shadow_tint": Color(0.957, 1.0, 1.046), "light_tint": Color(1.028, 1.0, 0.969), "vignette": 0.165, "grain": 0.014}


func develop(env: Environment, p: LightingPreset) -> void:
	env.tonemap_agx_white = lerpf(DAY_WHITE, white, p.night)
	var day := lerpf(DAY_STEEPNESS, day_steepness, p.sky_sun_disc) if GraphicsQuality.forward_plus() else DAY_STEEPNESS
	env.tonemap_agx_contrast = lerpf(day, steepness, p.night)
	env.glow_hdr_threshold = lerpf(DAY_BLOOM_FROM, bloom_from, p.night)
	env.volumetric_fog_ambient_inject = sky_in_air * p.air_light


## The air before the sky, where the engine works it out in depth (from High on): by day the share of it the look was
## made for, at night all of it, so that the glow of a lamp goes over roofs and sky alike. The shader of the sky takes off
## beforehand what the air adds without the lamps, and is told here how much that is: the engine's own sum. To be called
## whenever the light in the air changes.
static func before_the_sky(env: Environment, p: LightingPreset) -> void:
	var sky := env.sky.sky_material as ShaderMaterial
	var night := p.night if env.volumetric_fog_enabled else 0.0
	env.volumetric_fog_sky_affect = lerpf(p.outdoor_sky_fog, 1.0, night)
	sky.set_shader_parameter("air_drawn", p.outdoor_sky_fog)
	sky.set_shader_parameter("air_there", env.volumetric_fog_sky_affect)
	if night <= 0.0:
		return
	var white := env.volumetric_fog_albedo.srgb_to_linear()
	var ambient := env.volumetric_fog_ambient_inject * env.ambient_light_energy
	var shade := env.ambient_light_color.srgb_to_linear() * ambient * (1.0 - env.ambient_light_sky_contribution)
	if env.sdfgi_enabled:
		var around := _whole_sky(p).lerp(TownAtmosphere.horizon(p).srgb_to_linear(), 0.5)
		shade += around * sky_gain(p, true) * env.volumetric_fog_gi_inject * BOUNCED_IN_AIR
	var moon := p.outdoor_key_volumetric_fog_energy * PI * MOON_IN_AIR
	sky.set_shader_parameter("air_through", exp(-env.volumetric_fog_density * env.volumetric_fog_length))
	sky.set_shader_parameter("air_white", Vector3(white.r, white.g, white.b) * ambient * env.ambient_light_sky_contribution)
	sky.set_shader_parameter("air_shade", Vector3(white.r * shade.r, white.g * shade.g, white.b * shade.b))
	sky.set_shader_parameter("air_moon", Vector3(white.r, white.g, white.b) * moon)
	sky.set_shader_parameter("air_forward", env.volumetric_fog_anisotropy)


## Measured in a street under seven skies: how much of the light of the whole sky the bounced light has in the air,
## and how much of the air the moon gets to between the houses.
const BOUNCED_IN_AIR := 0.43
const MOON_IN_AIR := 0.75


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
