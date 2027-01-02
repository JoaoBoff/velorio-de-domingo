shader_type spatial;
// Tablado redondo de tábuas, com raios pintados que os sapatos já gastaram.
#include "res://sombreadores/luz.gdshaderinc"
uniform vec2 mesa = vec2(1.35, 0.92);
// 0: tábuas do circo. 1: ladrilho hidráulico do boteco. 2: lajota da capela, com a passadeira.
uniform int piso = 0;
varying vec3 mundo;

const vec3 OSSO = vec3(0.80, 0.70, 0.50);

vec3 ladrilho(vec2 p) {
	vec2 g = p / 0.42;
	vec2 id = floor(g), q = abs(fract(g) - 0.5);
	float aa = fwidth(g.x) + fwidth(g.y) + 0.004;
	float impar = mod(id.x + id.y, 2.0);
	vec3 fundo = mix(vec3(0.46, 0.055, 0.035), vec3(0.02, 0.13, 0.18), impar);
	// Losango no meio, pétala nas pontas: cada par de ladrilhos fecha o desenho.
	float losango = q.x + q.y;
	float petala = length(q - 0.5);
	vec3 c = mix(OSSO, fundo, smoothstep(0.34 - aa, 0.34 + aa, petala));
	c = mix(vec3(0.62, 0.34, 0.035), c, smoothstep(0.17 - aa, 0.17 + aa, petala));
	c = mix(OSSO, c, smoothstep(0.24 - aa, 0.24 + aa, losango));
	c = mix(fundo * 0.6, c, smoothstep(0.11 - aa, 0.11 + aa, losango));
	c *= 0.70 + 0.30 * ruido(p * 2.3) + 0.14 * (acaso(id) - 0.5);
	return c * 0.95 * mix(0.35, 1.0, smoothstep(0.004, 0.012 + aa * 0.5, 0.5 - max(q.x, q.y)));
}

vec3 lajota(vec2 p) {
	vec2 g = vec2(p.x + p.y, p.x - p.y) / 0.46;
	vec2 id = floor(g), q = abs(fract(g) - 0.5);
	float aa = fwidth(g.x) + 0.004;
	vec3 c = mix(vec3(0.27, 0.110, 0.058), vec3(0.50, 0.225, 0.115), 0.25 + 0.5 * acaso(id) + 0.35 * ruido(p * 9.0));
	c *= mix(0.40, 1.0, smoothstep(0.010, 0.022 + aa * 0.5, 0.5 - max(q.x, q.y)));
	// Passadeira vermelha do altar até a porta, com barra dourada.
	float x = abs(p.x);
	float d = fwidth(p.x) + 0.002;
	vec3 pano = vec3(0.36, 0.022, 0.022) * (0.75 + 0.35 * ruido(p * vec2(60.0, 90.0)));
	pano = mix(vec3(0.58, 0.32, 0.04), pano, smoothstep(0.022 - d, 0.022 + d, abs(x - 0.72)));
	return mix(pano, c, smoothstep(0.80 - d, 0.80 + d, x));
}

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
	c *= 1.22;
	if (piso == 1) c = ladrilho(p);
	else if (piso == 2) c = lajota(p);
	// Penumbra debaixo da mesa.
	c *= mix(0.48, 1.0, smoothstep(0.60, 1.20, length(p / mesa)));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	facho = luz_do_facho(mundo);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * facho;
}
