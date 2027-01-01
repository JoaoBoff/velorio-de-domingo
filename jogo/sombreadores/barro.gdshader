shader_type spatial;
render_mode cull_disabled;
// Material fosco de tudo que é liso na cena: bonecos, vela, pétalas.
#include "res://sombreadores/luz.gdshaderinc"
uniform vec3 cor : source_color = vec3(1.0);
uniform float apagado = 0.0;
uniform float contraluz = 0.0;
uniform float aceso = 0.0;
// 0 é fosco como feltro, 1 é verniz.
uniform float brilho = 0.0;
// Quanto o tecido ou a massa varia de tom de um ponto a outro.
uniform float trama = 0.0;
// O boneco: 0 é uma peça lisa, 1 o corpo vestido, 2 a cabeça com rosto, 3 um olho. As cores saem da posição.
uniform int parte = 0;
uniform int estilo = 0;
uniform vec3 roupa : source_color = vec3(0.2);
uniform vec3 calca : source_color = vec3(0.2);
uniform vec3 detalhe : source_color = vec3(1.0);
uniform vec3 gravata : source_color = vec3(0.7, 0.2, 0.1);
uniform float festa = 0.0;
uniform bool descalco = false;
// O que fica pintado no rosto: 3 são olheiras, 5 lentes de máscara, 6 os xis do defunto, 8 rímel borrado.
uniform int olhos = 0;
uniform float bochecha = 0.0;
// 1 é um sorriso de vendedor, 2 é batom.
uniform float boca = 0.0;
uniform float fase = 0.0;
// Só no olho. Palpebra vai de 1, aberta, a -1, fechada.
uniform float branco = 0.0;
uniform float palpebra = 1.0;
uniform float palpebra_baixo = -1.0;
uniform vec2 mirada = vec2(0.0);
varying vec3 mundo;
varying vec3 dentro;

// 1 onde d é negativo, com a borda suavizada.
float pinta(float d) {
	float aa = fwidth(d) + 0.0004;
	return 1.0 - smoothstep(-aa, aa, d);
}

vec3 vestir(vec3 p, vec3 pele) {
	vec3 q = vec3(abs(p.x), p.yz);
	bool frente = p.z < 0.02;
	vec3 mao = mix(vec3(0.082, 0.955, -0.378), vec3(0.270, 1.405, -0.110), festa);
	vec3 pano = roupa;
	if (estilo == 1) pano = mix(roupa, detalhe, pinta(0.007 - 0.022 * abs(fract(p.y * 16.0) - 0.5) - 0.002));
	if (estilo == 3) {
		vec2 g = abs(fract(vec2(p.x + p.z * 0.5, p.y) * 13.0) - 0.5);
		pano = mix(roupa, detalhe, 0.55 * pinta(g.x - 0.13)) ;
		pano = mix(pano, roupa * 0.35, 0.55 * pinta(g.y - 0.13));
	}
	if (estilo == 5) pano = mix(roupa, detalhe, smoothstep(0.52, 0.66, ruido(p.xy * 9.0 + p.z * 7.0)));
	if (frente) {
		if (estilo == 2) {
			float abre = (p.y - 0.74) * 0.36;
			pano = mix(pano, detalhe, pinta(q.x - abre));
		}
	}
	vec3 c = pano;
	float gola = 1.035 + 0.25 * length(p.xz) * step(p.z, 0.0);
	float cintura = 0.60 + 0.075 * smoothstep(-0.10, -0.17, p.z) * (1.0 - festa * step(0.8, p.y));
	if (estilo == 6) {
		// Regata curta demais: aparecem os braços e um pedaço da barriga.
		c = mix(c, pele, pinta(0.155 - q.x + 0.25 * max(0.0, 0.80 - p.y)) * step(0.72, p.y));
		c = mix(c, pele, max(step(p.z, -0.215) * step(0.84, p.y), festa * step(1.0, p.y) * step(0.155, q.x)));
		gola = 0.985 + 1.6 * q.x * q.x;
		c = mix(c, pele, pinta(p.y - 0.70));
		c = mix(c, vec3(0.45, 0.30, 0.24), pinta(length(vec2(p.x, p.y - 0.625)) - 0.011) * step(p.z, 0.0));
	}
	if (estilo == 5) cintura += 0.02 * sin(p.x * 70.0);
	c = mix(c, calca, pinta(p.y - cintura));
	if (estilo == 2 || estilo == 6 || estilo == 3) c = mix(c, vec3(0.10, 0.07, 0.06), pinta(abs(p.y - cintura) - 0.012) * step(-0.2, p.z));
	// Sapato, mãos e pescoço.
	c = mix(c, vec3(0.055, 0.045, 0.06), pinta(p.y - 0.078));
	if (estilo == 5 && descalco) c = mix(c, pele, pinta(p.y - 0.22 - 0.03 * sin(atan(p.x, p.z) * 9.0 + p.x * 90.0)));
	c = mix(c, pele, pinta(length((q - mao) * vec3(1.0, 0.95, 1.0)) - 0.080));
	float pescoco = pinta(gola - p.y) * pinta(length(p.xz) - (estilo == 6 ? 0.155 : 0.105));
	c = mix(c, pele, pescoco);
	if (estilo == 4) c = mix(c, mix(roupa, detalhe, pinta(q.x - 0.030) * step(p.z, 0.0)), pinta(abs(p.y - 1.065) - 0.024) * pinta(length(p.xz) - 0.12));
	return c;
}

vec3 rosto(vec3 p, vec3 pele) {
	if (p.z > 0.0) return pele;
	vec3 c = pele;
	vec3 tinta = vec3(0.035, 0.025, 0.04);
	float lado = sign(p.x);
	vec2 o = vec2(abs(p.x) - 0.050, p.y - 0.168);
	c = mix(c, vec3(0.86, 0.36, 0.30), bochecha * 0.55 * smoothstep(0.042, 0.012, length(vec2(abs(p.x) - 0.078, p.y - 0.118))));
	if (olhos == 5) return mix(c, vec3(0.08, 0.17, 0.16), pinta(length(o) - 0.036));
	if (olhos == 6) {
		// Dois xis: não há dúvida de que morreu.
		vec2 x = vec2(abs(o.x + o.y), abs(o.x - o.y));
		c = mix(c, tinta, pinta(max(min(x.x, x.y) - 0.0055, length(o) - 0.022)));
	}
	if (olhos == 3 || olhos == 4) c = mix(c, olhos == 4 ? vec3(0.34, 0.25, 0.30) : vec3(0.42, 0.26, 0.42), 0.75 * smoothstep(0.046, 0.020, length((o + vec2(0.0, 0.014)) * vec2(0.9, 1.05))));
	if (olhos == 8) {
		float escorre = max(abs(o.x + 0.006 * sin(o.y * 130.0) - 0.004) - 0.0045, max(o.y, -o.y - 0.066));
		c = mix(c, tinta, 0.75 * pinta(min(escorre, max(abs(o.x - 0.016) - 0.003, max(o.y, -o.y - 0.040)))));
	}
	vec2 b = vec2(p.x, p.y - 0.085);
	if (boca > 1.5) c = mix(c, vec3(0.70, 0.04, 0.08), pinta(length(b * vec2(0.62, 1.25)) - 0.016));
	else if (boca > 0.5) {
		float arco = b.y - 6.0 * b.x * b.x + 0.006;
		float s = max(abs(b.x) - 0.048, max(-arco - 0.014, arco - 0.006));
		c = mix(c, tinta, pinta(s - 0.003));
		c = mix(c, vec3(0.98) * (1.0 - 0.45 * pinta(abs(fract(b.x * 62.0) - 0.5) - 0.06)), pinta(s));
	} else if (olhos == 4) {
		float s = max(abs(b.x) - 0.045, abs(b.y + 0.006 * sin(b.x * 160.0)) - 0.005);
		c = mix(c, vec3(0.30, 0.05, 0.05), pinta(s));
	} else {
		c = mix(c, tinta, 0.85 * pinta(max(abs(b.x) - 0.026, abs(b.y - 5.0 * b.x * b.x * (olhos == 0 ? 1.0 : -1.0)) - 0.0030)));
	}
	return c;
}

vec3 olho(vec3 p) {
	p = normalize(p);
	// Pisca de vez em quando, cada um no seu tempo.
	float pisca = smoothstep(0.94, 0.97, sin(TIME * 0.9 + fase) * sin(TIME * 0.37 + fase * 2.0) + 0.02);
	vec3 alvo = normalize(vec3(mirada, -1.0));
	float perto = length(p - alvo);
	vec3 c = mix(vec3(0.02, 0.015, 0.025), vec3(0.93, 0.91, 0.86), branco);
	c = mix(c, vec3(0.02, 0.015, 0.025), pinta(perto - 0.50));
	// O brilho pintado dá vida ao olho mesmo na sombra.
	c = mix(c, vec3(1.0), pinta(length(p - normalize(alvo + vec3(-0.30, 0.34, 0.0))) - mix(0.24, 0.15, branco)));
	float alto = mix(palpebra, -0.9, pisca);
	c = mix(c, cor * 0.80, max(pinta(alto - p.y - 0.12 * p.x * p.x), pinta(p.y - palpebra_baixo)));
	return c;
}

void vertex() {
	dentro = VERTEX;
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// A luz que sobe do palco esquenta o que está virado para baixo.
	vec3 tom = cor * COLOR.rgb;
	if (parte == 1) tom = vestir(dentro, cor);
	else if (parte == 2) tom = rosto(dentro, cor);
	else if (parte == 3) tom = olho(dentro);
	if (parte == 1 || parte == 2) tom *= mix(vec3(0.34, 0.17, 0.20), vec3(1.0), COLOR.r);
	if (trama > 0.0) {
		vec3 p = dentro;
		tom *= 1.0 + trama * (0.22 * (ruido(p.xy * 9.0 + p.z * 6.0) - 0.5) + 0.12 * (ruido(vec2(p.x - p.z * 0.8, p.y + p.z * 0.6) * 42.0) - 0.5));
	}
	ALBEDO = tom * mix(vec3(0.82, 0.66, 0.54), vec3(1.0), smoothstep(-0.9, 0.5, n.y)) * (1.0 - 0.45 * apagado);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	// Contraluz das lâmpadas, atrás e acima de quem está sentado: desenha só o contorno de fora.
	vec3 fora = normalize(vec3(mundo.x, 1.9, mundo.z));
	float borda = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5) * smoothstep(0.05, 0.9, dot(n, fora));
	EMISSION = (tom * 0.7 + 0.16) * vec3(1.0, 0.66, 0.40) * borda * contraluz + ALBEDO * aceso;
	facho = luz_do_facho(mundo);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * facho;
	if (brilho > 0.0) {
		float meio = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
		SPECULAR_LIGHT += pow(meio, mix(10.0, 120.0, brilho)) * brilho * 1.1 * ATTENUATION * LIGHT_COLOR / PI * facho;
	}
}
