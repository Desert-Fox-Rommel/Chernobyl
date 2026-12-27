shader_type fog;
// The mist that hangs in the light of a street lamp (lamp_air.gd): thicker than the air of the street, uneven,
// and drifting through the cone, so that one sees the cone.

uniform sampler3D noise_tex : repeat_enable;
uniform float density = 0.034;
uniform vec3 drift = vec3(0.05, -0.02, 0.03);

void fog() {
	float within = smoothstep(0.0, -1.7, SDF);
	float n = texture(noise_tex, WORLD_POSITION * vec3(0.11, 0.17, 0.11) + drift * TIME).r;
	DENSITY = density * within * mix(0.45, 1.6, smoothstep(0.32, 0.70, n));
	ALBEDO = vec3(0.86, 0.88, 0.91);
}
