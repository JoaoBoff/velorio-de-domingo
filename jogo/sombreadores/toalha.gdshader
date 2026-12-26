shader_type spatial;
render_mode cull_disabled;
// Toalha de algodão azul com barrado de crochê. UV.x dá a volta na mesa, UV.y desce da borda à barra.
#include "res://sombreadores/sol.gdshaderinc"
uniform vec3 cor : source_color = vec3(0.16, 0.36, 0.55);
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV2 * 9.0;
	// Xadrez no tom da própria toalha.
	vec2 aa = fwidth(p) + 0.02;
	vec2 g = smoothstep(vec2(0.25) - aa, vec2(0.25) + aa, abs(fract(p) - 0.5));
	vec3 c = cor * (0.86 + 0.13 * (g.x + g.y));
	// Barrado: conchas de crochê, com furos.
	float gomo = UV.x * 72.0;
	float x = fract(gomo) - 0.5;
	float fim = 0.93 + 0.07 * sqrt(max(0.0, 1.0 - 4.0 * x * x));
	if (UV.y > fim) discard;
	float renda = smoothstep(0.775, 0.785, UV.y);
	float furo = length(vec2(x * 0.8, (UV.y - 0.90) * 7.5));
	if (furo < 0.17) discard;
	if (length(vec2((fract(gomo * 2.0) - 0.5) * 0.45, (UV.y - 0.815) * 7.0)) < 0.09) discard;
	ALBEDO = mix(c, vec3(0.93, 0.92, 0.88), renda);
	if (!FRONT_FACING) { NORMAL = -NORMAL; ALBEDO *= 0.5; }
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	sol = sol_nas_folhas(mundo, TIME);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * sol;
}
