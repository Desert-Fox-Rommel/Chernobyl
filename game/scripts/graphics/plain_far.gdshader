// What stands far off on the lower graphics levels (plain_far.gd): the colours are in the corners, as one sees them (sRGB),
// and the alpha says how rough it is there.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_schlick_ggx;

global uniform float climate_wet;

uniform vec4 rooms[16];              // number 14: its lamps, as they burn now; UV.x of a pane is its lamp, from 1, UV.y the curtain

varying vec3 shine;

void vertex() {
	int lamp = int(UV.x + 0.5);
	shine = lamp > 0 && lamp <= 16 ? rooms[lamp - 1].rgb * mix(0.10, 0.42, UV.y) : vec3(0.0);      // through cloth: CLOTH in window_spill.gd
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
	}
	ALBEDO = c * mix(1.0, 0.86, climate_wet);
	ROUGHNESS = COLOR.a * mix(1.0, 0.72, climate_wet);
	SPECULAR = 0.5;
	EMISSION = OUTPUT_IS_SRGB ? pow(shine, vec3(1.0 / 2.2)) : shine;
}
