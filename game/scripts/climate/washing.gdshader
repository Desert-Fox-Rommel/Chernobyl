shader_type spatial;
render_mode cull_disabled;
// A line full of washing, one mesh for all of it (wind_things.gd). Everything hangs from the
// line, which runs along x; the wind leans it over, runs down the cloth in waves and swings
// the sleeves and the legs. Whoever walks through pushes it aside.
//
// CUSTOM0: metres below the line, which piece it is (0..1), how easily it flies, how far along a sleeve or a leg.

#include "wind_cloth.gdshaderinc"

uniform float swing = 0.0;                        // radians out of the upright, towards +z
uniform float stiff = 0.0;                        // frozen
uniform vec4 body = vec4(0.0);                    // somebody in the way: along the line, across it, which way they push, how much

void vertex() {
	float down = CUSTOM0.x;
	float who = CUSTOM0.y * 6.2832;
	float easy = CUSTOM0.z;
	float part = COLOR.g * 6.2832;
	float soft = 1.0 - stiff;
	float blow = climate_wind.z;
	float line = VERTEX.y + down;
	open_sky = COLOR.r;

	float lean = swing * easy + 0.016 * (0.3 + blow) * sin(TIME * (1.9 + 0.8 * CUSTOM0.y) + who * 3.0);
	lean *= mix(1.0, 0.74 + 0.32 * down, soft);                                            // the hem goes further than the rest
	lean += soft * CUSTOM0.w * blow * 0.085 * sin(TIME * 2.6 + who + part * 2.0);

	float strong = soft * easy * (0.003 + 0.020 * clamp(blow - 0.5, 0.0, 2.6)) * smoothstep(0.02, 0.55, down);
	float a = down * 6.5 - TIME * (3.2 + 2.0 * blow) + VERTEX.x * 2.1 + who;
	float b = down * 12.0 - TIME * (5.1 + 2.6 * blow) - VERTEX.x * 4.7 + who * 2.0;
	float z = VERTEX.z + strong * (sin(a) + 0.45 * sin(b));
	vec3 n = NORMAL;
	n.y += n.z * strong * (6.5 * cos(a) + 5.4 * cos(b));
	n.x -= n.z * strong * (2.1 * cos(a) - 2.1 * cos(b));

	float s = sin(lean);
	float c = cos(lean);
	vec3 p = vec3(VERTEX.x, line - down * c + z * s, down * s + z * c);
	n = vec3(n.x, n.y * c + n.z * s, n.z * c - n.y * s);

	// somebody walks through: it goes before them, no further than it is long, and its hem comes up
	float off = p.x - body.x;
	float cover = body.w * smoothstep(0.62, 0.16, abs(off));
	if (cover > 0.001) {
		float want = body.y * body.z + 0.27;                                                // how far their front is beyond the line
		float is = p.z * body.z;
		float to = mix(is, max(is, want + 0.03 * sin(down * 9.0 + off * 6.0)), cover);
		to = min(to, down * 0.93);
		if (to > is) {
			p.z = to * body.z;
			p.y = line - sqrt(max(down * down - to * to, 0.0)) + (p.y - line + down * c) * 0.5;
			n.x += sign(off) * body.z * sign(n.z) * cover * 0.8 * smoothstep(0.05, 0.35, abs(off));
		}
	}
	VERTEX = p;
	NORMAL = normalize(n);
}

void fragment() {
	ALBEDO = cloth(UV);
	ROUGHNESS = mix(0.96, 0.62, soaked);
	SPECULAR = mix(0.12, 0.35, soaked);
	BACKLIGHT = ALBEDO * through;
}
