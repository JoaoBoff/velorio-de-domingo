// Luz de quintal: o sol passa pelas folhas de uma árvore que não aparece.
uniform sampler2D folhas : repeat_enable, filter_linear_mipmap;
uniform float sombra_folhas = 0.62;
const vec3 PARA_O_SOL = vec3(-0.46, 0.80, 0.38);

varying float sol;

float sol_nas_folhas(vec3 mundo, float tempo) {
	vec2 p = mundo.xz - PARA_O_SOL.xz / PARA_O_SOL.y * mundo.y;
	p += 0.025 * vec2(sin(tempo * 0.7 + p.y * 1.3), cos(tempo * 0.55 + p.x * 1.7));
	return mix(1.0 - sombra_folhas, 1.0, texture(folhas, p * 0.27 + 0.13).r);
}

// Difusa macia, sem o corte seco entre luz e sombra.
float macia(vec3 n, vec3 l) {
	return smoothstep(-0.25, 1.0, dot(n, l));
}
