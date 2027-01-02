shader_type spatial;
render_mode unshaded, cull_disabled;
// Tudo que fica fora do palco: plateia, arquibancada e lona. A única luz é a que vaza do picadeiro.
uniform vec3 cor : source_color = vec3(0.36, 0.16, 0.20);
uniform vec3 cor_listra : source_color = vec3(0.62, 0.50, 0.40);
uniform float listras = 0.0;
// 1 nas pessoas, que respiram e pulam quando alguém vence.
uniform float gente = 0.0;
uniform float festa = 0.0;
varying vec3 mundo;
varying vec3 normal;
varying float tom;
varying vec3 roupa;
// 1 em quem está assistindo de verdade: roupa de cor viva e uma luz só para ele.
varying float real;

const vec3 ROUPAS[6] = { vec3(0.53, 0.037, 0.025), vec3(0.86, 0.47, 0.025), vec3(0.03, 0.24, 0.40), vec3(0.035, 0.26, 0.085), vec3(0.80, 0.14, 0.28), vec3(0.88, 0.74, 0.46) };

void vertex() {
	tom = 1.0;
	real = 0.0;
	roupa = cor;
	if (gente > 0.5) {
		float fase = INSTANCE_CUSTOM.x * TAU;
		tom = 0.60 + 0.55 * INSTANCE_CUSTOM.y;
		// Quase todo mundo no tom da lona, com um ou outro de azul, verde ou mostarda.
		float h = INSTANCE_CUSTOM.z;
		if (h > 0.90) roupa = vec3(0.34, 0.21, 0.075);
		else if (h > 0.78) roupa = vec3(0.10, 0.17, 0.17);
		else if (h > 0.62) roupa = vec3(0.13, 0.11, 0.21);
		real = step(0.5, INSTANCE_CUSTOM.w);
		if (real > 0.5) roupa = ROUPAS[int(h * 6.0)];
		VERTEX.x += 0.018 * sin(TIME * (0.5 + INSTANCE_CUSTOM.y * 0.5) + fase) * VERTEX.y;
		VERTEX.y += festa * 0.16 * abs(sin(TIME * (6.0 + 2.5 * INSTANCE_CUSTOM.y) + fase));
	}
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 c = roupa * tom;
	if (listras > 0.0) {
		float g = atan(mundo.x, mundo.z) / TAU * listras;
		float aa = fwidth(g);
		if (aa > 0.5) aa = 0.02;
		c = mix(cor, cor_listra, smoothstep(0.25 - aa, 0.25 + aa, abs(fract(g) - 0.5)));
	}
	vec3 ate = vec3(0.0, 1.9, 0.0) - mundo;
	float d = length(ate);
	vec3 n = normalize(normal);
	if (dot(n, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz) < 0.0) n = -n;
	float frente = pow(0.5 + 0.5 * dot(n, ate / d), 2.0);
	float vaza = 1.0 / (1.0 + pow(d * 0.27, 3.0));
	vec3 luz = vec3(0.24, 0.18, 0.24) + vec3(1.9, 1.3, 0.9) * frente * vaza;
	if (gente > 0.5) luz = vec3(0.19, 0.14, 0.21) + vec3(1.6, 1.02, 0.68) * frente * vaza;
	if (gente > 0.5) {
		// Gente no escuro: o volume quase some e as lâmpadas do varal desenham cabeça e ombros.
		vec3 olhar = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		float borda = pow(1.0 - clamp(abs(dot(n, olhar)), 0.0, 1.0), 2.2) * smoothstep(-0.1, 0.8, n.y);
		c *= mix(vec3(0.45, 0.35, 0.50), vec3(1.0), COLOR.r);
		luz += real * vec3(0.95, 0.80, 0.62) * (0.35 + 0.65 * frente) * (0.6 + 0.4 * n.y);
		c = c * luz * vec3(0.95, 0.90, 1.05) + vec3(0.75, 0.38, 0.20) * borda * (0.35 + 0.9 * vaza) * 0.95;
		ALBEDO = c;
	} else {
		ALBEDO = c * luz;
	}
}
