shader_type spatial;
render_mode cull_disabled;
// Material fosco de tudo que é liso na cena: bonecos, vela, pétalas.
#include "res://sombreadores/luz.gdshaderinc"
uniform vec3 cor : source_color = vec3(1.0);
uniform float apagado = 0.0;
uniform float contraluz = 0.0;
uniform float aceso = 0.0;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// A luz que sobe do palco esquenta o que está virado para baixo.
	ALBEDO = cor * mix(vec3(0.82, 0.66, 0.54), vec3(1.0), smoothstep(-0.9, 0.5, n.y)) * (1.0 - 0.45 * apagado);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	// Contraluz da plateia, que descola o boneco do fundo escuro.
	EMISSION = cor * vec3(0.42, 0.20, 0.26) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * contraluz + ALBEDO * aceso;
	facho = luz_do_facho(mundo);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * facho;
}
