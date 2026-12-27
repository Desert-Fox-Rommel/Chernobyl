// The room behind the curtains, drawn on a card just behind them: every point of the card looks for what a
// ray through it would meet in there, so the far wall moves behind the window as one walks past. It is dark,
// or lit by its lamp; whoever is in there stands between the lamp and the window.
shader_type spatial;
render_mode specular_disabled;

#include "res://scripts/life/window_life.gdshaderinc"

const float DEEP = 3.3;

// The far wall: paper with a stripe in it, a door or a wardrobe, a picture. x across, y above the floor.
vec3 far_wall(vec2 p, float room, vec3 paper) {
	vec3 c = paper * (0.90 + 0.10 * step(0.5, fract(p.x * 5.2)));
	float where = mix(-1.05, 1.05, chance(room * 3.1 + 0.7));
	vec2 door = p - vec2(where, 1.0);
	float wood = slab(door, vec2(0.46, 1.02), 0.01);
	vec3 brown = mix(vec3(0.13, 0.075, 0.04), vec3(0.46, 0.42, 0.34), step(0.55, chance(room * 7.7)));
	c = mix(c, brown * (abs(slab(door, vec2(0.30, 0.82), 0.01)) < 0.02 ? 0.55 : 1.0), step(wood, 0.0));
	float beside = where + (where > 0.0 ? -1.15 : 1.15);
	float frame = slab(p - vec2(beside, 1.62), vec2(0.24, 0.19), 0.005);
	c = mix(c, vec3(0.10, 0.06, 0.03), step(frame, 0.0));
	c = mix(c, mix(vec3(0.34, 0.36, 0.30), vec3(0.20, 0.24, 0.30), smoothstep(-0.10, 0.10, p.y - 1.62)), step(frame, -0.035));
	return c;
}

vec3 inside(vec2 at) {
	vec4 light = lamp[nth];
	float room = aside[nth].y;
	float foot = -aside[nth].w;
	vec3 from = vec3(at, 0.0);
	vec3 way = normalize(from - eye);
	way += vec3(lessThan(abs(way), vec3(0.0005))) * 0.0005;
	vec3 low = vec3(-1.5 - 0.7 * chance(room), foot, -DEEP);
	vec3 high = vec3(1.5 + 0.7 * chance(room + 0.5), foot + 2.5, 0.0);
	vec3 far = (mix(low, high, step(vec3(0.0), way)) - from) / way;
	float reach = min(min(far.x, far.y), way.z < 0.0 ? far.z : 1000.0);
	vec3 hit = from + way * reach;
	vec3 paper = mix(vec3(0.62, 0.52, 0.36), vec3(0.42, 0.50, 0.44), chance(room * 5.3));
	paper = mix(paper, vec3(0.66, 0.44, 0.38), step(0.7, chance(room * 9.1)));
	vec3 facing;
	vec3 paint;
	if (reach == far.z) {
		facing = vec3(0.0, 0.0, 1.0);
		paint = far_wall(vec2(hit.x, hit.y - foot), room, paper);
	} else if (reach == far.y) {
		facing = vec3(0.0, -sign(way.y), 0.0);
		paint = way.y > 0.0 ? vec3(0.72, 0.68, 0.60) : vec3(0.20, 0.12, 0.07) * (0.8 + 0.4 * step(0.5, fract(hit.z * 3.0)));
	} else {
		facing = vec3(-sign(way.x), 0.0, 0.0);
		paint = paper * (0.90 + 0.10 * step(0.5, fract(hit.z * 5.2)));
	}
	vec3 bulb = vec3(light.a, pane[nth].w, -FAR_LAMP);
	vec3 to = bulb - hit;
	float gap = dot(to, to);
	float falls = (0.28 + 0.72 * max(dot(facing, to) / sqrt(gap), 0.0)) * 2.4 / (0.7 + gap);
	vec3 seen = paint * light.rgb * falls;
	// the shade of the lamp
	float along = dot(bulb - from, way);
	vec2 miss = (from + way * along - bulb).xy;
	if (along > 0.0 && along < reach) {
		seen = mix(seen, light.rgb * 2.2, smoothstep(0.012, -0.012, slab(miss, vec2(0.13 - 0.25 * miss.y, 0.09), 0.02)));
	}
	vec4 w = somebody[nth];
	if (w.w > 0.01) {
		float up_to = -w.y / way.z;
		if (up_to > 0.0 && up_to < reach) {
			vec2 q = (from + way * up_to).xy - vec2(w.x, foot);
			float d = outline(q);
			vec3 them = light.rgb * mix(vec3(0.020, 0.017, 0.015), vec3(0.13, 0.10, 0.07), smoothstep(-0.018, 0.0, d));     // the lamp on their edge
			seen = mix(seen, them, (1.0 - smoothstep(-0.008, 0.008, d)) * w.w);
		}
	}
	return seen;
}

void fragment() {
	ALBEDO = vec3(0.045, 0.043, 0.040);
	ROUGHNESS = 1.0;
	EMISSION = dot(lamp[nth].rgb, vec3(1.0)) > 0.002 ? inside(spot.xy) : vec3(0.0);
}
