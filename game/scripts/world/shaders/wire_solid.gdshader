// Power, phone and service lines in Forward+, which gathers its picture over several frames: solid, and never thinner
// than two thirds of a dot of it. Far off a line was a row of beads, there in one frame and gone in the next.
// (Compatibility has wire.gdshader: wider still, and the thinner the paler.)
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D jacket : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D finish : hint_default_white, filter_linear_mipmap, repeat_enable;      // occlusion, roughness, metal
uniform float radius = 0.013;
global uniform float climate_wet;              // the rain (scripts/climate/climate.gd)

void vertex() {
	float depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float pixel = 2.0 * max(depth, 0.0) / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	if (PROJECTION_MATRIX[3][3] == 0.0) {
		VERTEX += NORMAL * max(pixel * 0.35 - radius, 0.0);
	}
}

void fragment() {
	vec3 orm = texture(finish, UV).rgb;
	ALBEDO = texture(jacket, UV).rgb;
	NORMAL_MAP = texture(relief, UV).rgb;
	AO = orm.r;
	ROUGHNESS = mix(orm.g, min(orm.g, 0.4), climate_wet);
	METALLIC = orm.b;
}
