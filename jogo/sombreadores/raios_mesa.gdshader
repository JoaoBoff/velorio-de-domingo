shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// O mesmo resplendor, deitado na toalha em volta da carta.
#include "res://sombreadores/raios.gdshaderinc"

void fragment() {
	ALBEDO = vec3(1.0, 0.68, 0.144);
	ALPHA = resplendor(UV, TIME) * 1.6;
}
