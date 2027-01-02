shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;
// Um lado da carta na mesa 3D: a imagem do pacote, com o texto do jogo por cima.
#include "res://sombreadores/luz.gdshaderinc"
#include "res://sombreadores/brilho.gdshaderinc"
uniform sampler2D arte : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mascara : filter_linear_mipmap;
uniform sampler2D escrito : source_color, filter_linear;
// Pedaço de `escrito` que é desta carta. Sem largura, a carta não tem texto.
uniform vec4 recorte = vec4(0.0);
uniform vec3 cor_brilho : source_color = vec3(1.0);
uniform bool reflete = false;
uniform float venceu = 0.0;
uniform float apagado = 0.0;
// Perto dos olhos a carta tem de ser lida: as cores são as dela, sem a luz da mesa.
uniform float na_mao = 0.0;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(arte, UV);
	if (c.a < 0.04) discard;
	if (recorte.z > 0.0) {
		// A textura do texto é desenhada na hora e não tem mipmap: lê vários pontos dentro do pixel.
		vec4 t = vec4(0.0);
		for (int i = 0; i < 12; i++) {
			vec2 p = UV + dFdx(UV) * (float(i % 3) / 3.0 - 0.333) + dFdy(UV) * (float(i / 3) / 4.0 - 0.375);
			t += texture(escrito, recorte.xy + p * recorte.zw) / 12.0;
		}
		c.rgb = mix(c.rgb, t.rgb / max(t.a, 0.01), t.a);
	}
	// A luz da mesa soma mais que 1, e sem isto o papel de cordel estourava no branco.
	c.rgb *= 0.70;
	ALBEDO = c.rgb * (1.0 - 0.5 * apagado);
	ALPHA = c.a;
	EMISSION = vec3(1.0, 0.72, 0.18) * c.rgb * venceu;
	if (reflete) EMISSION += cor_brilho * faixa(UV, varrer(TIME)) * texture(mascara, UV).a * 0.6 * (1.0 - apagado);
	EMISSION = mix(EMISSION, c.rgb / 0.70 * (1.0 - 0.6 * apagado), na_mao);
	ALBEDO *= 1.0 - na_mao;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1 * (1.0 - na_mao);
	facho = luz_do_facho(mundo);
}

void light() {
	DIFFUSE_LIGHT += macia(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR / PI * facho;
}
