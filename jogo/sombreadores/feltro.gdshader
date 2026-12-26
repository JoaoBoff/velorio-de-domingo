shader_type spatial;
// Feltro da mesa, com pesponto na borda e uma margarida bordada no meio. UV são metros.
#include "res://sombreadores/luz.gdshaderinc"
uniform vec3 cor : source_color = vec3(0.10, 0.36, 0.34);
uniform vec2 mesa = vec2(1.35, 0.92);
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV;
	float fibra = ruido(p * 420.0) * 0.5 + ruido(p * vec2(90.0, 160.0)) * 0.3 + ruido(p * 7.0) * 0.2;
	vec3 c = cor * (0.82 + 0.34 * fibra);
	float r = length(p), a = atan(p.y, p.x), aa = fwidth(r) + 0.003;
	// Margarida tom sobre tom.
	float petala = 0.40 * (0.60 + 0.40 * sqrt(abs(cos(a * 5.0))));
	float flor = (1.0 - smoothstep(petala - aa, petala + aa, r)) * smoothstep(0.125 - aa, 0.125 + aa, r);
	c *= 1.0 + 0.20 * flor * (0.75 + 0.25 * sin(r * 260.0));
	// Pesponto.
	float e = (1.0 - length(p / mesa)) * min(mesa.x, mesa.y);
	float ponto = step(fract(atan(p.x / mesa.x, p.y / mesa.y) / TAU * 150.0), 0.62);
	float linha = 1.0 - smoothstep(0.0035, 0.0035 + fwidth(e) + 0.0005, abs(e - 0.105));
	c = mix(c, vec3(0.80, 0.56, 0.24), linha * ponto * 0.85);
	// O aro de madeira faz sombra na beirada.
	c *= mix(0.55, 1.0, smoothstep(0.055, 0.11, e));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	facho = luz_do_facho(mundo);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * facho;
}
