shader_type spatial;
render_mode cull_disabled;
// A flag on a staff (wind_things.gd). As it was modelled it hangs in its folds; the more it
// blows the more of it stands out, and the waves run down it to the end that beats.
// UV2 is the flat piece: 0..1 from the staff outwards, 0..1 down along the staff.

#include "wind_cloth.gdshaderinc"

uniform vec3 tip;                                 // its upper corner at the staff
uniform vec3 staff;                               // the way up the staff, one metre long
uniform vec3 wind_way = vec3(1.0, 0.0, 0.0);      // the way it blows, as the flag sees it
uniform float stands = 0.0;                       // 0 it hangs .. 1 it stands straight out
uniform float beat = 0.0;                         // how far the waves have run

const vec2 SIZE = vec2(1.45, 0.80);

vec3 flying(vec2 f, vec3 along, vec3 out_of) {
	float x = f.x * SIZE.x;
	float deep = (0.025 + 0.115 * f.x) * mix(1.5, 0.75, stands) * smoothstep(0.0, 0.12, f.x);
	float a = x * 5.6 - beat + f.y * 1.1;
	float b = x * 10.5 - beat * 1.72 - f.y * 2.3;
	vec3 p = tip - staff * (f.y * SIZE.y) + along * x * mix(0.90, 0.975, stands);
	p += out_of * deep * (sin(a) + 0.33 * sin(b));
	p.y -= f.x * f.x * (0.10 + 0.10 * f.y) * (1.25 - stands);                               // its own weight, most at the far corner
	return p;
}

void vertex() {
	open_sky = COLOR.r;
	float drop = mix(1.32, 0.10, smoothstep(0.10, 0.85, stands));                           // radians below the level
	vec3 along = normalize(wind_way * cos(drop) - vec3(0.0, 1.0, 0.0) * sin(drop));
	vec3 out_of = normalize(cross(staff, along));
	vec3 p = flying(UV2, along, out_of);
	vec3 u = flying(UV2 + vec2(0.012, 0.0), along, out_of) - p;
	vec3 v = flying(UV2 + vec2(0.0, 0.02), along, out_of) - p;
	vec3 n = normalize(cross(v, u));
	float flies = smoothstep(0.06, 0.34, stands);
	n *= dot(n, NORMAL) < 0.0 && flies < 0.5 ? -1.0 : 1.0;
	float sway = 0.02 * (1.0 - flies) * UV2.x;
	VERTEX = mix(VERTEX + wind_way * sway * (1.0 + sin(TIME * 1.4)), p, flies);
	NORMAL = normalize(mix(NORMAL, n, flies));
	open_sky = mix(COLOR.r, 1.0, flies);
}

void fragment() {
	ALBEDO = cloth(UV);
	ROUGHNESS = mix(0.90, 0.6, soaked);
	SPECULAR = mix(0.15, 0.35, soaked);
	BACKLIGHT = ALBEDO * through;
}
