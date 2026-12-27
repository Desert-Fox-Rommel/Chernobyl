// Rime on a pane of glass: how much of it is white at a place, 0..1.

float _rime_dice(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float _rime_blot(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(_rime_dice(i), _rime_dice(i + vec2(1.0, 0.0)), f.x), mix(_rime_dice(i + vec2(0.0, 1.0)), _rime_dice(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Ice flowers: needles that shoot out from many seeds until they meet. 0..1, about 0.6 on the whole.
float _rime_flowers(vec2 p) {
	vec2 cell = floor(p);
	vec2 to = vec2(0.0);
	float near = 9.0;
	float whose = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 d = c + vec2(_rime_dice(c), _rime_dice(c + 71.3)) - p;
			float far = dot(d, d);
			if (far < near) {
				near = far;
				to = d;
				whose = _rime_dice(c + 13.9);
			}
		}
	}
	float r = sqrt(near);
	vec2 way = to / max(r, 0.001);
	way += vec2(-way.y, way.x) * r * (whose - 0.5) * 1.6;                   // each has its own bend
	float coarse = mix(0.5, _rime_blot(way * 4.4 + whose * 40.0 + r * 2.1), smoothstep(0.02, 0.12, r));
	float fine = mix(0.5, _rime_blot(way * 14.0 + whose * 90.0 + r * 6.0), smoothstep(0.08, 0.30, r));
	return clamp(0.27 + 0.40 * coarse + 0.42 * fine - 0.18 * r, 0.0, 1.0);
}

// A door's window from the side, the others along their slope.
vec2 _rime_place(vec3 at, vec3 n) {
	return abs(n.z) > 0.72 ? at.xy : vec2(at.z, (at.y - at.x * sign(n.x)) * 0.72);
}

// How much of it the heater of the car has left. `heat`: 1 the windscreen is clear, 2 all of
// them; `sill`: foot and top of the windscreen. It blows up from two slots in the dash.
float left_by_heater(vec3 at, vec3 n, float heat, vec2 sill) {
	if (heat <= 0.0) {
		return 1.0;
	}
	vec2 p = _rime_place(at, n);
	float ragged = (_rime_blot(p * 14.0) - 0.5) * 0.16 + (_rime_blot(p * 47.0) - 0.5) * 0.07;
	if (n.x > 0.35) {
		float vents = min(abs(at.z - 0.34), abs(at.z + 0.34)) * 0.9;
		return smoothstep(0.0, 0.14, (at.y - sill.x) / (sill.y - sill.x) + vents + ragged + 0.18 - heat * 1.55);
	}
	return smoothstep(0.0, 0.25, 1.15 - (heat - 1.0) * 1.4 + ragged * 2.0 - (at.y - sill.x) * 0.4);
}

// `at` on the car in metres, `n` the way the pane faces, `cold` how hard it has frozen, `seed` of this car.
float rime_on_glass(vec3 at, vec3 n, float cold, float seed) {
	if (cold < 0.01) {
		return 0.0;
	}
	vec2 p = _rime_place(at, n) + fract(seed) * 7.0;
	float soft = clamp((fwidth(p.x) + fwidth(p.y)) * 55.0, 0.0, 1.0);      // from afar only the mean of it
	float flower = 0.6;
	if (soft < 0.99) {
		vec2 bent = p + 0.03 * vec2(_rime_blot(p * 23.0), _rime_blot(p * 23.0 + 5.2));
		float dust = _rime_blot(p * 210.0) * 0.6 + _rime_blot(p * 430.0) * 0.4;
		flower = _rime_flowers(bent * 9.0) * 0.40 + _rime_flowers(bent * 21.0 + 3.7) * 0.42 + dust * 0.22;
		flower = mix(0.6 + (flower - 0.6) * 1.35, 0.6, soft);
	}
	float slow = _rime_blot(p * 3.1 + 9.0);
	float lies = clamp(0.50 + 0.95 * n.y, 0.30, 1.0);                       // a pane that looks up at the sky freezes first
	float much = cold * lies * 1.75 - 0.22 + (slow - 0.5) * 0.40;
	return smoothstep(0.0, 1.0, clamp(much + (flower - 0.6) * 1.1, 0.0, 1.0)) * mix(0.70, 1.0, flower);
}
