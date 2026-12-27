// The windows behind which somebody lives (home_windows.gd): what the lamp of a room does to its curtain,
// whose shadow falls on it, and the room itself as far as one can see into it.
//
// Everything is measured in the frame of its window: across (to the right as seen from the street), up, and
// out of the wall; metres from the middle of the pane. CUSTOM0 says where in its window a point lies (x, y),
// which window that is (z), and how squarely the cloth hangs there (w): 0 the side of a fold, 1 its front.

uniform vec4 lamp[16];         // rgb its light; a: where it hangs, across
uniform vec4 somebody[16];     // across, how far behind the glass, 0 a man 1 a woman 2 a child, how much there
uniform vec4 bearing[16];      // 0 they face us .. 1 they go past; -1 or 1 which way; what the arm does; how far it is up
uniform vec4 pane[16];         // the middle of the window in the house's coordinates; w: how high the lamp hangs
uniform vec4 aside[16];        // x, z: which way is right; y: which room; w: how high the middle is above the floor
uniform float weave = 1.6;     // times the cloth's picture repeats in a metre

const float FAR_LAMP = 2.3;    // metres from the curtain to the lamp

varying flat int nth;
varying vec3 spot;
varying vec3 eye;

void vertex() {
	int n = int(CUSTOM0.z + 0.5);
	vec3 right = vec3(aside[n].x, 0.0, aside[n].z);
	vec3 outward = cross(right, vec3(0.0, 1.0, 0.0));
	vec3 from = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - pane[n].xyz;
	eye = vec3(dot(from, right), from.y, dot(from, outward));
	nth = n;
	spot = CUSTOM0.xyw;
	UV *= weave;
}

float chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float slab(vec2 p, vec2 reach, float round_by) {
	vec2 d = abs(p) - reach + round_by;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - round_by;
}

float egg(vec2 p, vec2 r) {
	return (length(p / r) - 1.0) * min(r.x, r.y);
}

float limb(vec2 p, vec2 a, vec2 b, float thick) {
	vec2 along = b - a;
	return length(p - a - along * clamp(dot(p - a, along) / dot(along, along), 0.0, 1.0)) - thick;
}

float melt(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}

// How far p lies outside of somebody who faces the window. Metres from between their feet; they are 1.75 tall.
float face_on(vec2 p, float woman, float child, float arm, float up) {
	vec2 m = vec2(abs(p.x), p.y);
	float broad = 0.182 - 0.030 * woman - 0.022 * child;
	vec2 h = (p - vec2(0.006, 1.50)) / (1.0 + 0.30 * child) + vec2(0.0, 1.50);
	float d = melt(egg(h - vec2(0.0, 1.648), vec2(0.081, 0.100)), egg(h - vec2(0.0, 1.578), vec2(0.061, 0.083)), 0.05);
	if (woman + child > 0.5) {
		d = melt(d, egg(h - vec2(0.0, 1.638), vec2(0.103, 0.122)), 0.03);
		d = melt(d, slab(h - vec2(0.0, 1.53), vec2(0.098, 0.115), 0.07), 0.05);
	}
	d = melt(d, limb(p, vec2(0.0, 1.56), vec2(0.0, 1.42), 0.057), 0.03);
	d = melt(d, limb(m, vec2(0.015, 1.470), vec2(broad, 1.385), 0.050), 0.07);
	d = melt(d, limb(m, vec2(broad - 0.045, 1.32), vec2(broad - 0.060, 1.02), 0.075), 0.06);
	d = melt(d, slab(p - vec2(0.0, 1.10), vec2(broad - 0.030, 0.28), 0.06), 0.05);
	d = melt(d, limb(m, vec2(broad - 0.075, 1.00), vec2(broad - 0.085, 0.10), 0.080), 0.06);
	// one arm hangs, the other holds the curtain (1) or something to the ear or the mouth (2)
	float hangs = melt(limb(m, vec2(broad + 0.006, 1.375), vec2(broad + 0.034, 1.10), 0.050), limb(m, vec2(broad + 0.034, 1.10), vec2(broad + 0.012, 0.84), 0.041), 0.03);
	d = melt(d, p.x < 0.0 ? hangs : max(hangs, 0.04 * step(0.05, up)), 0.035);
	if (up > 0.05) {
		vec2 shoulder = vec2(broad + 0.004, 1.370);
		vec2 elbow = shoulder + mix(vec2(0.030, -0.270), arm < 1.5 ? vec2(0.150, -0.200) : vec2(0.115, -0.235), up);
		vec2 hand = elbow + mix(vec2(-0.020, -0.250), arm < 1.5 ? vec2(0.035, 0.245) : vec2(-0.175, 0.200), up);
		d = melt(d, melt(limb(p, shoulder, elbow, 0.050), limb(p, elbow, hand, 0.040), 0.03), 0.035);
		d = min(d, egg(p - hand, vec2(0.044, 0.056)));
	}
	return d;
}

// The same of somebody who walks to the right; `stride` is where they are in it.
float in_profile(vec2 p, float woman, float child, float stride) {
	vec2 h = (p - vec2(0.03, 1.50)) / (1.0 + 0.30 * child) + vec2(0.0, 1.50);
	float d = melt(egg(h - vec2(-0.004, 1.655), vec2(0.098, 0.093)), egg(h - vec2(0.030, 1.578), vec2(0.062, 0.076)), 0.05);
	d = melt(d, limb(h, vec2(0.086, 1.635), vec2(0.107, 1.606), 0.010), 0.02);
	if (woman + child > 0.5) {
		d = melt(d, egg(h - vec2(-0.020, 1.655), vec2(0.112, 0.110)), 0.03);
		d = melt(d, limb(h, vec2(-0.065, 1.63), vec2(-0.080, 1.48), 0.050), 0.05);
	}
	d = melt(d, limb(p, vec2(0.008, 1.55), vec2(-0.016, 1.42), 0.062), 0.05);
	d = melt(d, limb(p, vec2(-0.012, 1.34), vec2(-0.012, 1.12), 0.118 - 0.010 * woman - 0.02 * child), 0.07);
	d = melt(d, limb(p, vec2(-0.006, 1.12), vec2(-0.020, 0.94), 0.108 - 0.02 * child), 0.07);
	float swing = 0.42 * sin(stride);
	for (int i = 0; i < 2; i++) {
		float a = i == 0 ? swing : -swing;
		vec2 elbow = vec2(-0.015, 1.365) + 0.275 * vec2(sin(a - 0.08), -cos(a - 0.08));
		vec2 hand = elbow + 0.255 * vec2(sin(a + 0.30), -cos(a + 0.30));
		d = melt(d, melt(limb(p, vec2(-0.015, 1.365), elbow, 0.050), limb(p, elbow, hand, 0.038), 0.03), 0.03);
		vec2 knee = vec2(-0.015, 0.93) + 0.43 * vec2(sin(-a * 0.9 + 0.08), -cos(-a * 0.9 + 0.08));
		d = melt(d, limb(p, vec2(-0.015, 0.93), knee, 0.078), 0.05);
		d = melt(d, limb(p, knee, knee + 0.43 * vec2(sin(-a * 0.9 - 0.12), -cos(-a * 0.9 - 0.12)), 0.055), 0.04);
	}
	return d;
}

float outline(vec2 p) {
	float kind = somebody[nth].z;
	vec4 b = bearing[nth];
	float child = step(1.5, kind);
	float woman = step(0.5, kind) - child;
	float tall = 1.0 - 0.05 * woman - 0.32 * child;
	p.x *= b.y;
	p /= tall;
	float d = b.x < 0.99 ? face_on(p, woman, child, b.z, b.w) : 0.0;
	if (b.x > 0.01) {
		d = mix(d, in_profile(p, woman, child, somebody[nth].x * 4.6 / tall), b.x);
	}
	return d * tall;
}

// Their shadow on the curtain at `at`: the nearer they are to the lamp, the larger and the softer.
float shadow(vec2 at) {
	vec4 w = somebody[nth];
	if (w.w < 0.01) {
		return 0.0;
	}
	vec2 bulb = vec2(lamp[nth].a, pane[nth].w);
	float share = 1.0 - w.y / FAR_LAMP;
	vec2 passes = bulb + (at - bulb) * share;
	float soft = 0.012 + 0.13 * w.y / (FAR_LAMP - w.y) * share;
	return (1.0 - smoothstep(-soft, soft, outline(passes - vec2(w.x, -aside[nth].w)))) * w.w;
}

// The light that comes through cloth of that colour. It has passed the dye once, not twice as what is
// thrown back has: it is the brighter of the two.
vec3 glow(vec3 dye) {
	if (eye.z < 0.0) {                       // from within the lamp itself is there to light it
		return vec3(0.0);
	}
	vec2 off = spot.xy - vec2(lamp[nth].a, pane[nth].w);
	float falls = FAR_LAMP * FAR_LAMP / (FAR_LAMP * FAR_LAMP + 1.6 * dot(off, off));
	return lamp[nth].rgb * pow(dye, vec3(0.62)) * falls * falls * mix(0.40, 1.0, spot.z) * (1.0 - 0.82 * shadow(spot.xy));
}
