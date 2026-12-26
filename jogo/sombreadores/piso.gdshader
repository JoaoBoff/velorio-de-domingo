shader_type spatial;
// Piso de caquinho: cacos de cerâmica vermelha, com um ou outro amarelo e preto.
#include "res://sombreadores/sol.gdshaderinc"
varying vec3 mundo;

vec2 sorte(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = mundo.xz * 6.5;
	vec2 base = floor(p), f = fract(p);
	vec2 perto, celula;
	float menor = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 r = g + sorte(base + g) * 0.86 - f;
		float d = dot(r, r);
		if (d < menor) { menor = d; perto = r; celula = base + g; }
	}
	float borda = 8.0;
	for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 r = g + sorte(base + g) * 0.86 - f;
		if (dot(r - perto, r - perto) > 0.0001) borda = min(borda, dot(0.5 * (r + perto), normalize(r - perto)));
	}
	vec2 h = sorte(celula + 7.3);
	vec3 caco = mix(vec3(0.36, 0.115, 0.075), vec3(0.47, 0.180, 0.115), h.y);
	if (h.x > 0.90) caco = mix(vec3(0.60, 0.40, 0.18), vec3(0.66, 0.47, 0.25), h.y);
	else if (h.x > 0.82) caco = vec3(0.11, 0.075, 0.08);
	float aa = fwidth(p.x) + fwidth(p.y);
	float junta = smoothstep(0.045 - aa * 0.5, 0.075 + aa * 0.5, borda);
	ALBEDO = mix(vec3(0.50, 0.40, 0.33), caco, mix(junta, 0.86, clamp(aa * 1.6 - 0.15, 0.0, 1.0)));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	sol = sol_nas_folhas(mundo, TIME);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * sol;
}
