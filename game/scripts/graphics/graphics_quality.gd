class_name GraphicsQuality
extends RefCounted
## The graphics levels: what Low, Medium, High, Very High and Ultra mean, all of it in one table.
##
## Low is for a weak PC, an old laptop whose picture comes out of the processor and that has little memory:
## what is not the town itself goes there. Ultra has everything the engine and the town can do at its most,
## and wants a strong graphics card. Whatever depends on the level asks for it by name,
## GraphicsQuality.value("lamp_shadows"): a level is changed here and nowhere else.
##
## A player can also set each of the PARTS by itself (Settings > Graphics, scripts/feel/graphics_page.gd). It then has the
## values of another level. docs/GRAPHICS_LEVELS.md goes through all of them. With which level a PC starts is up to
## scripts/graphics/graphics_start.gd.

const LEVELS: Array[String] = ["low", "medium", "high", "very_high", "ultra"]
const NAMES: Dictionary[String, String] = {"low": "Low", "medium": "Medium", "high": "High", "very_high": "Very High", "ultra": "Ultra"}
const PARTS: Dictionary[String, String] = {
	"textures": "Textures", "shadows": "Shadows", "lighting": "Light, reflections, fog", "edges": "Smooth edges",
	"view": "Distance and detail", "nature": "Grass, leaves, rain", "film": "Camera effects",
}

## What each level has: Low, Medium, High, Very High, Ultra. A name that ends in _gl is the same thing on OpenGL
## (the Compatibility renderer), where it differs. Lengths are in metres.
const TABLE := {
	"picture": {
		# Drawn by the simpler one of the engine's two renderers (OpenGL, "Compatibility"), which old and built-in graphics are
		# better at. From the next start on.
		"simple": [true, false, false, false, false],
		# The town is drawn with so many lines at most and then enlarged to the window. 0: as many as the window has.
		"lines": [540, 720, 0, 0, 0],
		# In a way that keeps it sharp (FSR, Forward+). It takes longer than to blur it a little.
		"sharp": [false, true, true, true, true],
	},
	"textures": {
		# No picture on a surface is wider than so many pixels (0: as it was made). This is most of the memory the game
		# needs (graphics/texture_diet.gd).
		"texture_side": [512, 1024, 0, 0, 0],
		"anisotropy": [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X, Viewport.ANISOTROPY_16X, Viewport.ANISOTROPY_16X],
		# Roads, lawns and paint have a second, finer grain close by.
		"fine_grain": [false, false, true, true, true],
		# Stains, and the pattern in the flashlight's beam, stay sharp at a flat angle.
		"fine_decals": [false, false, true, true, true],
	},
	"shadows": {
		# The sun and the moon. How far off they throw shadows by day, and at night as a share of moon_shadows in the night's own
		# file (0: the moon throws none). From how many pictures, how large those are, and as fine numbers (32 bits).
		"sun_reach": [32.0, 60.0, 110.0, 150.0, 220.0],
		"sun_reach_gl": [32.0, 60.0, 60.0, 75.0, 150.0],
		"moon_reach": [0.0, 0.55, 1.0, 1.35, 2.0],
		"moon_reach_gl": [0.0, 0.55, 0.55, 0.7, 1.4],
		"sun_splits": [1, 1, 4, 4, 4],
		"sun_splits_gl": [1, 1, 1, 1, 4],
		"sun_atlas": [1024, 2048, 4096, 8192, 8192],
		"sun_fine": [false, false, false, false, true],
		# The sun is a disc, not a point: its shadows are sharp at the foot of a thing and soft further off. With the few samples
		# of the two lower levels they came out as black and white dots.
		"wide_sun": [false, false, true, true, true],
		# All lamps together. In the mill's east wing alone there are forty.
		"lamp_atlas": [2048, 2048, 4096, 8192, 8192],
		"lamp_fine": [false, false, false, false, true],
		"softness": [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
			RenderingServer.SHADOW_QUALITY_SOFT_HIGH, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA],
		# On OpenGL another filter is another version of every shader, and the game stands still while those are made.
		"softness_gl": [RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
			RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH],
		# How many of the nearest street lamps throw shadows. (On OpenGL each of them draws all it shines on once more.)
		"lamp_shadows": [0, 1, 4, 6, 16],
		"lamp_shadows_gl": [0, 1, 3, 3, 6],
		# And how many of the headlights and torches near by.
		"beam_shadows": [0, 0, 0, 2, 6],
		"beam_shadows_gl": [0, 0, 0, 0, 1],
		# Of the lit windows and front doors that throw light on what stands before them ("window_lights").
		"window_shadows": [0, 0, 0, 4, 24],
		"window_shadows_gl": [0, 0, 0, 0, 2],
		# How many of the nearest lamps in rooms, and of the windows the day comes in at, throw shadows (99: all of them).
		"room_shadows": [0, 3, 99, 99, 99],
		"room_shadows_gl": [0, 2, 99, 99, 99],
		# The rooms' lamps burn, with their shadows, up to this far off.
		"room_lamps": [10.0, 14.0, 22.0, 32.0, 50.0],
		# Seen through the windows they burn from further off, without shadows. (On OpenGL that costs one more drawing of everything.)
		"rooms_shine": [0.0, 0.0, 80.0, 120.0, 200.0],
		"rooms_shine_gl": [0.0, 0.0, 0.0, 0.0, 0.0],
		"mill_lamps": [14.0, 14.0, 24.0, 34.0, 55.0],
		"porch_lamp": [60.0, 45.0, 50.0, 70.0, 110.0],
		"porch_shadow": [false, true, true, true, true],
		# The player's own torch: it is held so near the eye that its shadows hardly show.
		"torch_shadow": [false, false, true, true, true],
		# What is smaller than this throws no shadow out of doors.
		"small_casters": [1.6, 0.5, 0.0, 0.0, 0.0],
		"wood_shadows": [false, false, true, true, true],
	},
	"lighting": {
		# Forward+ only: the light that bounces (SDFGI, SSIL), the air worked out in depth, and reflections of the scene itself.
		"deep": [false, false, true, true, true],
		"bounce_cascades": [4, 4, 4, 5, 6],
		"bounce_rays": [RenderingServer.ENV_SDFGI_RAY_COUNT_8, RenderingServer.ENV_SDFGI_RAY_COUNT_8, RenderingServer.ENV_SDFGI_RAY_COUNT_16,
			RenderingServer.ENV_SDFGI_RAY_COUNT_32, RenderingServer.ENV_SDFGI_RAY_COUNT_128],
		"bounce_frames": [RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_4_FRAMES, RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_4_FRAMES, RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_4_FRAMES,
			RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_2_FRAMES, RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_1_FRAME],
		"bounce_half": [true, true, false, false, false],
		"mirror_steps": [64, 64, 64, 160, 512],
		"mirror_half": [true, true, true, false, false],
		# The shade in corners and where things stand.
		"corners": [false, true, true, true, true],
		"corner_quality": [RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH,
			RenderingServer.ENV_SSAO_QUALITY_HIGH, RenderingServer.ENV_SSAO_QUALITY_ULTRA],
		"corner_half": [true, true, true, false, false],
		"corner_target": [0.5, 0.5, 0.5, 0.5, 1.0],
		# OpenGL has none of those. The town has a simpler shade of its own there, and draws its wet roads a second time.
		"contact_shade": [false, false, true, true, true],
		"road_mirror": [false, false, true, true, true],
		"air_cells": [64, 64, 96, 128, 192],
		# How far off a street lamp burns, and the small lights: jack-o'-lanterns, torches, headlights, a fire in a drum (as a share).
		"lamps_seen": [50.0, 70.0, 90.0, 130.0, 200.0],
		"lamps_seen_gl": [30.0, 45.0, 55.0, 75.0, 110.0],
		"small_lights": [0.4, 0.75, 1.0, 1.5, 2.5],
		# How many lit windows and front doors throw light on what stands before them. (On OpenGL a road works out every lamp in
		# the picture for each of its pixels, however far off that lamp is.)
		"window_lights": [2, 4, 8, 12, 24],
		"window_lights_gl": [1, 3, 5, 5, 8],
		# How many lamps the wet street shows from afar. (Its shader has room for 16.)
		"glints": [3, 7, 12, 14, 16],
		# The picture of the sky that everything smooth shows.
		"sky_size": [Sky.RADIANCE_SIZE_32, Sky.RADIANCE_SIZE_64, Sky.RADIANCE_SIZE_64, Sky.RADIANCE_SIZE_128, Sky.RADIANCE_SIZE_256],
		# The rooms' own reflections (from the next start).
		"room_mirror": [128, 256, 256, 512, 1024],
		"skin": [RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED, RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW, RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW,
			RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM, RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_HIGH],
	},
	"edges": {
		"msaa": [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X],
		"msaa_gl": [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_8X],
		# Over time: it also calms twigs, wires and glints. OpenGL has none; there the film smooths edges (graphics/post_fx.gdshader).
		"over_time": [false, true, true, true, true],
		"film_edges": [false, false, true, true, true],
	},
	"view": {
		# A thing gets a simpler shape once that is so many pixels wrong. 0: never.
		"simpler": [5.0, 2.5, 1.0, 0.5, 0.0],
		# How far off things are drawn, as a share of what each was given (graphics/view_distance.gd).
		"distance": [0.5, 0.75, 1.0, 1.5, 2.5],
		# What was given nothing goes at so many times its own length. 0: never.
		"small_things": [36.0, 80.0, 0.0, 0.0, 0.0],
		# What stands in the rooms of number 14, seen from outside; and the mill's first bay.
		"rooms_seen": [9.0, 20.0, 45.0, 70.0, 110.0],
		"mill_seen": [45.0, 60.0, 90.0, 120.0, 160.0],
		# From here on a house or a car is one simple piece, not dozens (graphics/plain_far.gd). 0: never.
		"plain_from": [30.0, 50.0, 0.0, 0.0, 0.0],
		# The wood: whole trees, and beyond them pictures of trees.
		"wood_near": [30.0, 45.0, 80.0, 125.0, 200.0],
		"wood_far": [215.0, 260.0, 440.0, 440.0, 600.0],
		"horizon": [141.0, 190.0, 238.0, 300.0, 400.0],
		# Past this nobody is drawn or moved.
		"people": [45.0, 55.0, 70.0, 110.0, 170.0],
		# People and animals further off than this move in every second frame, and a little further in every third.
		"every_frame": [12.0, 20.0, 28.0, 60.0, 100000.0],
		# And who is not in the picture at all, in every so-many-th.
		"unseen_frame": [5, 3, 1, 1, 1],
	},
	"nature": {
		# Blades of grass, close by and further round: a share of those there are.
		"grass_near": [0.15, 0.5, 1.0, 1.0, 1.0],
		"grass_far": [0.0, 0.35, 1.0, 1.0, 1.0],
		# How much closer they stand along each side, how much wider the two fields are, and a third, coarser one round them,
		# so many metres across.
		"grass_dense": [1.0, 1.0, 1.0, 1.15, 1.5],
		"grass_wide": [1.0, 1.0, 1.0, 1.25, 1.6],
		"grass_beyond": [0.0, 0.0, 0.0, 46.0, 76.0],
		"leaves": [90, 190, 420, 600, 900],
		"drops": [1100, 3000, 5200, 7000, 12000],
		"splashes": [220, 600, 1100, 1500, 2600],
		"flakes": [1500, 3400, 6500, 9000, 15000],
		"rain_sheets": [1, 2, 2, 2, 2],
		# Water that runs off the roofs is seen so far off.
		"drips": [12.0, 20.0, 34.0, 40.0, 55.0],
		# Hoarfrost on clear cold nights is drawn like snow, over the whole town once more.
		"frost": [false, true, true, true, true],
		"mill_dust": [50, 90, 220, 300, 450],
	},
	"film": {
		# The film at the very end: grade, a little grain, darker corners.
		"film": [false, true, true, true, true],
		"clarity": [false, false, true, true, true],
		"glow": [false, true, true, true, true],
		"fine_glow": [false, false, true, true, true],
		# The far street a little soft, and the rifle before the eye.
		"blur": [false, false, true, true, true],
		"blur_quality": [RenderingServer.DOF_BLUR_QUALITY_VERY_LOW, RenderingServer.DOF_BLUR_QUALITY_LOW, RenderingServer.DOF_BLUR_QUALITY_LOW,
			RenderingServer.DOF_BLUR_QUALITY_MEDIUM, RenderingServer.DOF_BLUR_QUALITY_HIGH],
		"no_bands": [false, false, true, true, true],
	},
}
const AT_LEAST := 0.25               # the smallest share of the window's lines that is still a picture
const MOST := 2.0                    # and the largest there is any use in

## The level that is on, and the parts the player has set by itself: part -> level.
static var level := "high"
static var own: Dictionary[String, String] = {}
## How large the picture is drawn, chosen by the player: a share of the window, 0 for what the level says.
static var own_scale := 0.0
## How many of the level's lines suit this PC, as a share: fewer on a slow one, more on a quick one (graphics/graphics_start.gd
## finds it out).
static var fit := 1.0
## Goes up with every change. Who depends on the level keeps the number they last saw.
static var revision := 0

## A piece of the town for Forward+ can be put together under another renderer (tools/night_views.gd).
static var stand_in := "":
	set(renderer):
		stand_in = renderer
		revision += 1

static var _part_of: Dictionary[String, String] = {}
static var _now := {}                # what has been asked for since the last change: some ask in every frame
static var _now_at := -1
static var _tried := {}              # -- --graphics=lamp_shadows:9,lines:400 tries single values out


static func method() -> String:
	return stand_in if stand_in else RenderingServer.get_current_rendering_method()


static func forward_plus() -> bool:
	return method() == "forward_plus"


static func compatibility() -> bool:
	return method() == "gl_compatibility"


# --- What a level has --------------------------------------------------------------

## What the present level has for `name`, a row of the TABLE.
static func value(name: String) -> Variant:
	if _now_at != revision:
		_now_at = revision
		_now.clear()
	var known: Variant = _now.get(name)
	if known == null:
		known = _look_up(name)
		_now[name] = known
	return known


static func _look_up(name: String) -> Variant:
	if _part_of.is_empty():
		_sort_out()
	if _tried.has(name):
		return _tried[name]
	var row := name + "_gl" if compatibility() and _part_of.has(name + "_gl") else name
	var part := _part_of[row]
	return TABLE[part][row][LEVELS.find(own.get(part, level))]


static func _sort_out() -> void:
	for part: String in TABLE:
		for row: String in TABLE[part]:
			_part_of[row] = part
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--graphics="):
			for pair in a.get_slice("=", 1).split(",", false):
				_tried[pair.get_slice(":", 0)] = str_to_var(pair.get_slice(":", 1))


## Another level. The parts the player has set by itself stay as they are.
static func choose(wanted: String) -> void:
	level = wanted
	revision += 1


## One part by itself; "" gives it back to the level.
static func choose_part(part: String, wanted: String) -> void:
	if wanted in LEVELS and wanted != level:
		own[part] = wanted
	else:
		own.erase(part)
	revision += 1


static func part_level(part: String) -> String:
	return own.get(part, level)


## Everything as the level has it.
static func forget_own() -> void:
	own.clear()
	own_scale = 0.0
	fit = 1.0
	revision += 1


## "High", or "High, with changes" when some part has been set by itself.
static func spoken(brief := false) -> String:
	var changed := not own.is_empty() or own_scale > 0.0
	return NAMES[level] + (("*" if brief else ", with changes") if changed else "")


static func after(wanted: String) -> String:
	return LEVELS[(LEVELS.find(wanted) + 1) % LEVELS.size()]


static func is_level(wanted: String) -> bool:
	return wanted in LEVELS


## The air is worked out in depth and light bounces off things (Forward+, from High on). Those looks are lit and exposed
## in another way than the others.
static func deep() -> bool:
	return forward_plus() and value("deep")


# --- What the player has set by itself ---------------------------------------------

const KEPT := "own_"


static func load_own(config: ConfigFile) -> void:
	own.clear()
	for part in PARTS:
		var wanted := str(config.get_value("graphics", KEPT + part, "")).strip_edges().to_lower()
		if wanted in LEVELS:
			own[part] = wanted
	own_scale = clampf(BuildFlavor.finite_setting(config.get_value("graphics", "scale", 0.0), 0.0), 0.0, MOST)
	fit = clampf(BuildFlavor.finite_setting(config.get_value("graphics", "fit", 1.0), 1.0), 0.5, MOST)
	revision += 1


static func save_own(config: ConfigFile) -> void:
	for part in PARTS:
		keep(config, KEPT + part, own.get(part, ""), "")
	keep(config, "scale", own_scale, 0.0)
	keep(config, "fit", fit, 1.0)


## Only what is not as ever stands in the settings.
static func keep(config: ConfigFile, key: String, now: Variant, ever: Variant) -> void:
	if now != ever:
		config.set_value("graphics", key, now)
	elif config.has_section_key("graphics", key):
		config.erase_section_key("graphics", key)


# --- The engine's own settings -----------------------------------------------------

## The size of the picture is set once for a level and a window. (Changing it every half second hung an Intel driver after a
## few dozen times.)
static func render_scale(window_lines: int) -> float:
	if own_scale > 0.0:
		return own_scale
	var lines := roundi(float(value("lines")) * fit)
	return 1.0 if lines <= 0 or window_lines <= lines else maxf(float(lines) / window_lines, AT_LEAST)


static func configure_view(view: Viewport, edges: String) -> void:
	var forward := forward_plus()
	var lines := (view as Window).size.y if view is Window else int(view.get_visible_rect().size.y)
	var share := render_scale(lines)
	view.scaling_3d_scale = share
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if forward and share < 1.0 and value("sharp") else Viewport.SCALING_3D_MODE_BILINEAR
	view.use_taa = forward and value("over_time") and (edges != "smaa" or deep())
	# OpenGL has neither of these two.
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	if forward and not view.use_taa:
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if value("over_time") else Viewport.SCREEN_SPACE_AA_FXAA
	view.msaa_3d = value("msaa")
	view.mesh_lod_threshold = value("simpler")
	view.use_debanding = value("no_bands")


## Room for the shadows. Slots for lamps, bulbs and tubes: the mill's every
## light casts shadows (so none shines through a wall), some forty in the wing
## alone: the default 85 slots ran out and lights lost half their shadow,
## leaving half a room black. The nearest lights still get the big slots.
static func configure_shadows(view: Viewport) -> void:
	view.positional_shadow_atlas_16_bits = not value("lamp_fine")
	view.positional_shadow_atlas_size = value("lamp_atlas")
	view.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	view.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	view.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64
	view.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64
	RenderingServer.directional_shadow_atlas_set_size(value("sun_atlas"), not value("sun_fine"))
	RenderingServer.directional_soft_shadow_filter_set_quality(value("softness"))
	RenderingServer.positional_soft_shadow_filter_set_quality(value("softness"))


static func sun_mode() -> DirectionalLight3D.ShadowMode:
	match value("sun_splits"):
		4:
			return DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		2:
			return DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	return DirectionalLight3D.SHADOW_ORTHOGONAL


## How finely the air, the shade in corners, the light thrown back and the reflections are worked out.
static func configure_effects(view: Viewport) -> void:
	view.anisotropic_filtering_level = value("anisotropy")
	RenderingServer.environment_glow_set_use_bicubic_upscale(value("fine_glow"))
	if not forward_plus():
		return
	var cells: int = value("air_cells")
	RenderingServer.environment_set_volumetric_fog_volume_size(cells, cells)
	var half: bool = value("corner_half")
	var target: float = value("corner_target")
	RenderingServer.environment_set_ssao_quality(value("corner_quality"), half, target, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(value("corner_quality"), half, target, 4, 50.0, 300.0)
	RenderingServer.environment_set_ssr_half_size(value("mirror_half"))
	RenderingServer.environment_set_sdfgi_ray_count(value("bounce_rays"))
	RenderingServer.environment_set_sdfgi_frames_to_update_light(value("bounce_frames"))
	RenderingServer.gi_set_use_half_resolution(value("bounce_half"))
	RenderingServer.sub_surface_scattering_set_quality(value("skin"))
	RenderingServer.camera_attributes_set_dof_blur_quality(value("blur_quality"), value("blur_quality") == RenderingServer.DOF_BLUR_QUALITY_HIGH)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(
		RenderingServer.DOF_BOKEH_CIRCLE if value("blur_quality") == RenderingServer.DOF_BLUR_QUALITY_HIGH else RenderingServer.DOF_BOKEH_HEXAGON)
	var flat: bool = value("fine_decals")
	RenderingServer.decals_set_filter(RenderingServer.DECAL_FILTER_LINEAR_MIPMAPS_ANISOTROPIC if flat else RenderingServer.DECAL_FILTER_LINEAR_MIPMAPS)
	RenderingServer.light_projectors_set_filter(RenderingServer.LIGHT_PROJECTOR_FILTER_LINEAR_MIPMAPS_ANISOTROPIC if flat else RenderingServer.LIGHT_PROJECTOR_FILTER_LINEAR_MIPMAPS)


## The same in the scene's own environment (the town's, the house's, the mill's).
static func configure_environment(env: Environment, bounce := true) -> void:
	var all := deep()
	env.volumetric_fog_enabled = all
	env.fog_enabled = not all
	env.sdfgi_enabled = all and bounce
	env.sdfgi_cascades = value("bounce_cascades")
	env.ssr_enabled = all
	env.ssr_max_steps = value("mirror_steps")
	env.ssil_enabled = all
	env.ssao_enabled = value("corners")
	env.glow_enabled = value("glow")
