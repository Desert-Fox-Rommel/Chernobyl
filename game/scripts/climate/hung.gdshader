shader_type spatial;
// The hard things that hang in the wind: tubes, wood, rope, rubber (wind_things.gd).

#include "wind_cloth.gdshaderinc"

uniform float rough = 0.85;
uniform float metal = 0.0;

void vertex() {
	open_sky = COLOR.r;
	VERTEX += with_its_bough(MODEL_MATRIX, TIME);
}

void fragment() {
	ALBEDO = cloth(UV);
	ROUGHNESS = rough * mix(1.0, 0.55, soaked);
	METALLIC = metal;
	SPECULAR = mix(0.3, 0.5, max(soaked, metal));
}
