shader_type canvas_item;
// Fundo da animação de carta que subiu de nível: escurece a mesa, acende um halo liso e dá um clarão.
uniform vec3 cor : source_color = vec3(1.0, 0.7, 0.2);
uniform vec2 tamanho = vec2(1100.0, 680.0);
uniform float halo = 0.0;
uniform float clarao = 0.0;

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.46)) * tamanho / min(tamanho.x, tamanho.y);
	float luz = 1.0 - (1.0 - 0.5 * min(halo, 1.5) * exp(-dot(p, p) * 3.2)) * (1.0 - 0.8 * clarao * exp(-dot(p, p) * 1.6));
	COLOR = vec4(mix(vec3(0.06, 0.03, 0.06), mix(cor, vec3(1.0), clarao * 0.6), luz), max(0.84 * smoothstep(0.0, 0.6, halo), luz));
}
