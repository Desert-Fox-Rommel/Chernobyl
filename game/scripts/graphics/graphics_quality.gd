class_name GraphicsQuality
extends RefCounted

const LEVELS := ["low", "medium", "high", "ultra"]

## A piece of the town for Forward+ can be put together under another renderer (tools/night_views.gd).
static var stand_in := ""


static func method() -> String:
	return stand_in if stand_in else RenderingServer.get_current_rendering_method()


static func forward_plus() -> bool:
	return method() == "forward_plus"


static func compatibility() -> bool:
	return method() == "gl_compatibility"


## Distance, resolution and texture filtering are available on every renderer.
static func detailed(level: String) -> bool:
	return level in ["high", "ultra"]


## Lighting features such as volumetrics and SDFGI require Forward+.
static func advanced(level: String) -> bool:
	return detailed(level) and forward_plus()


## Set a stable scale once per selection. Repeated dynamic resizing hangs
## older Intel drivers. The street has a larger fill cost than the house.
static func render_scale(level: String, town: bool) -> float:
	if detailed(level):
		return 1.0
	if level == "medium":
		return 0.72 if town else 0.86
	return 0.58 if town else 0.77


static func configure_view(view: Viewport, level: String, edges: String, town: bool) -> void:
	var full := detailed(level)
	var forward := forward_plus()
	var upscale := forward and not full
	view.scaling_3d_scale = render_scale(level, town)
	view.scaling_3d_mode = (
		Viewport.SCALING_3D_MODE_FSR if upscale else Viewport.SCALING_3D_MODE_BILINEAR
	)
	# Forward+ accumulates thin wires and twigs over time. Lower settings
	# can choose faster edge filtering. GL lacks both TAA and SMAA.
	view.use_taa = forward and (full or edges != "smaa")
	var aa := Viewport.SCREEN_SPACE_AA_DISABLED
	var samples := Viewport.MSAA_DISABLED
	if forward:
		if not view.use_taa:
			aa = Viewport.SCREEN_SPACE_AA_SMAA
		if full:
			samples = Viewport.MSAA_4X if level == "ultra" else Viewport.MSAA_2X
	elif level == "ultra":
		samples = Viewport.MSAA_2X
	view.screen_space_aa = aa
	view.msaa_3d = samples


## Room for the shadows. Slots for lamps, bulbs and tubes: the mill's every
## light casts shadows (so none shines through a wall), some forty in the wing
## alone: the default 85 slots ran out and lights lost half their shadow,
## leaving half a room black. The nearest lights still get the big slots.
static func configure_shadows(view: Viewport, level: String) -> void:
	var full := detailed(level)
	view.positional_shadow_atlas_size = 4096 if full else 2048
	view.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	view.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	view.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64
	view.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64
	var atlas := 8192 if advanced(level) and level == "ultra" else (4096 if full else 2048)
	RenderingServer.directional_shadow_atlas_set_size(atlas, true)


## How finely the fog, the contact shade and the light thrown back are worked out.
static func configure_effects(view: Viewport, level: String) -> void:
	var filtering := Viewport.ANISOTROPY_8X if level == "medium" else Viewport.ANISOTROPY_4X
	view.anisotropic_filtering_level = Viewport.ANISOTROPY_16X if detailed(level) else filtering
	if not forward_plus():
		return
	if advanced(level):
		var fog_size := 128 if level == "ultra" else 96
		var half_size := level != "ultra"
		RenderingServer.environment_set_volumetric_fog_volume_size(fog_size, fog_size)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, half_size, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH, half_size, 0.5, 4, 50.0, 300.0)
	else:
		RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)
