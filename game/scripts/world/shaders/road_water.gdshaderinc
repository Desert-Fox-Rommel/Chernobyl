// The grain in the asphalt and the grazing reflection must agree on
// where the rain collected. Return the film depth and a wider stain.
vec2 road_water(sampler2D water_map, vec2 ground, bool detailed_pass) {
	// Preserve the shallow wheel tracks along both main streets.
	// Crossfade the samples at the junction. Blending the coordinates
	// themselves would pull the water into lines on the far west road.
	vec2 scale = vec2(1.0 / 5.4, 1.0 / 7.7);
	vec2 phase = vec2(0.35, 0.07);
	float east = texture(water_map, ground.yx * scale + phase).r;
	float south = texture(water_map, ground * scale + phase).r;
	float film = mix(east, south, smoothstep(18.0, 23.0, ground.y));
	float patches = 0.0;
	if (detailed_pass) {
		vec2 wash = vec2(ground.x - ground.y, ground.x + ground.y) * 0.053;
		patches = texture(water_map, wash).r;
		film = film * 0.76 + 0.36 * patches;
	}
	return vec2(film, patches);
}

// The puddles the town has by day as photos and cards (standing_water.gd): how deep the water stands here, as
// road_water() counts it. `within` is the corner of the map and its size in metres.
float road_pool(sampler2D pools, vec4 within, vec2 ground) {
	return 0.62 * texture(pools, (ground - within.xy) / within.zw).r;
}

vec3 road_dice(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// The rings the drops leave in standing water, as a tilt of its surface (x, z). In every square one drop
// at a time, somewhere else each time round; three sizes of square, so that no pattern shows.
vec2 road_rings(vec2 ground, float t, float rain) {
	vec2 tilt = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		vec2 p = ground * (2.6 + f * 1.5) + vec2(f * 17.3, f * 9.1);
		vec2 square = floor(p);
		vec3 dice = road_dice(square + f * 31.0);
		float turn = t * (1.1 + 0.55 * dice.z) + dice.x * 7.0;
		float round_no = floor(turn);
		float age = turn - round_no;
		vec3 roll = road_dice(square + mod(round_no, 997.0) * 1.37 + f * 5.0);
		vec2 from = fract(p) - (0.32 + 0.36 * roll.xy);
		float r = length(from) + 0.0001;
		float front = 0.30 * sqrt(age);
		float near = (r - front) * 26.0;
		float wave = cos(near * 2.4) * exp(-near * near) * (1.0 - age) * (1.0 - age);
		tilt += from / r * wave * step(roll.z, rain) * (1.0 - 0.2 * f);
	}
	return tilt;
}
