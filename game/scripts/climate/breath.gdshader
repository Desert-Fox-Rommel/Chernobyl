// Breath in the cold (Things.breath, a CPUParticles3D): every puff turns to the camera, grows, thins out
// and frays. A cloud so thin takes light from all sides, so a street lamp behind it lights it as well
// as one before it; the light of the sky comes from climate.gd.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, ambient_light_disabled;

uniform vec3 sky_light = vec3(0.3);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec2 cut;
varying float age;

void vertex() {
	float turn = INSTANCE_CUSTOM.x;
	float size = length(MODEL_MATRIX[0].xyz);
	mat4 there = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	there = there * mat4(vec4(cos(turn), -sin(turn), 0.0, 0.0), vec4(sin(turn), cos(turn), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * there * mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	age = INSTANCE_CUSTOM.y;
	cut = fract(sin(vec2(turn * 12.9898, turn * 78.233)) * 43758.5453);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float out_there = length(q);
	float n = texture(noise_tex, cut + q * 0.17).r;
	float thick = smoothstep(0.0, 0.9, 1.0 - out_there - (0.60 - n) * (0.9 + 0.9 * age));
	ALBEDO = vec3(0.84, 0.87, 0.91);
	EMISSION = sky_light * COLOR.rgb;
	ALPHA = thick * smoothstep(1.0, 0.72, out_there) * COLOR.a;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? 0.30 : 0.55) / PI;
}
