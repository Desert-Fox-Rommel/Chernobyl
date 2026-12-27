// Where somebody has trodden or driven (snow_tracks.gd): sixteen sheets of the ground round the camera.

uniform sampler2DArray tracks : filter_linear_mipmap, repeat_disable;
uniform vec4 sheets[16];               // the place of each (x, z in sheets), and 1 if there is anything on it

const float SHEET = 10.24;

// How deep, 0..1. `lod`: 0 for 2 cm, one more for each doubling.
float trodden(vec2 p, float lod) {
	vec2 t = p / SHEET;
	vec2 cell = floor(t);
	int k = int(mod(cell.x, 4.0) + 4.0 * mod(cell.y, 4.0));
	vec4 s = sheets[k];
	if (s.z < 0.5 || abs(s.x - cell.x) + abs(s.y - cell.y) > 0.5) {
		return 0.0;
	}
	return textureLod(tracks, vec3(t - cell, float(k)), lod).r;
}
