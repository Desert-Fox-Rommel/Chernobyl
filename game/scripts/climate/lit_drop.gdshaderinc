// What falling water shows of a lamp (rain_drops, rain_sheets, rain_splashes, eave_drips).
//
// A drop is a small lens: most of the light goes on ahead through it. So at night rain glitters between
// the eye and a street lamp, is a grey haze beside one, and hardly shows with the lamp at one's back.
// By day `glitter` is 0 and every drop throws the light every way alike (precipitation.gd).
uniform float in_light = 1.0;
uniform float glitter = 0.0;

vec3 through_drop(vec3 lamp, vec3 to_eye, vec3 to_lamp) {
	float ahead = max(-dot(to_eye, to_lamp), 0.0);
	return lamp * (in_light * mix(1.0, 0.55 + 2.8 * ahead * ahead * ahead, glitter));
}
