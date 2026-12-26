shader_type spatial;
// Tablado redondo de tábuas, com raios pintados que os sapatos já gastaram.
#include "res://sombreadores/luz.gdshaderinc"
uniform vec2 mesa = vec2(1.35, 0.92);
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = mundo.xz;
	float r = length(p);
	const float LARGURA = 0.235;
	float n = floor(p.x / LARGURA);
	float x = fract(p.x / LARGURA);
	// Cada tábua tem emendas em lugares diferentes.
	float comp = p.y / 2.1 + acaso(vec2(n, 3.0)) * 7.0;
	float tabua = acaso(vec2(n, floor(comp)));
	float emenda = min(fract(comp), 1.0 - fract(comp)) * 2.1;
	float v = veios(vec2(x * LARGURA + tabua * 9.0, p.y + tabua * 20.0));
	vec3 c = mix(vec3(0.235, 0.110, 0.045), vec3(0.45, 0.245, 0.105), 0.25 + 0.75 * v);
	c *= 0.78 + 0.40 * tabua;

	// Raios pintados em volta da mesa, fechados por dois frisos.
	float a = atan(p.x, p.y) / TAU * 28.0;
	float aa = fwidth(r) + 0.002;
	float da = 28.0 / (TAU * max(r, 0.3)) * aa;
	float raio = smoothstep(0.25 - da, 0.25 + da, abs(fract(a) - 0.5));
	float faixa = smoothstep(1.62 - aa, 1.62 + aa, r) * (1.0 - smoothstep(2.30 - aa, 2.30 + aa, r));
	float friso = 1.0 - smoothstep(0.022 - aa, 0.022 + aa, min(abs(r - 1.56), abs(r - 2.37)));
	float gasto = smoothstep(0.22, 0.66, ruido(p * 3.1) * 0.55 + ruido(p * 13.0) * 0.25 + v * 0.28);
	vec3 tinta = mix(vec3(0.27, 0.050, 0.055), vec3(0.52, 0.36, 0.20), raio);
	c = mix(c, tinta * (0.82 + 0.25 * v), max(faixa, friso) * gasto * 0.78);

	float vao = min(x, 1.0 - x) * LARGURA;
	float d = fwidth(p.x) * 0.7;
	c *= mix(0.25, 1.0, smoothstep(0.0025 - d, 0.0045 + d, min(vao, emenda)));
	// Penumbra debaixo da mesa.
	c *= mix(0.42, 1.0, smoothstep(0.55, 1.35, length(p / mesa)));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	facho = luz_do_facho(mundo);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * facho;
}
