class_name HouseDaylight
extends Node
## Daylight inside the player's house.
##
## By day the rooms had no light of their own: the lamps are off, nothing is
## baked, and the whole interior was lit by the environment's ambient alone.
## That is one flat colour, the same in every corner, and in the town world
## it is the street's (a sky blue at 1.35): the rooms came out milky, grey and
## shadowless, as if lit from everywhere at once.
##
## Three changes follow the camera and the clock.
##
## - **Window light.** A soft spot just inside every window, aimed into the
##   room and a little down, in the colour of the sky. The light now comes from
##   the windows and falls off across the room. The glass facing the sun
##   takes its tint. Shaded glass keeps cooler light from the sky. Each
##   opening still casts shadows that stop the light at inside walls.
## - **Less ambient indoors.** While the camera is in the house the ambient
##   eases down to INDOOR_AMBIENT of the preset's and a little warmer (light
##   that has bounced off wallpaper and floorboards), and the exposure up a
##   little, as an eye does coming in from the street. Outside, the preset's
##   own values stand. At night hold a little detail in the shadows by
##   easing the contrast around the lamps.
## - **Light from the floor.** From High on in Forward+ light bounces, and the
##   ambient does not count any more. But walls as thin as a house's keep most
##   of it out, and by day every ceiling was black. What a window throws on the
##   floor comes back from there as a small light without shadows, and in the
##   rooms the bounced light is stronger.
##
## Attached by main.gd after LightingPresets; runs after it and after town.gd
## (process_priority), so a preset push never undoes it for a frame.

## The house in Godot x, z (world.gd's INDOORS, with town.gd's margin).
const HOUSE := Rect2(-0.5, -8.5, 8.8, 9.0)
const HOUSE_TOP := 7.0
## What is left of the preset's ambient indoors at full daylight.
const INDOOR_AMBIENT := 0.42
## The colour the indoor ambient leans to by day, and how far.
const INDOOR_TINT := Color(0.8, 0.72, 0.62)
const INDOOR_TINT_MIX := 0.55
## The exposure indoors by day, against the preset's.
const INDOOR_EXPOSURE := 1.18
## A window's light at full daylight, per square metre of glass.
const WINDOW_ENERGY := 1.6
const WINDOW_RANGE := 6.0
const WINDOW_ANGLE := 79.0
## How far inside the glass the light stands (clear of the curtains, which hang
## up to 35 cm in and shadowed it), and how far it is aimed down.
const WINDOW_INSET := 0.48
const WINDOW_DIP := 0.405
## What comes back from the floor before a window: a share of its light, the colour boards and carpets give it, how far
## from the window the light stands, how high over the floor, and how far it reaches.
const FLOOR_SHARE := 0.18
const FLOOR_TINT := Color(1.0, 0.86, 0.70)
const FLOOR_IN := 1.1
const FLOOR_OVER := 0.5
const FLOOR_RANGE := 5.0
## Bounced light in the rooms by day, against outside.
const INDOOR_BOUNCE := 1.8
## Seconds to ease between the street and the rooms.
const EASE := 0.6

var main: Node
var presets: LightingPresets
var windows: Array[SpotLight3D] = []
var _area := {}                      # SpotLight3D -> its window's glass area
var _floor := {}                     # SpotLight3D -> the light that comes back from the floor before it
var _to_place: Array[SpotLight3D] = []      # whose floor has not been looked for yet
var _level := -1
var _indoors := 0.0
var _daylight := -1.0
var _last_look: LightingPreset
var _brightness := -1.0
var _applied := false


static func attach(main_node: Node) -> HouseDaylight:
	var node := HouseDaylight.new()
	node.name = "HouseDaylight"
	node.main = main_node
	main_node.add_child(node)
	return node


func _ready() -> void:
	process_priority = 20
	presets = main.get_node_or_null("LightingPresets") as LightingPresets
	var house := main.get("house") as Node3D
	if house:
		_make_windows(house)
	_update(0.0, true)


func _make_windows(house: Node3D) -> void:
	var middle := Vector3(HOUSE.get_center().x, 0.0, HOUSE.get_center().y)
	for n in house.find_children("glass_*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if not (nm.begins_with("glass_win_") or nm.begins_with("glass_fanlight")):
			continue
		var mi := n as MeshInstance3D
		var box: AABB = mi.global_transform * mi.get_aabb()
		var c := box.get_center()
		# the glass is thin along x or along z: the room is on the house's side of it
		var inward := Vector3(signf(middle.x - c.x), 0.0, 0.0) if box.size.x < box.size.z \
			else Vector3(0.0, 0.0, signf(middle.z - c.z))
		var width := maxf(box.size.x, box.size.z)
		var area := width * box.size.y
		add_window(main, nm.trim_prefix("glass_"), c, inward, area, HouseLights.HOME_LAYER)


func add_window(parent: Node, label: String, c: Vector3, inward: Vector3,
		area: float, layer: int) -> SpotLight3D:
	var spot := SpotLight3D.new()
	spot.name = "daylight_" + label
	spot.light_color = Color(0.86, 0.9, 1.0)
	spot.spot_range = WINDOW_RANGE
	spot.spot_angle = WINDOW_ANGLE
	spot.spot_angle_attenuation = 5.35
	spot.spot_attenuation = 1.07
	spot.light_specular = 0.165
	spot.shadow_enabled = true
	spot.shadow_bias = 1.0            # so wide a beam has coarse shadows: they drew waves on the wall across the room
	spot.shadow_blur = 2.5
	spot.light_volumetric_fog_energy = 0.0
	spot.light_energy = 0.0
	spot.visible = false
	HouseLights.confine(spot, layer, 9.0)
	parent.add_child(spot)
	var at := c + inward * WINDOW_INSET
	var beam := Basis.looking_at(inward - Vector3.UP * WINDOW_DIP, Vector3.UP)
	spot.global_transform = Transform3D(beam, at)
	windows.append(spot)
	_area[spot] = area
	var back := OmniLight3D.new()
	back.name = "from_floor_" + label
	back.omni_range = FLOOR_RANGE
	back.omni_attenuation = 1.0
	back.light_specular = 0.0
	back.light_volumetric_fog_energy = 0.0
	back.light_bake_mode = Light3D.BAKE_DISABLED
	back.light_cull_mask = spot.light_cull_mask
	back.visible = false
	HouseLights.fade(back, 9.0)
	parent.add_child(back)
	back.global_position = at + inward * FLOOR_IN - Vector3.UP * 0.9
	_floor[spot] = back
	_to_place.append(spot)
	set_physics_process(true)
	spot.tree_exiting.connect(_forget.bind(spot), CONNECT_ONE_SHOT)
	_daylight = -1.0
	return spot


func _forget(spot: SpotLight3D) -> void:
	_area.erase(spot)
	_floor.erase(spot)
	_to_place.erase(spot)
	windows.erase(spot)


## Once walls and floors are there to be hit: a stair window's floor is a storey further down.
func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() < 4:
		return
	for spot in _to_place:
		var back: OmniLight3D = _floor[spot]
		var over := Vector3(back.global_position.x, spot.global_position.y, back.global_position.z)
		var ray := PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 5.0, 1)
		var hit := spot.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit and over.y - hit.position.y > FLOOR_OVER:
			back.global_position.y = hit.position.y + FLOOR_OVER
	_to_place.clear()
	set_physics_process(false)


func _process(delta: float) -> void:
	_update(delta, false)


## How much daylight there is now: 0 at night, 1 with the sun well up.
func daylight() -> float:
	return presets.daylight_fraction if presets else 0.0


func _light_windows(p: LightingPreset, day: float) -> void:
	_last_look = p
	_brightness = presets.brightness
	_daylight = day
	_level = GraphicsQuality.revision
	var deep := GraphicsQuality.deep()
	var sun := clampf(p.sky_sun_disc, 0.0, 1.0)
	var sky := p.sky_horizon_color.lerp(Color(0.925, 0.973, 1.0), 0.64)
	var power := WINDOW_ENERGY * day * _brightness * lerpf(0.71, 1.0, sun)
	# The Forward+ shoulder rolls off more of the direct light than GL.
	if GraphicsQuality.forward_plus():
		power *= 1.14
	var rays: Vector3 = -main.moon.global_basis.z if main.moon else Vector3.DOWN
	for spot in windows:
		# The aperture is vertical even though the fill points down.
		var inward := (-spot.global_basis.z).slide(Vector3.UP).normalized()
		var direct := maxf(0.0, inward.dot(rays))
		var gain := lerpf(0.90, lerpf(0.61, 1.19, direct), sun)
		var energy := minf(float(_area[spot]), 3.0) * power * gain
		spot.light_energy = energy
		spot.light_color = sky.lerp(p.key_color, direct * sun)
		spot.visible = energy > 0.01
		var back: OmniLight3D = _floor[spot]
		back.visible = spot.visible and deep
		back.light_energy = energy * FLOOR_SHARE
		back.light_color = spot.light_color * FLOOR_TINT


func _update(delta: float, force: bool) -> void:
	if presets == null or main.get("world_env") == null:
		return
	var p := presets.preset()
	var day := daylight()
	if force or p != _last_look or day != _daylight or presets.brightness != _brightness or _level != GraphicsQuality.revision:
		_light_windows(p, day)
	# indoors: the ambient down and warmer, the exposure up, by as much as it is day
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := camera.global_position
	var inside := HOUSE.has_point(Vector2(at.x, at.z)) and at.y < HOUSE_TOP
	if not inside and main.get("homes"):
		inside = main.homes.contains(at)
	_indoors = 1.0 if force and inside else move_toward(_indoors, 1.0 if inside else 0.0, delta / EASE)
	var weight := smoothstep(0.0, 1.0, _indoors)
	if weight <= 0.0 and not _applied:
		return
	_applied = weight > 0.0  # restore the look on the last frame outside
	var f := weight * day
	var env: Environment = main.world_env.environment
	var outdoor := presets.outdoor
	var high := GraphicsQuality.deep()
	var ambient := TownAtmosphere.energy(p) if outdoor else p.ambient_energy
	var fill := TownAtmosphere.fill(p) if outdoor else p.ambient_color
	env.adjustment_contrast = lerpf(p.contrast, minf(p.contrast, 1.018), weight * (1.0 - day))
	env.ambient_light_energy = ambient * lerpf(1.0, INDOOR_AMBIENT, f)
	env.ambient_light_color = fill.lerp(INDOOR_TINT, INDOOR_TINT_MIX * f)
	env.sdfgi_energy = p.sdfgi_energy * lerpf(1.0, INDOOR_BOUNCE, f)
	if outdoor and p.night > 0.0:
		TownAtmosphere.shade_indoors(env, p, weight)       # and on the last frame outside: the sky's share is back
		NightLook.before_the_sky(env, p)
	var exposure := (p.outdoor_exposure_high if high else p.outdoor_exposure_low) if outdoor \
		else (p.exposure_high if high else p.exposure_low)
	env.tonemap_exposure = exposure * presets.brightness * lerpf(1.0, INDOOR_EXPOSURE, f)
