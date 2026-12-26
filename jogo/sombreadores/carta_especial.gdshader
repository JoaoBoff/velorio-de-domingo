shader_type canvas_item;
// Cartas com nível: uma placa de metal escovado com borda sólida e um brilho que passa.
// As três são a mesma carta. O que muda é a cor e a força do brilho: 1 rara, 2 épica, 3 lendária.
// O retângulo é maior que a carta: sobra "folga" pixels de cada lado para a luz e a sombra.
uniform int nivel = 3;
uniform vec2 tamanho = vec2(140.0, 198.0);
uniform float unidade = 140.0; // largura de referência, em pixels
uniform float folga = 30.0;
uniform float fase = 0.0;
uniform float aceso = 0.0;
uniform bool pergunta = false;
uniform bool cheia = false; // preenche o retângulo todo: é a face usada na mesa 3D

float sorte(float n) {
	return fract(sin(n * 78.233) * 43758.5453);
}

float caixa(vec2 p, vec2 b, float raio) {
	vec2 d = abs(p) - b + raio;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - raio;
}

// Risco fino do metal escovado, na horizontal.
float escovado(vec2 p) {
	float y = p.y * 150.0;
	float a = mix(sorte(floor(y)), sorte(floor(y) + 1.0), smoothstep(0.0, 1.0, fract(y)));
	y = p.y * 73.0 + 9.0;
	float b = mix(sorte(floor(y)), sorte(floor(y) + 1.0), smoothstep(0.0, 1.0, fract(y)));
	return (a * 0.6 + b * 0.4) - 0.5;
}

void fragment() {
	vec2 total = tamanho + 2.0 * folga;
	vec2 p = (UV * total - total * 0.5) / unidade;
	vec2 b = tamanho * 0.5 / unidade;
	float t = TIME + fase;
	float suave = max(1.0 / unidade, fwidth(p.x)) * 0.8;
	float d = caixa(p, b, cheia ? 0.02 : 0.075);

	vec3 escuro, meio, claro;
	float brilho;
	if (nivel == 1) { escuro = vec3(0.05, 0.15, 0.31); meio = vec3(0.13, 0.34, 0.60); claro = vec3(0.50, 0.73, 0.95); brilho = 0.30; }
	else if (nivel == 2) { escuro = vec3(0.17, 0.06, 0.29); meio = vec3(0.41, 0.17, 0.60); claro = vec3(0.82, 0.60, 0.98); brilho = 0.60; }
	else { escuro = vec3(0.50, 0.28, 0.04); meio = vec3(0.86, 0.59, 0.17); claro = vec3(1.0, 0.90, 0.58); brilho = 1.0; }

	// Fundo: luz de cima, e uma faixa larga e macia que desliza devagar.
	float altura = p.y / b.y * 0.5 + 0.5;
	vec3 topo = pergunta ? mix(escuro, meio, 0.35) * 0.62 : mix(meio, claro, nivel == 3 ? 0.42 : 0.10);
	vec3 pe = pergunta ? escuro * 0.38 : mix(escuro, meio, nivel == 3 ? 0.72 : 0.38);
	vec3 c = mix(topo, pe, smoothstep(0.0, 1.0, altura));
	float eixo = p.x * 0.85 + p.y * 0.5;
	float onda = 0.5 + 0.5 * sin(eixo * 3.2 - t * 0.55);
	c += claro * pow(onda, 3.0) * 0.20 * brilho * (pergunta ? 0.45 : 1.0);
	c *= 1.0 + escovado(p) * 0.09;
	// O lampejo: passa rápido e demora a voltar.
	float passa = fract(t * 0.14) * 7.0 - 1.4;
	c += mix(claro, vec3(1.0), 0.45) * exp(-pow((eixo - passa) * 5.5, 2.0)) * 0.26 * brilho * (pergunta ? 0.6 : 1.0);

	// Borda sólida: aro largo, com quina clara por fora e sulco escuro por dentro.
	const float ARO = 0.042;
	vec3 aro = mix(claro, mix(escuro, meio, 0.75), smoothstep(0.0, 0.75, altura + p.x * 0.12));
	aro = mix(aro, claro, pow(0.5 + 0.5 * sin(eixo * 2.6 - t * 0.55 + 1.2), 6.0) * (0.25 + 0.55 * brilho));
	c *= 1.0 - 0.42 * smoothstep(-ARO - 0.030, -ARO, d);
	c = mix(c, aro, smoothstep(-ARO - suave, -ARO + suave, d));
	c = mix(c, mix(aro, claro, 0.7), smoothstep(-0.010 - suave, -0.010 + suave, d) * 0.7);
	c = mix(c, escuro * 0.8, smoothstep(0.004 + suave, 0.004, abs(d + ARO)) * 0.75);
	c = mix(c, vec3(1.0, 0.98, 0.88), aceso * smoothstep(-0.026 - suave, -0.026 + suave, d));

	float dentro = cheia ? 1.0 : smoothstep(suave, -suave, d);

	// Fora: sombra curta e um halo liso, que quase some na rara.
	float larga = max(folga, 1.0) / unidade;
	vec2 beira = (total * 0.5 / unidade - abs(p)) / larga;
	float some = smoothstep(0.0, 0.5, min(beira.x, beira.y));
	float halo = exp(-max(d, 0.0) / larga * 4.2) * some * (0.62 * brilho * (0.92 + 0.08 * sin(t * 1.3)) + 0.25 * aceso);
	float sombra = smoothstep(0.075, -0.02, caixa(p - vec2(0.010, 0.030), b, 0.075)) * 0.42 * some;
	float fora = halo + sombra * (1.0 - halo);
	vec3 luz = mix(vec3(0.05, 0.02, 0.05), mix(meio, claro, 0.35), halo / max(0.001, fora));
	COLOR = vec4(mix(luz, c, dentro), mix(fora, 1.0, dentro));
}
