shader_type spatial;
// The two ropes of a flagpole (wind_things.gd): held at both ends, they belly out and slap the pole.
// UV2.x is how far up the rope a corner is, UV2.y which of the two it belongs to.

uniform vec3 paint : source_color = vec3(0.42, 0.39, 0.33);
uniform vec4 first = vec4(0.0);                   // how far the first rope is out: x, z of its belly, x, z of its second wave
uniform vec4 second = vec4(0.0);

void vertex() {
	vec4 q = mix(first, second, step(0.5, UV2.y));
	float a = sin(UV2.x * PI);
	float b = sin(UV2.x * TAU);
	VERTEX.xz += q.xy * a + q.zw * b;
}

void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
