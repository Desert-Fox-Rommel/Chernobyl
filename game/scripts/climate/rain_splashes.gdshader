// Where the drops land: rings that spread on road and pavement, and the crown
// a drop throws up (precipitation.gd). Every instance lands somewhere new each time
// round, on whatever is topmost there: road, car, roof, step.
// INSTANCE_CUSTOM: three random numbers and a rank, as in rain_drops.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, ambient_light_disabled;

#include "res://scripts/climate/climate.gdshaderinc"
#include "res://scripts/climate/lit_drop.gdshaderinc"

uniform vec3 eye;
uniform float reach = 18.0;            // width of the square round the camera
uniform vec3 sky_light = vec3(0.4);

varying float age;
varying float ring;
varying float strength;
varying float dice;
varying flat vec2 to_eye;              // along the ground

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	ring = s.z < 0.55 ? 1.0 : 0.0;
	float life = ring > 0.5 ? 0.46 : 0.20;
	float t = TIME / life + s.y * 57.0;
	float turn = mod(floor(t), 4096.0);
	age = fract(t);
	dice = hash1(s.x * 71.0 + turn);
	vec2 p = vec2(hash1(s.x * 317.0 + turn * 1.37), hash1(s.y * 211.0 + turn * 2.11)) * reach;
	p = eye.xz + (fract((p - eye.xz) / reach + 0.5) - 0.5) * reach;
	vec2 top = surface_at(p);
	vec3 at = vec3(p.x, top.r, p.y);
	float away = distance(at, CAMERA_POSITION_WORLD);
	to_eye = normalize(CAMERA_POSITION_WORLD.xz - p + vec2(0.0001, 0.0));
	float pixel = 2.0 * away / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	vec3 world;
	if (ring > 0.5) {
		float r = mix(0.012, 0.075, sqrt(age)) * (0.6 + 0.8 * dice);
		world = at + vec3(VERTEX.x * r * 2.0, 0.012, VERTEX.y * r * 2.0);
		strength = step(0.5, top.g);
	} else {
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - at));
		float tall = 0.075 * (0.6 + 0.8 * dice);
		world = at + side * VERTEX.x * tall + vec3(0.0, (VERTEX.y + 0.5) * tall, 0.0);
		strength = mix(0.45, 1.0, top.g);
	}
	strength *= 1.0 - smoothstep(reach * 0.30, reach * 0.5, away);
	strength *= clamp(0.02 / max(pixel, 0.0001), 0.25, 1.0);
	if (s.w > climate_rain * 1.05 || top.r < -50.0 || top.r > CAMERA_POSITION_WORLD.y + 2.5) {
		world = vec3(0.0, -500.0, 0.0);
		strength = 0.0;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float dot_size = max(fwidth(r), 0.001);
	float a = 0.0;
	if (ring > 0.5) {
		// A swell as thin as a wire: it catches the light on the side that leans to the eye and on the one across
		// from that. Far off it is thinner than a dot of the picture, and fades instead of filling up.
		float facing = dot(vec2(q.x, -q.y) / max(r, 0.01), to_eye);
		a = (1.0 - smoothstep(0.0, max(dot_size * 1.2, 0.07), abs(r - 0.82))) * min(0.10 / dot_size, 1.0);
		a *= (0.18 + 0.82 * facing * facing) * (1.0 - age) * 0.85;
	} else {
		// five beads on their arcs
		q.y = 1.0 - UV.y;
		for (int i = 0; i < 5; i++) {
			float h = hash1(float(i) * 7.3 + dice * 40.0);
			vec2 v = vec2((float(i) - 2.0) * 0.42 + (h - 0.5) * 0.3, 2.6 + h * 1.4);
			vec2 bead = vec2(v.x * age, v.y * age - 3.6 * age * age);
			float d = length((q - bead) * vec2(1.0, 0.9));
			a += smoothstep(0.13, 0.05, d);
		}
		a = min(a, 1.0) * (1.0 - age * age);
	}
	ALBEDO = vec3(0.80, 0.84, 0.90);
	EMISSION = sky_light * 1.15;
	ALPHA = a * strength * 0.7;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += through_drop(LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? 0.12 : 0.5) / PI, VIEW, LIGHT);
}
