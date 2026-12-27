// Net curtains with somebody's lamp behind them: one sees through, and the net itself shines a little.
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque;

#include "res://scripts/life/window_life.gdshaderinc"

uniform sampler2D cloth : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 dye = texture(cloth, UV).rgb * COLOR.rgb;
	ALBEDO = dye;
	ALPHA = 0.62;
	ROUGHNESS = 0.9;
	SPECULAR = 0.5;
	BACKLIGHT = vec3(0.13, 0.13, 0.12);
	EMISSION = glow(dye) * 0.55;
}
