shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Coluna de luz que sobe da carta lendária quando ela é revelada na mesa.
uniform float forca = 1.0;
uniform vec3 cor : source_color = vec3(1.0, 0.70, 0.22);
varying float alto;
varying float volta;

void vertex() {
	alto = VERTEX.y;
	volta = atan(VERTEX.z, VERTEX.x);
}

void fragment() {
	float raios = 0.55 + 0.45 * sin(volta * 9.0 + TIME * 1.7) * sin(volta * 4.0 - TIME * 1.1);
	float sobe = pow(clamp(1.0 - alto / 1.25, 0.0, 1.0), 1.7);
	ALBEDO = cor;
	ALPHA = raios * sobe * forca * 0.6;
}
