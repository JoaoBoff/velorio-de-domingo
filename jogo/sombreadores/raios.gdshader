shader_type canvas_item;
#include "res://sombreadores/raios.gdshaderinc"

void fragment() {
	COLOR = vec4(1.0, 0.843, 0.416, resplendor(UV, TIME));
}
