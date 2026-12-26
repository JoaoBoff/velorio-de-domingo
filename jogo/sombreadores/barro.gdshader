shader_type spatial;
render_mode cull_disabled;
// Material fosco de tudo que é liso na cena: bonecos, muro, banquinhos, vasos.
#include "res://sombreadores/sol.gdshaderinc"
uniform vec3 cor : source_color = vec3(1.0);
uniform float apagado = 0.0;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// A luz que sobe do piso vermelho esquenta o que está virado para baixo.
	ALBEDO = cor * mix(vec3(0.80, 0.62, 0.56), vec3(1.0), smoothstep(-0.9, 0.5, n.y)) * (1.0 - 0.45 * apagado);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	sol = sol_nas_folhas(mundo, TIME);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * sol;
}
