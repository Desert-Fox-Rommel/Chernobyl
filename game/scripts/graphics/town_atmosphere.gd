class_name TownAtmosphere
extends RefCounted
## Derive the street fill and the horizon from the same interpolated look.
## Both the clock and a camera crossing a threshold can change in one frame.
## Always work from the preset, never from the previous frame's environment.


static func mist(p: LightingPreset) -> float:
	return smoothstep(0.01, 0.07, p.outdoor_distance_fog_density)


static func darkness(p: LightingPreset) -> float:
	return 1.0 - smoothstep(0.24, 0.60, p.sky_horizon_color.g)


static func horizon(p: LightingPreset) -> Color:
	var c := p.outdoor_distance_fog_color
	var gain := lerpf(1.0, 0.92, mist(p))
	return Color(c.r * gain, c.g * gain, c.b * gain)


## The light in the shade that has one colour and comes from everywhere: all of it by day, at night the little
## that is left of it in the darkest corners (the rest is the sky's: shade(), graphics/night_look.gd).
static func fill(p: LightingPreset) -> Color:
	var c := p.ambient_color.lerp(p.sky_horizon_color, 0.14 * (1.0 - darkness(p)))
	return c.lerp(NightLook.current().shadow_fill_color, NightLook.turned(p)) if p.night > 0.0 else c


static func energy(p: LightingPreset, bounced := GraphicsQuality.deep()) -> float:
	# Keep a little more skylight in the pools between sodium lamps.
	var e := p.outdoor_ambient_energy * lerpf(0.79, 0.95, darkness(p)) * NightLook.lift(p) * NightLook.shade_gain(p, bounced)
	return lerpf(e, NightLook.current().shadow_fill / (1.0 - NightLook.FROM_SKY), NightLook.turned(p)) if p.night > 0.0 else e


## What the whole sky throws on something that floats in it: rain, smoke, breath. Linear.
static func skylight(p: LightingPreset) -> Color:
	var flat := fill(p).srgb_to_linear() * energy(p)
	return flat.lerp(NightLook.current().from_sky(p), NightLook.turned(p)) if p.night > 0.0 else flat


static func distance_fog(env: Environment, p: LightingPreset, inside: float) -> void:
	var bank := mist(p)
	var density := p.outdoor_distance_fog_density * lerpf(1.0, 0.88, bank)
	env.fog_density = lerpf(density, p.distance_fog_density, inside)
	env.fog_light_color = horizon(p).lerp(p.distance_fog_color, inside)
	# Let the fog settle below the sills. Do not carry the height term in
	# through a doorway. Forward+ uses the existing fog volumes instead.
	env.fog_height = 0.78
	env.fog_height_density = 0.016 * bank * (1.0 - inside)
	# On GL, toggling sun scatter on the way out compiles another version of
	# every visible material. The sky shader already draws the solar aureole.
	var scatter := 0.14 * p.sky_sun_disc * (1.0 - inside)
	env.fog_sun_scatter = scatter if GraphicsQuality.forward_plus() else 0.0


## The light in the shade. By day one flat colour; at night most of it is the sky's own, brighter on what faces up.
static func shade(env: Environment, p: LightingPreset) -> void:
	env.ambient_light_color = fill(p)
	env.ambient_light_energy = energy(p)
	var share := NightLook.sky_share(p)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if share > 0.0 else Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = share


## Behind the walls the sky is only what the windows let in. `inside` 0..1: how far the eye is in there. The bounced
## light from High on sees the walls and does this by itself.
static func shade_indoors(env: Environment, p: LightingPreset, inside: float) -> void:
	var look := NightLook.current()
	var share := NightLook.sky_share(p) * (1.0 - inside)
	var weight := inside * p.night
	env.ambient_light_color = fill(p).lerp(look.room_fill_color, weight)
	env.ambient_light_energy = lerpf(energy(p) * (1.0 - NightLook.sky_share(p)), look.room_fill, weight) / (1.0 - share)
	env.ambient_light_sky_contribution = share


static func light(env: Environment, p: LightingPreset) -> void:
	shade(env, p)
	distance_fog(env, p, 0.0)
	# Direct light still scatters through the bank. Reduce the uniform
	# emission in denser air so lamps and windows can model its depth.
	var bank := mist(p)
	env.volumetric_fog_emission = p.outdoor_volumetric_fog_emission * (1.0 - 0.18 * bank)
	env.volumetric_fog_anisotropy = clampf(
		p.volumetric_fog_anisotropy + 0.085 * p.sky_sun_disc - 0.05 * bank, -0.8, 0.8
	)
