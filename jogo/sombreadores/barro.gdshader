shader_type spatial;
render_mode cull_disabled;
// Material fosco de tudo que é liso na cena: vela, pétalas, flores, placa.
#include "res://sombreadores/luz.gdshaderinc"
uniform vec3 cor : source_color = vec3(1.0);
uniform float aceso = 0.0;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// A luz que sobe do palco esquenta o que está virado para baixo.
	vec3 tom = cor * COLOR.rgb;
	ALBEDO = tom * mix(vec3(0.82, 0.66, 0.54), vec3(1.0), smoothstep(-0.9, 0.5, n.y));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	EMISSION = ALBEDO * aceso;
	facho = luz_do_facho(mundo);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * facho;
}
