// The lamps, lit windows and headlights of the street as its wet shows them: each one a long, broken streak
// towards the eye. The engine works a lamp out for as far as it lights the ground, some twenty metres; a wet
// road shows it from ten times as far. This is the same highlight (GGX, water) for those that are further off.
// graphics/wet_glints.gd says which they are.

const int GLINTS = 16;
uniform int glint_count = 0;
uniform vec4 glint_at[GLINTS];          // where, and how wide it is (metres)
uniform vec4 glint_light[GLINTS];       // its light (linear), and how far the engine already has it shine here

vec3 wet_glints(vec3 place, vec3 up, vec3 eye, float rough) {
	float smooth_as = rough * rough;
	float nv = max(dot(up, eye), 0.02);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < glint_count; i++) {
		vec3 to = glint_at[i].xyz - place;
		float square = dot(to, to);
		float metres = sqrt(square);
		vec3 l = to / metres;
		float nl = dot(up, l);
		if (nl <= 0.0) {
			continue;
		}
		vec3 h = normalize(l + eye);
		float nh = dot(up, h);
		float a = min(smooth_as + 0.5 * glint_at[i].w / metres, 1.0);
		float a2 = a * a;
		float d = (nh * a2 - nh) * nh + 1.0;
		float blob = a2 / (PI * d * d) * 0.5 / mix(2.0 * nl * nv, nl + nv, a);
		float glancing = pow(1.0 - max(dot(l, h), 0.0), 5.0);
		float q = min(metres / max(glint_light[i].w, 0.01), 1.0);
		float has = 1.0 - q * q * q * q;
		sum += glint_light[i].rgb * (blob * mix(0.02, 1.0, glancing) * nl / max(square, 1.0) * (1.0 - has * has));
	}
	return sum;
}
