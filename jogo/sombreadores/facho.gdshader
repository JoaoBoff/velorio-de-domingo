shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// O cone de luz do holofote. Some nas bordas e perto do chão.
uniform float forca = 0.0;
varying float altura;

void vertex() {
	altura = VERTEX.y / 4.2;
}

void fragment() {
	float borda = pow(abs(dot(NORMAL, VIEW)), 1.6);
	ALBEDO = vec3(1.0, 0.82, 0.50) * borda * mix(0.10, 0.30, altura) * forca;
}
