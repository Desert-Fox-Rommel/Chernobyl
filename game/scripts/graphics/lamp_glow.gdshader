shader_type spatial;
// The cone of a street lamp in wet air, for the qualities that have no air of their own (lamp_air.gd).
//
// What reaches the eye along a line of sight is what the drops on it throw on: the lamp's light there, which
// falls off with the square of the distance. Spaced by the angle seen from the lamp instead of by metres that
// square cancels out, and eight steps are enough for a smooth cone. The line ends at the street.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 light = vec3(0.0);        // the lamp, linear
uniform float thick = 0.0135;          // the air, per metre
uniform float cone = 0.28;             // cosine of the angle from its middle to its edge
uniform float edge = 1.15;
uniform float reach = 17.5;
uniform float size = 15.0;             // of the card, in metres
uniform float street = 6.5;            // how far below the lamp the light ends

varying vec3 to_lamp;                  // from the eye, in the axes of the world
varying vec3 along;

void vertex() {
	to_lamp = MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD;
	vec3 ahead = normalize(to_lamp + vec3(0.0, 0.0, 0.001));
	vec3 side = normalize(cross(abs(ahead.y) > 0.995 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), ahead));
	along = to_lamp + (side * VERTEX.x + cross(ahead, side) * VERTEX.y) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(along + CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float rim = length(UV - 0.5) * 2.0;
	if (rim > 1.0) {
		discard;
	}
	vec3 d = normalize(along);
	float nearest = dot(to_lamp, d);
	float h = sqrt(max(dot(to_lamp, to_lamp) - nearest * nearest, 0.016));
	float last = nearest + reach;
	if (d.y < -0.0005) {
		last = min(last, (to_lamp.y - street) / d.y);
	}
	float a = atan((max(nearest - reach, 0.0) - nearest) / h);
	float b = atan((last - nearest) / h);
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		float t = nearest + h * tan(mix(a, b, (float(i) + 0.5) / 8.0));
		vec3 p = d * t - to_lamp;
		float off = length(p);
		float shut = clamp((1.0 + p.y / off) / (1.0 - cone), 0.0, 1.0);
		float q = off / reach;
		// drops throw most of it on ahead: brighter with the lamp in one's eyes
		float on = 0.55 + 0.75 * max(dot(p, -d) / off, 0.0);
		sum += (1.0 - pow(shut, edge)) * max(1.0 - q * q, 0.0) * on * exp(-thick * t);
	}
	float fade = 1.0 - rim * rim;
	ALBEDO = light * (thick * max(b - a, 0.0) / (h * 8.0 * 4.0) * sum * fade * fade);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = pow(ALBEDO * 0.4, vec3(1.0 / 2.2));           // light is taken for a colour there, and added behind the film
#endif
}
