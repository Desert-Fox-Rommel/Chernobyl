shader_type spatial;
// The coat of an animal: its picture, a soft edge of hair against the light,
// darker and flatter in the rain, a little snow on the back. Those that sleep
// breathe: the red of their vertex colours says where (projects/09-nature/pets.py).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float climate_wet;
global uniform float climate_snowing;
global uniform float climate_edge;   // the rim at night

uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float rough = 0.95;
uniform float fuzz = 0.10;
uniform float breath = 0.0;          // metres the flank rises
uniform float breaths = 0.27;        // a second
uniform float sky = 1.0;             // how much of the sky it sees: under a porch roof about half

varying float high;

void vertex() {
	if (breath > 0.0) {                  // in, out, and a rest
		float t = fract(TIME * breaths + MODEL_MATRIX[3].x * 0.37);
		VERTEX += NORMAL * COLOR.r * breath * (smoothstep(0.0, 0.36, t) - smoothstep(0.40, 0.80, t));
	}
	high = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y;
}

void fragment() {
	vec3 c = texture(coat, UV).rgb * tint;
	c = 0.018 + 0.982 * c;               // the blackest hair there is still sends a little back
	float wet = clamp(climate_wet, 0.0, 1.0);
	c *= mix(1.0, 0.66, wet);
	float white = smoothstep(0.75, 1.0, high) * climate_snowing * 0.45;
	ALBEDO = mix(c, vec3(0.75, 0.78, 0.82), white);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = mix(rough, 0.55, wet);
	SPECULAR = mix(0.07, 0.3, wet);
	AO = sky;
	RIM = (fuzz * (1.0 - wet * 0.7) + climate_edge) * mix(0.4, 1.0, sky);
	RIM_TINT = 0.75;
}
