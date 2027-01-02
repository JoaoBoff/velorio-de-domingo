shader_type spatial;
render_mode unshaded;
// Quem assiste. Cada molde é uma malha só, repetida; a cor dos vértices diz o que é roupa (vermelho), braço (verde)
// e cabeça (azul), e daqui saem a cor da roupa, as palmas, os braços erguidos e a cabeça que vira.
uniform sampler2D pintura : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float festa = 0.0;
varying vec3 mundo;
varying vec3 normal;
varying vec3 roupa;
// 1 em quem está assistindo de verdade: uma luz só para ele.
varying float real;

const vec3 ROUPAS[6] = { vec3(0.64, 0.045, 0.03), vec3(0.90, 0.47, 0.03), vec3(0.03, 0.26, 0.43), vec3(0.035, 0.28, 0.09), vec3(0.78, 0.13, 0.26), vec3(0.34, 0.09, 0.42) };

void vertex() {
	float ritmo = INSTANCE_CUSTOM.x * TAU;
	float gosto = INSTANCE_CUSTOM.y;
	real = step(0.5, INSTANCE_CUSTOM.w);
	float ergue = real * (INSTANCE_CUSTOM.w - 1.0);
	// De enfeite, a roupa é mais apagada; quem está na live tem a cor viva.
	roupa = ROUPAS[int(INSTANCE_CUSTOM.z * 5.999)];
	roupa = mix(mix(roupa, vec3(0.42, 0.34, 0.27), 0.35 + 0.3 * gosto), roupa, real);

	// Na festa, uns batem palma e outros levantam os braços.
	float animado = festa * step(0.35, fract(gosto * 7.0));
	ergue = max(ergue, animado * (0.75 + 0.25 * sin(TIME * 7.0 + ritmo)));
	float palma = festa * (1.0 - step(0.35, fract(gosto * 7.0))) * (0.5 + 0.5 * sin(TIME * 17.0 + ritmo));
	if (COLOR.g > 0.5) {
		float lado = sign(VERTEX.x);
		float mao = smoothstep(0.02, 0.24, VERTEX.z);
		VERTEX.x -= lado * mao * 0.045 * palma;
		float a = 1.75 * ergue;
		// O braço é curto: erguido, ele abre e estica um pouco, para passar da cabeça.
		VERTEX.x += lado * 0.17 * ergue * mao;
		vec2 p = (VERTEX.yz - vec2(0.34, 0.0)) * (1.0 + 0.55 * ergue * mao);
		VERTEX.yz = vec2(p.x * cos(a) + p.y * sin(a), p.y * cos(a) - p.x * sin(a)) + vec2(0.34, 0.0);
		NORMAL.yz = vec2(NORMAL.y * cos(a) + NORMAL.z * sin(a), NORMAL.z * cos(a) - NORMAL.y * sin(a));
	} else if (COLOR.b > 0.5) {
		// Cada um cochicha com o do lado de vez em quando.
		float vira = 0.55 * smoothstep(0.55, 0.8, sin(TIME * 0.31 + ritmo)) * sign(sin(ritmo * 5.0)) + 0.06 * sin(TIME * 0.9 + ritmo * 3.0);
		float c = cos(vira), s = sin(vira);
		VERTEX.xz = vec2(VERTEX.x * c + VERTEX.z * s, VERTEX.z * c - VERTEX.x * s);
		NORMAL.xz = vec2(NORMAL.x * c + NORMAL.z * s, NORMAL.z * c - NORMAL.x * s);
	}
	float alto = smoothstep(0.05, 0.9, VERTEX.y);
	VERTEX.x += 0.022 * sin(TIME * (0.5 + gosto * 0.5) + ritmo) * alto;
	VERTEX.y += 0.006 * sin(TIME * 1.7 + ritmo) * alto + festa * 0.10 * abs(sin(TIME * (5.0 + 2.5 * gosto) + ritmo)) * smoothstep(-0.05, 0.05, VERTEX.y);
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 c = texture(pintura, UV).rgb;
	c *= mix(vec3(1.0), roupa * 1.35, COLOR.r);
	// A única luz é a que vaza do palco; as lâmpadas do varal desenham cabeça e ombros.
	vec3 ate = vec3(0.0, 2.1, 0.0) - mundo;
	float d = length(ate);
	vec3 n = normalize(normal);
	float frente = 0.5 + 0.5 * dot(n, ate / d);
	float vaza = 1.0 / (1.0 + pow(d * 0.175, 3.0));
	vec3 luz = vec3(0.17, 0.13, 0.21) + vec3(1.10, 0.82, 0.62) * frente * frente * vaza;
	luz += real * vec3(0.55, 0.45, 0.34) * (0.3 + 0.7 * frente);
	vec3 olhar = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float borda = pow(1.0 - clamp(dot(n, olhar), 0.0, 1.0), 2.5) * smoothstep(0.0, 0.8, n.y);
	ALBEDO = c * luz + vec3(0.55, 0.28, 0.14) * borda * (0.15 + 0.5 * vaza);
	// Quem está colado na câmera vira só silhueta: emoldura o palco e não mostra que o molde é simples.
	ALBEDO *= mix(0.10, 1.0, smoothstep(2.6, 5.2, length(VERTEX)));
}
