// The smoke over the chimneys (hearths.gd): one draw call for all of them.
// Every puff goes up from its flue again and again; where it is after so many
// seconds comes from the way the air has gone since (`gone`), so that a gust
// bends the plume from the chimney on, and the old smoke keeps its course.
// INSTANCE_CUSTOM: x which puff of its chimney 0..1, y chance, z how wide the flue is, w which chimney.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, ambient_light_disabled;

global uniform vec4 climate_wind;

const float LIFE = 11.0;               // seconds; as in hearths.gd
const float EVERY = 0.5;               // seconds between two readings of the air's way
const int READINGS = 24;

uniform vec2 gone[24];                 // metres the air has gone (x, z) since `since` + n * EVERY seconds ago
uniform float since = 0.0;
uniform float fires[8];                // how well each burns, 0..1
uniform vec3 sky_light = vec3(0.5);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying float strength;
varying vec4 cut;                      // where in the noise, and how much of it

float chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

vec2 way(float t) {
	float f = (t - since) / EVERY;
	if (f < 0.0) {
		return gone[0] * (t / max(since, 0.001));
	}
	int i = min(int(f), READINGS - 2);
	return mix(gone[i], gone[i + 1], min(f - float(i), 1.0));
}

vec3 place(float t, float flue, vec2 lot) {
	float blow = climate_wind.z;
	// hot and quick at first, then only as warm as it still is; a wind presses it down
	float up = (2.4 * (1.0 - exp(-t * 0.8)) + 0.62 * t) * mix(1.0, 1.7, smoothstep(1.0, 3.0, flue)) / (1.0 + 0.30 * max(blow - 0.6, 0.0));
	vec2 along = way(t) * (1.0 - exp(-t * 1.6));
	float stray = 0.10 + 0.10 * t * (0.7 + 0.35 * blow);
	return vec3(along.x + lot.x * stray, up + (lot.x + lot.y) * 0.4 * stray, along.y + lot.y * stray);
}

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float turn = TIME / LIFE + s.x;
	float age = fract(turn);
	float nth = floor(turn);
	float t = age * LIFE;
	vec2 lot = vec2(chance(s.y * 91.7 + nth * 7.31), chance(s.y * 37.3 + nth * 3.17)) * 2.0 - 1.0;
	float fire = fires[int(s.w + 0.5)];
	vec3 p = MODEL_MATRIX[3].xyz + place(t, s.z, lot);
	vec3 v = place(t + 0.12, s.z, lot) - place(max(t - 0.12, 0.0), s.z, lot);
	float pace = length(v) / 0.24;
	float size = s.z * (0.20 + 0.17 * t + 0.06 * t * lot.x * lot.y);
	float half_long = size + pace * LIFE / 40.0 * 0.62;            // no gaps between one puff and the next
	vec3 axis = normalize(v + vec3(0.0, 0.0001, 0.0));
	vec3 sight = normalize(CAMERA_POSITION_WORLD - p);
	vec3 side = cross(axis, sight);
	float flat_on = length(side);
	side = flat_on > 0.05 ? side / flat_on : INV_VIEW_MATRIX[0].xyz;
	half_long = mix(size, half_long, smoothstep(0.05, 0.4, flat_on));
	vec3 world = p + side * VERTEX.x * 2.0 * size + cross(sight, side) * VERTEX.y * 2.0 * half_long;
	strength = fire * smoothstep(0.0, 0.03, age) * pow(1.0 - age, 1.5) * (0.62 + 0.38 * chance(nth * 5.1 + s.y * 17.0)) / (1.0 + 0.10 * t * max(climate_wind.z - 0.8, 0.0));
	cut = vec4(chance(s.y * 11.0 + nth) + TIME * 0.008, chance(s.y * 23.0 + nth), 0.16 + 0.10 * size, 0.0);
	cut.w = cut.z * half_long / size;
	if (fire < 0.01) {
		world = vec3(0.0, -500.0, 0.0);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float n = texture(noise_tex, cut.xy + q * cut.zw).r;
	float thick = smoothstep(0.0, 0.85, 1.0 - length(q) - (0.62 - n) * 1.15);
	ALBEDO = vec3(0.80, 0.82, 0.86);
	EMISSION = sky_light;
	ALPHA = thick * smoothstep(1.0, 0.72, length(q)) * strength * 0.62;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? 0.30 : 0.5) / PI;
}
