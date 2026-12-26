shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Lâmpada com o halo em volta, sempre virada para a câmera.
varying float viva;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	viva = 0.86 + 0.14 * sin(TIME * 1.3 + MODEL_MATRIX[3].x * 5.0 + MODEL_MATRIX[3].z * 3.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float halo = pow(max(0.0, 1.0 - r), 2.6) * 0.42;
	float bulbo = 1.0 - smoothstep(0.15, 0.20, r);
	ALBEDO = (vec3(1.0, 0.55, 0.20) * halo + vec3(1.0, 0.86, 0.60) * bulbo) * viva;
}
