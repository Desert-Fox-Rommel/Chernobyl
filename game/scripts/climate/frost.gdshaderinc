// Rime on a cold still night (climate.gd). Needs `heights` and `heights_rect`
// (sky_heights.gd) declared before it.

global uniform float climate_frost;    // how thick it is, 0..1
global uniform vec4 climate_sun;       // xy: metres towards the sun (x, z) for each metre up; z: how much of the rime it has taken where it shines

const vec3 RIME = vec3(0.68, 0.74, 0.82);

// 1 where a house has kept the morning sun off, 0 where it has been shining.
float unthawed(vec3 p) {
	if (climate_sun.z <= 0.0) {
		return 1.0;
	}
	float shade = 0.0;
	float up = 0.5;
	for (int i = 0; i < 8; i++) {
		vec2 uv = (p.xz + climate_sun.xy * up - heights_rect.xy) * heights_rect.zw;
		shade = max(shade, smoothstep(0.0, 0.7, textureLod(heights, uv, 0.0).r - p.y - up));
		up *= 1.42;
	}
	return mix(1.0, shade, climate_sun.z);
}
