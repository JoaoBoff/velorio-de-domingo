// Luz de picadeiro: um facho quente no meio, que morre antes de chegar na plateia.
varying float facho;

float luz_do_facho(vec3 mundo) {
	return mix(0.10, 1.0, 1.0 - smoothstep(1.9, 3.5, length(mundo.xz)));
}

// Difusa macia, sem o corte seco entre luz e sombra.
float macia(vec3 n, vec3 l) {
	return smoothstep(-0.25, 1.0, dot(n, l));
}

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(acaso(i), acaso(i + vec2(1, 0)), f.x), mix(acaso(i + vec2(0, 1)), acaso(i + vec2(1, 1)), f.x), f.y);
}

// Veios de madeira ao longo de p.y. Devolve de 0 (veio escuro) a 1.
float veios(vec2 p) {
	float torto = ruido(p * vec2(5.0, 0.9)) * 1.6 + ruido(p * vec2(11.0, 2.1)) * 0.5;
	float faixa = 0.5 + 0.5 * sin((p.x * 26.0 + torto * 5.0));
	return mix(faixa, ruido(p * vec2(140.0, 5.0)), 0.45);
}
