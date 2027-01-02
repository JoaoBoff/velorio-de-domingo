shader_type spatial;
render_mode unshaded, cull_disabled;
// Parede e teto em volta da plateia, no boteco (1) e na capela (2). A luz é a mesma da lona do circo.
#include "res://sombreadores/luz.gdshaderinc"
uniform int tipo = 1;
varying vec3 mundo;
varying vec3 normal;

const vec3 CREME = vec3(0.88, 0.74, 0.46);
const vec3 OSSO = vec3(0.90, 0.83, 0.67);
const vec3 AZUL = vec3(0.014, 0.16, 0.24);
const vec3 ANIL = vec3(0.007, 0.065, 0.19);
const vec3 OURO = vec3(0.74, 0.41, 0.045);
const vec3 VERMELHO = vec3(0.53, 0.037, 0.025);
const vec3 FOLHA = vec3(0.013, 0.147, 0.06);

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

// Azulejo de quatro pétalas, como o da carta rara.
vec3 azulejo(vec2 p, float aa) {
	vec2 q = abs(fract(p) - 0.5);
	float canto = length(q - 0.5);
	float flor = length(q) - 0.30 * (0.62 + 0.38 * abs(cos(2.0 * atan(q.y, q.x))));
	float risco = min(abs(canto - 0.30) - 0.035, flor);
	vec3 c = mix(ANIL * 1.6, OSSO, smoothstep(-aa, aa, risco));
	return c * mix(0.55, 1.0, smoothstep(0.0, 0.02 + aa, 0.5 - max(q.x, q.y)));
}

vec3 boteco(float volta, float aa) {
	float y = mundo.y;
	float r = length(mundo.xz);
	if (r < 8.75) {
		// Forro de tábuas, com caibros que sobem até o meio.
		float g = volta * 20.0;
		float caibro = abs(fract(g) - 0.5);
		float d = fwidth(g) > 0.5 ? 0.02 : fwidth(g);
		float t = r * 3.2;
		float tabua = floor(t);
		vec3 c = mix(vec3(0.17, 0.085, 0.035), vec3(0.33, 0.17, 0.07), 0.35 + 0.65 * veios(vec2(t * 0.25, volta * 50.0 + tabua * 3.0)));
		c *= 0.75 + 0.4 * acaso(vec2(tabua, floor(g)));
		c *= mix(0.45, 1.0, smoothstep(0.02, 0.06, min(fract(t), 1.0 - fract(t))));
		float largura = 0.10 + 0.03 * (r < 3.0 ? 3.0 - r : 0.0);
		return mix(VERMELHO * 0.55, c, smoothstep(largura - d, largura + d, caibro));
	}
	vec3 parede = mix(FOLHA * 2.2, FOLHA * 3.2, ruido(vec2(volta * 260.0, y * 5.0)));
	float friso = smoothstep(0.04 - aa, 0.04 + aa, abs(y - 2.66));
	vec3 c = y < 2.66 ? azulejo(vec2(volta * 168.0, y * 3.0), aa * 3.0) : parede;
	return mix(OURO, c, friso);
}

vec3 capela(float volta, float aa) {
	float y = mundo.y;
	float r = length(mundo.xz);
	float n = volta * 18.0;
	float x = (fract(n) - 0.5) * TAU * 9.0 / 18.0;
	if (r < 8.75) {
		// Céu anil com estrelas douradas e nervuras, como forro de igreja antiga.
		float d = fwidth(n) > 0.5 ? 0.02 : fwidth(n);
		vec2 celula = vec2(volta * 108.0, r * 2.3);
		vec2 id = floor(celula);
		vec2 q = fract(celula) - 0.5 - (vec2(acaso(id), acaso(id + 7.0)) - 0.5) * 0.4;
		q.x *= r * TAU / 108.0 * 2.3;
		float a = atan(q.x, q.y);
		float pontas = abs(fract(a / TAU * 5.0) - 0.5) * 2.0;
		float estrela = length(q) - mix(0.07, 0.19, pontas * pontas) * (0.5 + 0.7 * acaso(id + 3.0));
		float e = fwidth(celula.y) + 0.01;
		vec3 c = mix(OURO * 1.5, ANIL * (1.1 + 0.9 * ruido(celula * 1.3)), smoothstep(-e, e, estrela));
		float nervo = 0.5 - abs(fract(n) - 0.5);
		return mix(OURO, c, smoothstep(0.045 - d, 0.045 + d, nervo));
	}
	// Parede caiada, com um vitral em arco entre uma nervura e outra.
	vec3 c = OSSO * vec3(1.35, 1.15, 0.95) * (0.94 + 0.07 * ruido(vec2(volta * 90.0, y * 2.0)) + 0.08 * ruido(vec2(volta * 700.0, y * 17.0)));
	float base = 2.55;
	float dentro = y < base ? abs(x) - 0.55 : length(vec2(x, (y - base) * 1.25)) - 0.55;
	if (dentro < 0.0) {
		vec2 v = vec2(x, y - base);
		float raio = atan(v.x, v.y + 0.25) * 4.0;
		float anel = length(v * vec2(1.0, 1.25)) * 5.0;
		int k = int(floor(raio) + 8.0 + floor(anel) * 2.0) % 4;
		vec3 vidro = k == 0 ? VERMELHO * 1.6 : k == 1 ? OURO * 1.7 : k == 2 ? AZUL * 2.6 : FOLHA * 3.0;
		float chumbo = min(min(fract(raio), 1.0 - fract(raio)) * 0.10, min(fract(anel), 1.0 - fract(anel)) * 0.18);
		c = mix(vec3(0.02), vidro * 2.6, smoothstep(0.012 - aa * 0.5, 0.012 + aa * 0.5, chumbo));
	}
	return mix(OURO, c, smoothstep(0.045 - aa, 0.045 + aa, abs(dentro)));
}

void fragment() {
	float volta = atan(mundo.x, mundo.z) / TAU + 0.5;
	float aa = fwidth(mundo.y) + 0.004;
	vec3 c = tipo == 1 ? boteco(volta, aa) : capela(volta, aa);
	vec3 ate = vec3(0.0, 1.9, 0.0) - mundo;
	float d = length(ate);
	vec3 n = normalize(normal);
	if (dot(n, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz) < 0.0) n = -n;
	float frente = pow(0.5 + 0.5 * dot(n, ate / d), 2.0);
	float vaza = 1.0 / (1.0 + pow(d * 0.27, 3.0));
	ALBEDO = c * (vec3(0.26, 0.20, 0.25) + vec3(2.0, 1.35, 0.95) * frente * vaza);
}
