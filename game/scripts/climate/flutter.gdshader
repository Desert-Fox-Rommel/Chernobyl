shader_type spatial;
render_mode cull_disabled;
// Cloth with a loose end: the skirt of the sheet ghost, the tails of a ribbon (wind_things.gd).
// Colour: red how much sky a corner sees, green which part it is, blue how loose it is there.

#include "wind_cloth.gdshaderinc"

uniform float reach = 0.10;                       // metres the loose end gives way to a light wind
uniform float quick = 1.0;

void vertex() {
	open_sky = COLOR.r;
	float loose = COLOR.b;
	float part = COLOR.g * 6.2832;
	float blow = climate_wind.z;
	float where = dot(MODEL_MATRIX[3].xyz, vec3(1.7, 0.0, 2.3));
	vec3 way = inverse(mat3(MODEL_MATRIX)) * vec3(climate_wind.x, 0.0, climate_wind.y);
	float far = reach * loose * loose * min(blow, 3.4) * (0.55 + 0.45 * climate_wind.w + 0.35 * sin(TIME * (1.7 + 0.8 * blow) * quick + where + part));
	float a = loose * 8.0 - TIME * (3.0 + 2.6 * blow) * quick + part * 2.0 + where;
	float ripple = reach * 0.34 * loose * (0.15 + min(blow, 3.0) * 0.45);
	VERTEX += way * far + NORMAL * ripple * sin(a);
	VERTEX.y += far * far * 0.9;                                                            // what goes sideways comes up
	VERTEX += with_its_bough(MODEL_MATRIX, TIME);
}

void fragment() {
	ALBEDO = cloth(UV);
	ROUGHNESS = mix(0.94, 0.6, soaked);
	SPECULAR = mix(0.12, 0.35, soaked);
	BACKLIGHT = ALBEDO * through;
}
