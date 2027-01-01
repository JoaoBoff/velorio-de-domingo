shader_type spatial;
// As fatias da roleta: tábuas pintadas, assadas pelo código do pacote, com os nomes das regras por cima.
// A textura traz as quatro tintas num quadrado: vermelho e creme em cima, azul e amarelo embaixo.
uniform sampler2D tintas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D nomes : source_color, filter_linear_mipmap_anisotropic;
uniform int fatias = 13;
uniform int sorteada = -1;
uniform float parada = 0.0;

const vec3 PRETO = vec3(0.0168, 0.0103, 0.0116);

int tinta_da(int i) {
	// Com quatro tintas, a última fatia pode encostar na primeira com a mesma cor.
	return i == fatias - 1 && i % 4 == 0 && i > 0 ? 2 : i % 4;
}

vec3 amostra(sampler2D t, int q, vec2 uv, vec2 dx, vec2 dy) {
	return textureGrad(t, (uv * 0.96 + 0.02 + vec2(float(q % 2), float(q / 2))) * 0.5, dx * 0.48, dy * 0.48).rgb;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float volta = fract(atan(p.x, -p.y) / TAU);
	float n = float(fatias);
	int i = min(int(volta * n), fatias - 1);
	float na_fatia = fract(volta * n);
	int q = tinta_da(i);
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	vec3 c = amostra(tintas, q, UV, dx, dy);
	// Cada fatia é uma tábua à parte, com um risco preto na emenda.
	float beira = min(na_fatia, 1.0 - na_fatia) / n * TAU * r;
	float d = length(vec2(length(dx), length(dy))) * 1.2;
	float risco = fatias > 1 ? smoothstep(0.008 - d, 0.008 + d, beira) : 1.0;
	c = mix(PRETO, c, risco);
	vec4 letra = texture(nomes, UV);
	c = mix(c, letra.rgb, letra.a * 0.94);
	float apaga = i == sorteada ? 0.0 : parada;
	ALBEDO = c * mix(1.0, 0.30, apaga);
	EMISSION = c * (i == sorteada ? 0.22 * parada : 0.0);
	NORMAL_MAP = amostra(relevo, q, UV, dx, dy);
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.5;
	SPECULAR = 0.35;
}
