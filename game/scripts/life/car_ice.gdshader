// The windows of a car that stands out in the night (life/car_looks.gd): plain
// tinted glass until it freezes, then rime in flowers, thickest on the windscreen,
// which looks up at the sky. In the player's car the heater takes it off again.
// `at` is the place on the car in metres: x ahead, y up, z to the right.
shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;

#include "res://scripts/life/rime.gdshaderinc"

global uniform float climate_frost;
global uniform float climate_snow;

uniform vec4 tint : source_color = vec4(0.05, 0.065, 0.06, 0.34);
uniform float heat = 0.0;                                // what the heater has done: 1 the windscreen is clear, 2 all of it
uniform vec2 sill = vec2(0.90, 1.30);                    // foot and top of the windscreen, metres up

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 n = normalize(facing);
	float icy = rime_on_glass(at, n, max(climate_frost, climate_snow * 0.8), dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.61)))
			* left_by_heater(at, n, heat, sill);
	ALBEDO = mix(tint.rgb, vec3(0.50, 0.55, 0.62), icy);
	ALPHA = mix(tint.a, 0.94, icy);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.06, 0.62, icy);
	SPECULAR = 0.6;
}
