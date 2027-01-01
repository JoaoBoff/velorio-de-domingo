shader_type spatial;
render_mode cull_disabled;
// Material fosco de tudo que é liso na cena: bonecos, vela, pétalas.
#include "res://sombreadores/luz.gdshaderinc"
uniform vec3 cor : source_color = vec3(1.0);
uniform float apagado = 0.0;
uniform float contraluz = 0.0;
uniform float aceso = 0.0;
// O boneco: 0 é uma peça lisa, 1 o corpo vestido, 2 a cabeça com rosto. As cores saem da posição.
uniform int parte = 0;
uniform int estilo = 0;
uniform vec3 roupa : source_color = vec3(0.2);
uniform vec3 calca : source_color = vec3(0.2);
uniform vec3 detalhe : source_color = vec3(1.0);
uniform vec3 gravata : source_color = vec3(0.7, 0.2, 0.1);
uniform float festa = 0.0;
uniform bool descalco = false;
// Olhos: 0 normais, 1 caídos, 2 arregalados, 3 com olheiras, 4 de zumbi, 5 atrás de lentes, 6 de defunto.
uniform int olhos = 0;
uniform float bochecha = 0.0;
// 1 é um sorriso de vendedor, 2 é batom.
uniform float boca = 0.0;
uniform float fase = 0.0;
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
	vec3 mao = mix(vec3(0.088, 0.945, -0.35), vec3(0.272, 1.375, -0.105), festa);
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
			pano = mix(pano, roupa * 0.62, pinta(abs(q.x - abre - 0.006) - 0.005) * step(0.74, p.y));
			pano = mix(pano, gravata, pinta(q.x - 0.011 - 0.02 * smoothstep(1.0, 0.8, p.y)) * step(0.775, p.y));
		}
		if (estilo == 0) pano = mix(pano, roupa * 0.72, pinta(abs(p.y - 1.018) - 0.006));
		if (estilo == 4) {
			pano = mix(pano, detalhe, pinta(length(vec2(q.x, mod(p.y, 0.07) - 0.035)) - 0.009) * step(p.y, 0.97));
		}
		if (estilo == 7) {
			// Cordão e crachá.
			pano = mix(pano, detalhe, pinta(abs(q.x - (p.y - 0.80) * 0.34) - 0.008) * step(0.80, p.y));
			vec2 c = abs(vec2(p.x, p.y - 0.765)) - vec2(0.042, 0.052);
			pano = mix(pano, vec3(0.93), pinta(max(c.x, c.y)));
			pano = mix(pano, vec3(0.25, 0.35, 0.5), pinta(length(vec2(p.x, p.y - 0.78)) - 0.017));
			pano = mix(pano, vec3(0.3), pinta(max(abs(p.x) - 0.026, abs(p.y - 0.737) - 0.006)));
		}
	}
	vec3 c = pano;
	float gola = 1.035 + 0.25 * length(p.xz) * step(p.z, 0.0);
	float cintura = 0.60 + 0.075 * smoothstep(-0.10, -0.17, p.z) * (1.0 - festa * step(0.8, p.y));
	if (estilo == 6) {
		// Regata curta demais: aparecem os braços e um pedaço da barriga.
		c = mix(c, pele, pinta(0.155 - q.x + 0.25 * max(0.0, 0.80 - p.y)) * step(0.72, p.y));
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
	c = mix(c, pele, pinta(length((q - mao) * vec3(1.0, 0.9, 1.0)) - 0.072));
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
	// Pisca de vez em quando, cada um no seu tempo.
	float pisca = smoothstep(0.94, 0.97, sin(TIME * 0.9 + fase) * sin(TIME * 0.37 + fase * 2.0) + 0.02);
	float abre = mix(1.0, 0.12, pisca);
	if (olhos == 5) return mix(c, vec3(0.08, 0.17, 0.16), pinta(length(o) - 0.036));
	if (olhos == 6) {
		// Dois xis: não há dúvida de que morreu.
		vec2 x = vec2(abs(o.x + o.y), abs(o.x - o.y));
		c = mix(c, tinta, pinta(max(min(x.x, x.y) - 0.0055, length(o) - 0.022)));
	} else if (olhos == 2 || olhos == 4) {
		float r = olhos == 4 && lado > 0.0 ? 0.034 : 0.026;
		float globo = pinta(length(o / vec2(1.0, abre)) - r);
		c = mix(c, tinta, 0.6 * pinta(length(o / vec2(1.0, abre)) - r - 0.004));
		c = mix(c, olhos == 4 ? vec3(0.95, 0.90, 0.60) : vec3(0.95), globo);
		vec2 desvio = olhos == 4 ? vec2(lado * 0.008, -0.006 * lado) : vec2(0.0);
		c = mix(c, tinta, globo * pinta(length(o - desvio) - 0.0095));
	} else {
		if (olhos == 3) c = mix(c, vec3(0.50, 0.38, 0.52), 0.7 * smoothstep(0.026, 0.010, length((o + vec2(0.0, 0.020)) * vec2(0.8, 1.4))));
		c = mix(c, tinta, pinta(length(o / vec2(0.85, 1.25 * abre)) - 0.0125));
		if (olhos == 1 || olhos == 3) c = mix(c, pele * 0.72, pinta(length(vec2(o.x, o.y - 0.018)) - 0.021) * step(0.004, o.y));
	}
	vec2 b = vec2(p.x, p.y - 0.085);
	if (boca > 1.5) c = mix(c, vec3(0.70, 0.04, 0.08), pinta(length(b * vec2(0.62, 1.25)) - 0.016));
	else if (boca > 0.5) {
		float arco = b.y - 6.0 * b.x * b.x + 0.006;
		float s = max(abs(b.x) - 0.048, max(-arco - 0.014, arco - 0.006));
		c = mix(c, tinta, pinta(s - 0.003));
		c = mix(c, vec3(0.98), pinta(s));
	} else if (olhos == 4) {
		float s = max(abs(b.x) - 0.045, abs(b.y + 0.006 * sin(b.x * 160.0)) - 0.005);
		c = mix(c, vec3(0.30, 0.05, 0.05), pinta(s));
	} else {
		c = mix(c, tinta, 0.85 * pinta(max(abs(b.x) - 0.026, abs(b.y - 5.0 * b.x * b.x * (olhos == 0 ? 1.0 : -1.0)) - 0.0030)));
	}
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
	ALBEDO = tom * mix(vec3(0.82, 0.66, 0.54), vec3(1.0), smoothstep(-0.9, 0.5, n.y)) * (1.0 - 0.45 * apagado);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	// Contraluz da plateia, que descola o boneco do fundo escuro.
	EMISSION = tom * vec3(0.42, 0.20, 0.26) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * contraluz + ALBEDO * aceso;
	facho = luz_do_facho(mundo);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * facho;
}
