// Cloth in the open air (wind_things.gd): one picture for all of it, light that comes
// through it from behind, and rain that makes it dark.

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 dye = vec3(0.84);                    // late in the year: nothing is that white any more
uniform float soaked = 0.0;
uniform float through = 0.30;                     // how much of the light behind it shows
uniform vec4 foot = vec4(0.0);                    // of the tree it hangs in: where that stands, and 1
uniform vec3 hook = vec3(0.0);                    // the place on the bough

varying float open_sky;

vec3 cloth(vec2 at) {
	vec3 colour = texture(picture, at).rgb * dye * mix(0.42, 1.0, open_sky);
	return colour * mix(1.0, 0.52, soaked);
}

// The bough goes with the wind (bark.gdshader), and what is tied to it goes along.
vec3 with_its_bough(mat4 model, float t) {
	return foot.w > 0.5 ? inverse(mat3(model)) * tree_wind(hook - foot.xyz, foot.xyz, t, 1.0) : vec3(0.0);
}
