shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Reuse the authored UVs for the grain. The second, metre-scale exposure
// spans adjacent meshes, including the raised lips of the five tar repairs.
#include "res://scripts/world/shaders/road_water.gdshaderinc"
#include "res://scripts/world/shaders/wet_glints.gdshaderinc"

uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D response : filter_linear_mipmap, repeat_enable;
uniform sampler2D water : filter_linear_mipmap, repeat_enable;
uniform sampler2D pools : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 pools_within = vec4(0.0, 0.0, 1.0, 1.0);
uniform float pools_up = 0.0;           // how far the water has risen there, for the pictures of it
uniform float moisture = 0.85;
uniform float gain = 1.0;
uniform float frequency = 1.0;
uniform float retention = 1.0;
uniform bool detailed = true;

// The wet street at night (res://presets/night_look.tres). By day these keep the day's own values (wet_paving.gd).
uniform float soaked = 0.0;             // it has rained for a while: nothing is dry, only less wet
uniform float darkens = 0.50;           // how much of its colour the wet stone loses
uniform float film_rough = 0.34;        // the film between the stones
uniform float still_rough = 0.16;       // standing water
uniform vec2 banks = vec2(0.29, 0.56);  // the depth at which a puddle begins, and where it is one
uniform float ring_strength = 1.0;
uniform float ring_reach = 17.0;

global uniform float climate_rain;

varying vec3 position_ws;
varying float facing_up;

void vertex() {
	position_ws = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing_up = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec2 uv = UV * frequency;
	vec3 stone = texture(aggregate, uv).rgb;
	vec2 dry = texture(response, uv).rg;
	vec2 ground = position_ws.xz;
	vec2 rain = road_water(water, ground, detailed);
	float film = rain.x;
	if (detailed) {
		stone *= mix(1.09, 0.71, smoothstep(0.12, 0.49, rain.y));
	}
	float flat_ground = smoothstep(0.56, 0.98, facing_up);
	float depth = film * retention * flat_ground;
	float held = moisture;
	if (pools_up > 0.0) {
		float pool = pools_up * road_pool(pools, pools_within, ground);
		depth += pool;
		held = max(held, smoothstep(0.08, 0.30, pool));                 // a puddle is wet on the driest day
	}
	float damp = max(smoothstep(0.05, 0.53, depth), soaked) * held;
	// The stones that stick out keep their heads above water at the edge of a puddle.
	float standing = smoothstep(banks.x, banks.y, depth + 0.05 * (1.0 - dry.r)) * held;
	// Wet pores darken first, then a water film bridges the grains.
	// A soft roughness floor keeps highlights stable at grazing angles.
	ALBEDO = stone * COLOR.rgb * gain * (1.0 - darkens * damp);
	vec3 grain = texture(relief, uv).rgb;
	float rise = 0.94 * (1.0 - 0.94 * standing) * (1.0 - 0.45 * soaked * damp);
	NORMAL_MAP = grain;
	NORMAL_MAP_DEPTH = rise;
	// Where a car has pressed the stones flat the film is smoother than beside it: a reflection is
	// pulled long there and breaks up here.
	float worn = dry.g - 0.29 * damp;
	float wet_rough = film_rough * (0.72 + 0.85 * dry.g) * (1.18 - 0.62 * smoothstep(0.10, 0.52, film));
	// Water lies level, over a pothole too.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, standing * pools_up));
	float still = still_rough;
	float finest = max(length(dFdx(ground)), length(dFdy(ground)));       // out here: in the branch the next pixel may have none
	if (climate_rain * ring_strength > 0.01 && standing > 0.02) {
		// Rings close by; further off they are finer than a pixel and only make the water rougher.
		float away = length(VERTEX);
		float seen = (1.0 - smoothstep(ring_reach * 0.55, ring_reach, away)) * (1.0 - smoothstep(0.012, 0.045, finest));
		vec2 tilt = vec2(0.0);
		if (seen > 0.01) {
			tilt = road_rings(ground, TIME, climate_rain) * 0.30 * ring_strength * seen * standing;
		}
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz);
		still += 0.07 * climate_rain * min(ring_strength, 1.0) * (1.0 - seen);
	}
	ROUGHNESS = mix(mix(worn, clamp(wet_rough, 0.05, 1.0), soaked * damp), still, standing);
	// Water turns less light back at right angles than stone does, and nearly all of it at a glancing one.
	SPECULAR = mix(0.30, mix(0.43, 0.36, soaked), damp);
	AO = dry.r;
	AO_LIGHT_AFFECT = 0.35;
	// Not for the bounced light, which looks at the street through a camera without perspective.
	if (glint_count > 0 && soaked * damp > 0.01 && PROJECTION_MATRIX[3][3] == 0.0) {
		vec2 lean = (grain.xy * 2.0 - 1.0) * rise;
		vec3 up = normalize(TANGENT * lean.x + BINORMAL * lean.y + NORMAL);
		vec3 lit = wet_glints(position_ws, (INV_VIEW_MATRIX * vec4(up, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, ROUGHNESS);
		EMISSION = min(lit, vec3(8.0)) * (soaked * damp);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		EMISSION = pow(EMISSION, vec3(1.0 / 2.2));         // light is taken for a colour there
#endif
	}
}
