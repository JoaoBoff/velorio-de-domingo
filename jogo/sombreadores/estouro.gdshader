shader_type canvas_item;
// Fundo da animação de carta que subiu de nível: raios girando, clarão e faíscas voando para fora.
uniform vec3 cor : source_color = vec3(1.0, 0.7, 0.2);
uniform vec2 tamanho = vec2(1100.0, 680.0);
uniform float raios = 0.0;
uniform float clarao = 0.0;
uniform float voo = 0.0; // 0 a 1, as faíscas saem do meio

float sorte(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.46)) * tamanho / min(tamanho.x, tamanho.y);
	float r = length(p), a = atan(p.y, p.x);
	float feixe = smoothstep(0.0, 0.5, sin(a * 11.0 + TIME * 0.35)) * 0.65 + smoothstep(0.2, 0.9, sin(a * 7.0 - TIME * 0.5)) * 0.35;
	float luz = feixe * exp(-r * 1.9) * raios + exp(-r * r * 9.0) * raios * 0.7;
	float faisca = 0.0;
	for (int i = 0; i < 26; i++) {
		float n = float(i);
		float g = sorte(n) * 6.2832;
		float longe = (0.25 + 0.75 * sorte(n + 50.0)) * (1.0 - pow(1.0 - voo, 3.0));
		vec2 q = p - vec2(cos(g), sin(g)) * longe - vec2(0.0, voo * voo * 0.22);
		faisca += smoothstep(0.014, 0.0, length(q)) * 1.2 + 0.00025 / (dot(q, q) + 0.0004);
	}
	faisca *= step(0.001, voo) * (1.0 - voo);
	float onda = smoothstep(0.05, 0.0, abs(r - voo * 1.1)) * (1.0 - voo) * step(0.001, voo);
	vec3 c = mix(cor, vec3(1.0), clamp(faisca + clarao, 0.0, 1.0));
	float veu = 0.80 * smoothstep(0.0, 1.0, raios);
	float brilho = clamp(luz + faisca + onda * 0.7 + clarao, 0.0, 1.0);
	COLOR = vec4(mix(vec3(0.07, 0.03, 0.07), c, brilho), max(veu, brilho));
}
