// O reflexo de cartas/index.html: uma faixa a 112 graus, num degradê com 3,2 vezes a largura da carta.
const vec2 IMAGEM = vec2(1080.0, 1512.0);

float faixa(vec2 uv, float onde_passa) {
	vec2 rumo = vec2(0.92718, 0.37461);
	float passo = dot((uv - 0.5) * IMAGEM + vec2(IMAGEM.x * (2.2 * onde_passa - 1.1), 0.0), rumo);
	float t = passo / (3.2 * IMAGEM.x * rumo.x + IMAGEM.y * rumo.y);
	return clamp(1.0 - abs(t) / 0.1, 0.0, 1.0);
}

// Sozinha, a faixa cruza a carta a cada 4,2 s.
float varrer(float tempo) {
	return mix(1.2, -0.2, smoothstep(0.55, 0.90, fract(tempo / 4.2)));
}
