// Snow lying on the town, and rime. One quad over the whole picture, drawn before the
// other see-through things: it reads how far away each point is, works out
// where that is and which way it faces, and lays snow on what looks up and
// has nothing above it. So roofs, cars, steps, fences and branches all take
// it, and porches and rooms stay bare, without a change to any of them.
// Lit like everything else: LIGHT_VERTEX puts the lights where the snow is.
// Rime is thinner: a grey bloom on grass, roofs, cars, fences and steps, none on
// the road, which keeps the warmth of the day, and none on whoever is alive.
shader_type spatial;
render_mode blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, specular_schlick_ggx;

global uniform float climate_snow;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform vec4 heights_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

#include "res://scripts/climate/frost.gdshaderinc"
#include "res://scripts/climate/tracks.gdshaderinc"

// people and small animals near the camera (snow_tracks.gd): where (x, z), how
// high up snow may stay on them, and how far round that goes. It lies on caps
// and shoulders, not on hands, laps, shoes or a cat. Less than nothing round: the
// cabin of a car, where it is dry under the roof.
uniform vec4 warm[16];
uniform int warm_count = 0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 view_at(vec2 uv, mat4 inverse_projection) {
	float d = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inverse_projection * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
#else
	vec4 v = inverse_projection * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	return v.xyz / v.w;
}

float dice(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec3 c = view_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	if (max(climate_snow, climate_frost) <= 0.001 || -c.z > 480.0 || -c.z < 0.0) {
		discard;
	}
	// the way the surface faces, from the nearer neighbour on each side
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 l = view_at(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 r = view_at(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 d = view_at(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 u = view_at(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 dx = abs(l.z - c.z) < abs(r.z - c.z) ? c - l : r - c;
	vec3 dy = abs(d.z - c.z) < abs(u.z - c.z) ? c - d : u - c;
	vec3 n = normalize(cross(dx, dy));
	n = dot(n, c) > 0.0 ? -n : n;
	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * n);
	vec3 p = (INV_VIEW_MATRIX * vec4(c, 1.0)).xyz;

	vec2 uv = (p.xz - heights_rect.xy) * heights_rect.zw;
	bool mapped = all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)));
	vec3 top = mapped ? textureLod(heights, uv, 0.0).rgb : vec3(p.y, 0.0, 1.0);
	float open_sky = smoothstep(-0.55, -0.25, p.y - top.r);
	float above = smoothstep(0.25, 0.6, p.y - top.r);                 // twigs, wires, people: only a dusting

	float big = textureLod(noise_tex, p.xz * 0.045, 0.0).r;
	float fine = textureLod(noise_tex, p.xz * 0.61 + 0.37, 0.0).r;
	float grain = big * 0.6 + fine * 0.4;
	float slope = smoothstep(0.42, 0.80, wn.y + (fine - 0.5) * 0.25);
	// tarmac holds its warmth: it whitens last
	float amount = climate_snow * mix(1.25, 1.02, top.g) - 0.18 * top.g * (1.0 - climate_snow);
	float cover = smoothstep(0.86 - amount * 0.92, 1.10 - amount * 0.92, grain * 0.6 + 0.42) * step(0.001, climate_snow);
	float away = length(c);
	float raised = p.y - top.r;
	float alive = 0.0;
	float dry = 1.0;
	if (raised > 0.012 && raised < 2.3 && away < 45.0) {
		float on = smoothstep(0.012, 0.035, raised);
		for (int i = 0; i < warm_count; i++) {
			vec2 off = p.xz - warm[i].xy;
			if (dot(off, off) < warm[i].w * warm[i].w) {
				float under = mix(1.0, smoothstep(warm[i].z - 0.08, warm[i].z + 0.08, p.y), on);
				cover *= under;
				if (warm[i].w < 0.0) {
					dry = min(dry, under);
				} else {
					above = max(above, on);
					alive = on;
				}
			}
		}
	}
	// a print: the snow in it is pressed thin, and gone from what is hard underneath
	float print = 0.0;
	vec2 edge = vec2(0.0);
	float pixel = away * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	if (away < 36.0 && above < 0.5) {
		float grain_wide = pixel / sqrt(max(abs(dot(n, c)) / away, 0.05));
		float lod = clamp(log2(grain_wide / 0.02), 0.0, 6.0);
		float reach = 0.02 * exp2(lod);
		float near = 1.0 - smoothstep(24.0, 36.0, away);
		print = trodden(p.xz, lod) * near;
		edge = vec2(trodden(p.xz + vec2(reach, 0.0), lod) - trodden(p.xz - vec2(reach, 0.0), lod),
			trodden(p.xz + vec2(0.0, reach), lod) - trodden(p.xz - vec2(0.0, reach), lod)) * near / (1.0 + lod);
	}
	cover *= slope * open_sky * mix(1.0, 0.45, above) * smoothstep(0.6, 1.4, away);
	cover *= 1.0 - print * mix(0.50, 0.97, top.g);

	// rime: on grass whichever way a blade stands, on anything else where it looks up
	float rime = 0.0;
	float speck = 0.5;
	float glint = 0.0;
	if (climate_frost > 0.001) {
		float lawn = (1.0 - top.g) * (1.0 - smoothstep(0.07, 0.18, raised));
		float lies = mix(smoothstep(0.22, 0.72, wn.y), 1.0, lawn);
		float cold = mix(top.b, 1.0, smoothstep(0.10, 0.35, raised));
		// crystals two or three pixels wide, however far away
		float level = log2(max(pixel * 2.4 / 0.003, 1.0));
		float size = 0.003 * exp2(floor(level));
		vec2 cell = p.xz + p.yy * vec2(0.71, 0.53);
		float a = dice(floor(cell / size));
		speck = mix(a, dice(floor(cell / size * 0.5)), fract(level));
		rime = climate_frost * cold * lies * open_sky * unthawed(p) * (1.0 - alive) * dry * smoothstep(0.6, 1.4, away);
		rime *= mix(0.55, 1.0, smoothstep(0.02, 0.30, grain)) * mix(0.62, 1.28, speck) * (1.0 - 0.95 * print);
		glint = step(0.990, a) * rime * (1.0 - smoothstep(4.0, 11.0, away));
	}
	float all = max(cover, rime * 0.55);
	if (all < 0.01) {
		discard;
	}
	float white = clamp(cover / all, 0.0, 1.0);                       // 1 it is snow, 0 it is rime
	vec2 bump = vec2(textureLod(noise_tex, p.xz * 0.61 + vec2(0.375, 0.37), 0.0).r, textureLod(noise_tex, p.xz * 0.61 + vec2(0.37, 0.375), 0.0).r) - fine;
	wn = normalize(wn + vec3(-bump.x, 0.0, -bump.y) * 2.2 * white + vec3(edge.x, 0.0, edge.y) * 1.9);
	wn = normalize(wn + vec3(speck - 0.5, 0.0, fract(speck * 7.31) - 0.5) * glint * 3.0);
	LIGHT_VERTEX = c + (VIEW_MATRIX * vec4(0.0, 0.03 + away * 0.004, 0.0, 0.0)).xyz;      // on top of the snow, clear of the ground's own shadow
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = mix(RIME, mix(vec3(0.62, 0.66, 0.72), vec3(0.86, 0.89, 0.93), smoothstep(0.2, 0.8, cover)), white) * (1.0 - 0.42 * print * white);
	ROUGHNESS = mix(mix(0.72, 0.24, min(glint * 4.0, 1.0)), 0.82, white);
	SPECULAR = mix(0.25, 0.7, min(glint * 4.0, 1.0));
	ALPHA = mix(all, max(all, 0.85), min(glint * 3.0, 1.0)) * 0.97;
}
