shader_type canvas_item;
// Um lado da carta do pacote: a sombra, a imagem, o reflexo e os espelhos que cintilam.
#include "res://sombreadores/vira.gdshaderinc"
#include "res://sombreadores/brilho.gdshaderinc"
uniform bool costas = false;
uniform bool reflete = false;
uniform sampler2D mascara : filter_linear_mipmap;
uniform vec4 cor_brilho : source_color = vec4(1.0);
// Onde o ponteiro segura o reflexo. Com solto em 1, ele passa sozinho.
uniform float ponteiro = 1.2;
uniform float solto = 1.0;
uniform float fase = 0.0;
uniform vec2 pontos[6];
uniform int quantos = 0;
// Carta marcada: a sombra vira um halo amarelo.
uniform float aceso = 0.0;

void vertex() {
	VERTEX = virar(VERTEX);
}

float estrela(vec2 uv, int i) {
	float t = fract((TIME + fase) / 2.6 - float(i) * 0.43 / 2.6);
	float f = t < 0.78 ? smoothstep(0.62, 0.78, t) : 1.0 - smoothstep(0.78, 1.0, t);
	float g = radians(45.0) * f;
	vec2 p = mat2(vec2(cos(g), -sin(g)), vec2(sin(g), cos(g))) * (uv * IMAGEM - pontos[i] + 8.0);
	p = abs(p) / (0.11 * IMAGEM.x * mix(0.2, 1.0, f));
	p = vec2(max(p.x, p.y), min(p.x, p.y));
	// Da ponta (0,5; 0) ao vão (0,06; 0,06).
	float fora = dot(p - vec2(0.5, 0.0), normalize(vec2(0.06, 0.44)));
	return 0.95 * f * (1.0 - smoothstep(-0.012, 0.012, fora));
}

void fragment() {
	vec2 uv = costas ? vec2(1.0 - UV.x, UV.y) : UV;
	vec4 c = texture(TEXTURE, uv);
	if (reflete && !costas) {
		float luz = faixa(uv, mix(ponteiro, varrer(TIME + fase), solto)) * texture(mascara, uv).a;
		c.rgb = 1.0 - (1.0 - c.rgb) * (1.0 - cor_brilho.rgb * luz);
		for (int i = 0; i < quantos; i++) {
			float e = estrela(uv, i);
			c = vec4(mix(c.rgb, vec3(1.0), e), max(c.a, e));
		}
	}
	float sombra = textureLod(TEXTURE, uv - vec2(0.0, 0.026), 4.5).a * 0.55;
	float halo = smoothstep(0.0, 0.55, textureLod(TEXTURE, uv, 4.5).a) * aceso;
	vec4 atras = vec4(vec3(1.0, 0.76, 0.20) * halo, max(sombra, halo));
	float a = c.a + atras.a * (1.0 - c.a);
	COLOR = vec4((c.rgb * c.a + atras.rgb * atras.a * (1.0 - c.a)) / max(a, 0.001), a);
}
