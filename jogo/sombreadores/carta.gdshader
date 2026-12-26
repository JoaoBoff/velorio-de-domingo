shader_type spatial;
// Um lado de uma carta. tipo 0: verso, 1: papel com o texto da textura, 2: papel com riscos.
#include "res://sombreadores/sol.gdshaderinc"
uniform int tipo = 0;
uniform vec3 cor : source_color = vec3(0.86, 0.20, 0.12);
uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 recorte = vec4(0.0, 0.0, 1.0, 1.0);
uniform float brilho = 0.0;
uniform float apagado = 0.0;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = cor;
	if (tipo == 0) {
		// Margarida no meio, moldura de papel em volta.
		vec2 p = (UV - 0.5) * vec2(1.0, 1.4);
		float a = atan(p.y, p.x), r = length(p);
		float flor = 0.24 * (0.62 + 0.38 * abs(cos(a * 4.0)));
		float aa = fwidth(r) + 0.004;
		c = mix(vec3(0.95), c, smoothstep(flor - aa, flor + aa, r));
		c = mix(vec3(0.95, 0.58, 0.05), c, smoothstep(0.075 - aa, 0.075 + aa, r));
		vec2 m = abs(p) - vec2(0.43, 0.63);
		c = mix(c, vec3(0.95), smoothstep(-aa, aa, max(m.x, m.y)));
	} else if (tipo == 1) {
		c = texture(face, recorte.xy + UV * recorte.zw).rgb;
	} else {
		float linha = step(abs(fract(UV.y * 8.0) - 0.5), 0.2) * step(0.12, UV.x) * step(UV.x, UV.y > 0.4 ? 0.6 : 0.86);
		c = mix(vec3(0.93), vec3(0.12), linha * step(0.12, UV.y) * step(UV.y, 0.5));
	}
	ALBEDO = c * (1.0 - 0.5 * apagado);
	EMISSION = vec3(1.0, 0.72, 0.18) * c * brilho;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	sol = mix(1.0, sol_nas_folhas(mundo, TIME), tipo == 1 ? 0.35 : 1.0);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * sol;
}
