shader_type canvas_item;
// Fundo das cartas com nível: recorte próprio, moldura de metal, brilho no papel e aura em volta.
// 1 rara: aço azul lapidado. 2 épica: roxo holográfico. 3 lendária: ouro com raios de picadeiro.
// O retângulo é maior que a carta: sobra "folga" pixels de cada lado para a aura.
uniform int nivel = 3;
uniform vec2 tamanho = vec2(140.0, 198.0);
uniform float unidade = 140.0; // largura de referência, em pixels
uniform float folga = 30.0;
uniform float fase = 0.0;
uniform float aceso = 0.0;
uniform bool pergunta = false;
uniform bool placa = true;
uniform bool cheia = false; // preenche o retângulo todo: é a face usada na mesa 3D

float sorte(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float caixa(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

float recorte(vec2 p, vec2 b) {
	vec2 a = abs(p);
	if (nivel == 1) {
		// Cantos chanfrados.
		return max(caixa(p, b), (a.x + a.y - (b.x + b.y - 0.085)) * 0.7071);
	}
	float d = caixa(p, b);
	if (nivel == 2) {
		// Cantos em degrau e um dente em cada lado.
		d = max(d, (a.x + a.y - (b.x + b.y - 0.13)) * 0.7071);
		return max(d, 0.034 - (length(vec2(a.x - b.x - 0.012, a.y))));
	}
	// Cantos mordidos, coroa em cima e ponta embaixo.
	d = max(d, 0.085 - length(a - b));
	float coroa = length(vec2(p.x, p.y + b.y - 0.035)) - 0.115;
	float pontas = caixa(vec2(a.x - 0.13, p.y + b.y), vec2(0.045, 0.028)) - 0.012;
	float pe = (abs(p.x) * 0.55 + (p.y - b.y) - 0.055) * 0.876;
	return min(min(d, coroa), min(pontas, max(pe, b.y - 0.1 - p.y)));
}

// Reflexo de metal: faixas claras e escuras que andam pela moldura.
vec3 metal(float t, vec3 escuro, vec3 meio, vec3 claro) {
	float s = 0.5 + 0.5 * sin(t);
	vec3 c = mix(escuro, meio, smoothstep(0.0, 0.6, s));
	return mix(c, claro, smoothstep(0.72, 1.0, s));
}

float faiscas(vec2 p, float grade, float t) {
	vec2 g = floor(p * grade);
	float n = sorte(g);
	vec2 o = fract(p * grade) - 0.5 - (vec2(sorte(g + 7.1), sorte(g + 3.7)) - 0.5) * 0.6;
	float pisca = pow(max(0.0, sin(t * (1.0 + n * 1.6) + n * 40.0)), 10.0) * step(0.62, n);
	float cruz = max(0.0, 1.0 - abs(o.x) * 26.0) * max(0.0, 1.0 - abs(o.y) * 3.4) + max(0.0, 1.0 - abs(o.y) * 26.0) * max(0.0, 1.0 - abs(o.x) * 3.4);
	return pisca * (cruz + smoothstep(0.16, 0.0, length(o)));
}

vec3 arco(float t) {
	return 0.5 + 0.5 * cos(6.2832 * (t + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	vec2 total = tamanho + 2.0 * folga;
	vec2 p = (UV * total - total * 0.5) / unidade;
	vec2 b = tamanho * 0.5 / unidade;
	float t = TIME + fase;
	float px = 1.0 / unidade;
	float suave = max(px, fwidth(p.x)) * 0.8;
	vec2 meia = cheia ? b : b - vec2(0.012);
	float d = recorte(p, meia);
	if (cheia) d = max(d, caixa(p, b));
	float ang = atan(p.y, p.x);
	float r = length(p);

	vec3 escuro, meio, claro, luz;
	if (nivel == 1) { escuro = vec3(0.10, 0.22, 0.40); meio = vec3(0.45, 0.66, 0.86); claro = vec3(0.95, 0.99, 1.0); luz = vec3(0.30, 0.65, 1.0); }
	else if (nivel == 2) { escuro = vec3(0.24, 0.07, 0.38); meio = vec3(0.78, 0.45, 0.95); claro = vec3(1.0, 0.93, 1.0); luz = vec3(0.85, 0.35, 1.0); }
	else { escuro = vec3(0.45, 0.22, 0.02); meio = vec3(0.98, 0.70, 0.18); claro = vec3(1.0, 0.98, 0.80); luz = vec3(1.0, 0.70, 0.18); }

	// Miolo da carta.
	vec3 c;
	float calmo = smoothstep(0.15, 0.75, max(abs(p.x) / b.x, abs(p.y) / b.y));
	if (nivel == 1) {
		c = mix(vec3(0.13, 0.36, 0.62), vec3(0.04, 0.12, 0.27), UV.y);
		// Facetas de pedra lapidada.
		vec2 q = vec2(p.x + p.y * 0.5, p.x - p.y * 0.5) * 3.4;
		float f = sorte(floor(q) + step(fract(q.y), fract(q.x)) * 17.0);
		c += vec3(0.10, 0.17, 0.24) * (f - 0.4) * mix(0.55, 1.1, calmo) * (0.7 + 0.5 * sin(t * 0.9 + f * 20.0));
	} else if (nivel == 2) {
		c = mix(vec3(0.42, 0.13, 0.62), vec3(0.13, 0.04, 0.27), UV.y);
		// Holografia em losangos: a cor muda conforme a luz passa.
		vec2 q = vec2(p.x + p.y, p.x - p.y) * 7.0;
		vec2 l = abs(fract(q) - 0.5);
		float losango = smoothstep(0.5, 0.12, max(l.x, l.y));
		float onda = p.x * 0.9 - p.y * 0.7 + t * 0.11 + sorte(floor(q)) * 0.22;
		float faixa = pow(0.5 + 0.5 * sin(p.x * 3.4 + p.y * 4.6 - t * 1.1), 2.0);
		c += arco(onda) * mix(0.10, 0.34, calmo) * (0.35 + 0.65 * losango) * (0.35 + faixa);
	} else {
		vec3 fundo = pergunta ? vec3(0.20, 0.08, 0.04) : vec3(0.93, 0.60, 0.13);
		vec3 raio = pergunta ? vec3(0.44, 0.21, 0.05) : vec3(1.0, 0.80, 0.32);
		vec3 centro = pergunta ? vec3(0.36, 0.17, 0.05) : vec3(1.0, 0.91, 0.58);
		// Raios que saem do meio e giram devagar, como a lona do circo.
		float a = sin(ang * 14.0 + t * 0.35);
		c = mix(fundo, raio, smoothstep(-0.12, 0.12, a));
		c = mix(centro, c, smoothstep(0.05, 0.62, r));
		c *= pergunta ? 1.0 : 1.0 - 0.28 * smoothstep(0.45, 0.95, r);
	}
	c += luz * faiscas(p + vec2(fase), nivel == 1 ? 5.0 : 6.5, t) * (nivel == 1 ? 0.5 : 0.9) * mix(0.35, 1.0, calmo);
	// Clarão que cruza a carta de tempos em tempos.
	float passa = fract(t * 0.19) * 5.0 - 1.4;
	float clarao = smoothstep(0.17, 0.0, abs(p.x + p.y * 0.45 - passa)) + 0.6 * smoothstep(0.04, 0.0, abs(p.x + p.y * 0.45 - passa + 0.24));
	c += clarao * mix(luz, vec3(1.0), 0.6) * 0.42;

	// Placa do nome do nível.
	if (placa) {
		float alto = b.y - 0.135;
		float pl = caixa(vec2(abs(p.x) + abs(p.y - alto) * 0.6, p.y - alto), vec2(0.33, 0.062));
		vec3 cp = mix(escuro * 0.55, escuro * 0.9, smoothstep(0.06, -0.06, p.y - alto));
		c = mix(c, metal(p.x * 9.0 - t * 1.3, escuro, meio, claro), smoothstep(suave, -suave, pl - 0.013));
		c = mix(c, cp, smoothstep(suave, -suave, pl));
	}

	// Moldura: aro grosso com chanfro, um sulco e um filete por dentro.
	float grosso = nivel == 3 ? 0.044 : (nivel == 2 ? 0.036 : 0.028);
	float giro = ang * 2.0 + r * 5.0 - t * 1.1;
	vec3 aro = metal(giro + d * 60.0, escuro, meio, claro);
	aro *= 0.78 + 0.42 * smoothstep(-grosso, 0.0, d);
	vec3 filete = metal(giro * 1.5 + 2.0, escuro, meio, claro);
	c = mix(c, c * 0.45, smoothstep(-grosso - 0.035, -grosso, d));
	c = mix(c, filete, smoothstep(0.006 + suave, 0.006, abs(d + grosso + 0.022)) * (nivel == 1 ? 0.6 : 1.0));
	c = mix(c, aro, smoothstep(-grosso - suave, -grosso + suave, d));

	// Margarida da casa na coroa da lendária.
	if (nivel == 3) {
		vec2 m = p - vec2(0.0, -meia.y + 0.035);
		float am = atan(m.y, m.x), rm = length(m);
		float petala = 0.082 * (0.66 + 0.34 * abs(cos(am * 4.0 + t * 0.25)));
		c = mix(c, vec3(0.42, 0.08, 0.07), smoothstep(suave, -suave, rm - 0.095));
		c = mix(c, vec3(1.0, 0.98, 0.92), smoothstep(suave, -suave, rm - petala));
		c = mix(c, vec3(0.95, 0.55, 0.08), smoothstep(suave, -suave, rm - 0.030));
	}
	c = mix(c, vec3(1.0, 0.97, 0.75), aceso * smoothstep(-0.03 - suave, -0.03 + suave, d));

	float dentro = cheia ? 1.0 : smoothstep(suave, -suave, d);
	if (cheia) c = mix(c, escuro * 0.7, smoothstep(-suave, suave, d));

	// Aura: halo, línguas de luz e fagulhas que sobem.
	vec4 fora = vec4(luz, 0.0);
	if (!cheia && folga > 0.0) {
		float larga = folga / unidade;
		float df = max(d, 0.0) / larga;
		// Some antes de encostar na beira do retângulo, senão aparece um corte reto.
		vec2 beira = (total * 0.5 / unidade - abs(p)) / larga;
		float some = smoothstep(1.0, 0.35, df) * smoothstep(0.0, 0.4, min(beira.x, beira.y));
		float forca = nivel == 1 ? 0.30 : (nivel == 2 ? 0.55 : 0.85);
		float pulso = 0.85 + 0.15 * sin(t * 2.2);
		float lingua = 0.55 + 0.45 * sin(ang * 13.0 + t * 0.9) * sin(ang * 7.0 - t * 1.3);
		float halo = exp(-df * (nivel == 3 ? 2.6 : 3.6)) * (nivel == 1 ? 1.0 : mix(0.6, 1.25, lingua));
		if (nivel == 2) fora.rgb = mix(luz, arco(ang * 0.32 + t * 0.12), 0.45);
		fora.a = halo * some * forca * pulso * (1.0 + aceso * 0.4);
		if (nivel >= 2) {
			vec2 s = vec2(p.x, p.y + t * 0.13) * 9.0;
			vec2 g = floor(s);
			float n = sorte(g);
			vec2 o = fract(s) - 0.5 - vec2(0.25 * sin(t * 1.4 + n * 30.0), (sorte(g + 2.3) - 0.5) * 0.4);
			float brasa = smoothstep(0.13, 0.0, length(o)) * step(nivel == 3 ? 0.45 : 0.68, n) * (0.5 + 0.5 * sin(t * 3.0 + n * 50.0)) * some;
			fora.rgb = mix(fora.rgb, claro, brasa);
			fora.a = max(fora.a, brasa);
		}
		// Sombra curta embaixo, para a carta soltar do fundo.
		float sombra = smoothstep(0.07, -0.02, recorte(p - vec2(0.012, 0.03), meia)) * 0.35;
		fora.rgb = mix(vec3(0.05, 0.02, 0.05), fora.rgb, clamp(fora.a / max(0.001, fora.a + sombra * (1.0 - fora.a)), 0.0, 1.0));
		fora.a = fora.a + sombra * (1.0 - fora.a);
	}
	COLOR = vec4(mix(fora.rgb, c, dentro), mix(clamp(fora.a, 0.0, 1.0), 1.0, dentro));
}
