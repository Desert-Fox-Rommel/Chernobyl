// A curtain or a blind with somebody's lamp behind it. By day it looks as house_fronts.gd made it.
shader_type spatial;
render_mode cull_disabled;

#include "res://scripts/life/window_life.gdshaderinc"

uniform sampler2D cloth : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rough = 0.95;
uniform float shine = 0.2;
uniform vec3 thin : source_color = vec3(0.35, 0.30, 0.24);
uniform float lets_through = 1.0;

void fragment() {
	vec3 dye = texture(cloth, UV).rgb * COLOR.rgb;
	ALBEDO = dye;
	ROUGHNESS = rough;
	SPECULAR = shine;
	BACKLIGHT = thin;
	EMISSION = glow(dye) * lets_through;
}
