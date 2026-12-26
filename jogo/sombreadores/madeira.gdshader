shader_type spatial;
render_mode cull_disabled;
// Madeira encerada da mesa e dos banquinhos. O veio corre por UV.y.
#include "res://sombreadores/luz.gdshaderinc"
uniform vec3 escura : source_color = vec3(0.20, 0.09, 0.06);
uniform vec3 clara : source_color = vec3(0.52, 0.27, 0.15);
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = mix(escura, clara, 0.2 + 0.8 * veios(UV));
	ROUGHNESS = 0.38;
	SPECULAR = 0.5;
	facho = luz_do_facho(mundo);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * facho;
	// Brilho largo de cera.
	float b = pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), 34.0);
	SPECULAR_LIGHT += b * 0.30 * ATTENUATION * LIGHT_COLOR / PI * facho;
}
