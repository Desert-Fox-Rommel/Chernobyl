// Shared by the car and tree shaders (scripts/world/car_tree_detail.gd).

// Greyscale coverage (R) sampled three ways and blended by the
// surface normal, so patterns follow the surface without UV seams or stretch.
float tri_mask(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 1e-4);
	return texture(tex, p.zy * scale).r * w.x
		+ texture(tex, p.xz * scale).r * w.y
		+ texture(tex, p.xy * scale).r * w.z;
}

// The water photograph is mostly dark. Redistribute it around the middle
// of the wear thresholds. The same exposure drives the sills and trunks.
float weathering(sampler2D rain, vec3 p, vec3 n, float scale) {
	return smoothstep(0.0, 0.44, tri_mask(rain, p, n, scale));
}

// Project the shipped glass normal onto the dominant face. Mip filtering
// flattens the drops at a distance, taking their specular coverage with them.
vec4 rain_beads(sampler2D drops, vec3 p, vec3 n, float scale) {
	vec3 a = abs(n);
	vec2 uv = a.x > a.z ? p.zy : p.xy;
	uv = (a.y > 0.6) ? p.xz : uv * vec2(1.0, 0.45);
	vec2 t = (texture(drops, uv * scale).rg * 2.0 - 1.0) * 2.8;
	float mask = smoothstep(0.04, 0.37, length(t));
	vec3 tilt = a.x > a.z ? vec3(0.0, t.y, t.x) : vec3(t, 0.0);
	if (a.y > 0.6) {
		tilt = vec3(t.x, 0.0, t.y);
	}
	return vec4(tilt - dot(tilt, n) * n, mask);
}

// The weather's wind (scripts/climate/climate.gd): xy the way it blows (x, z),
// z its strength (1 = the light air of a still day), w the gust, 0..1.
global uniform vec4 climate_wind;

// Wind in the bare trees: the whole crown leans and recovers with the gusts,
// and every limb moves on its own phase, more the further out it reaches. In
// a real wind the crown stays bent and the twigs thrash.
// rel is the point's offset from the tree's foot, base the foot (world space).
vec3 tree_wind(vec3 rel, vec3 base, float t, float strength) {
	float ph = dot(base.xz, vec2(0.173, 0.291));
	float h = max(rel.y - 1.0, 0.0);
	float r = length(rel.xz);
	vec2 dir = climate_wind.xy;
	float hard = max(climate_wind.z - 1.0, 0.0);
	strength *= min(climate_wind.z, 1.0) + hard * 0.55;
	float gust = 0.6 + 0.4 * sin(t * 0.31 + ph) * sin(t * 0.17 + ph * 2.3);
	float lean = h * h * 0.0032;
	float sway = sin(t * 0.9 + ph) * 0.55 + sin(t * 1.9 + ph * 1.3) * 0.25;
	vec3 off = vec3(dir.x, 0.0, dir.y) * lean * (gust + sway * gust * 0.6);
	float bp = ph + rel.x * 0.9 + rel.z * 0.7 + rel.y * 0.3;
	float limb = (r * r * 0.003 + r * 0.004) * smoothstep(0.8, 3.0, rel.y);
	off += vec3(sin(t * 2.1 + bp), sin(t * 2.7 + bp * 1.3) * 0.5, cos(t * 1.8 + bp * 0.8)) * limb * gust;
	off += vec3(dir.x, 0.0, dir.y) * lean * hard * (0.35 + 0.5 * climate_wind.w);
	off += vec3(sin(t * 6.3 + bp * 2.0), sin(t * 7.1 + bp * 1.7) * 0.6, cos(t * 5.7 + bp * 2.3)) * limb * 0.30 * hard * (0.3 + climate_wind.w);
	return off * strength;
}

// How much thicker (m) a limb is drawn than it is. One thinner than a dot of the picture is lost against the sky, and the
// sprays at its end hang in the air; on a trunk a third of a dot does not show. eye is the point as the camera sees it.
// Nothing for a shadow map: its projection is flat, or its picture says it is one dot high.
float limb_swell(vec3 eye, mat4 projection, vec2 viewport) {
	if (projection[3][3] != 0.0 || viewport.y < 64.0) {
		return 0.0;
	}
	return min(0.75 * max(-eye.z, 0.0) / (viewport.y * abs(projection[1][1])), 0.08);
}

// The same three-way blend for a colour texture.
vec4 tri_rgba(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 1e-4);
	return texture(tex, p.zy * scale) * w.x + texture(tex, p.xz * scale) * w.y + texture(tex, p.xy * scale) * w.z;
}
