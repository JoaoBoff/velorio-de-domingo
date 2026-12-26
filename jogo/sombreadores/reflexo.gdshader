shader_type canvas_item;
// Uma faixa de luz que atravessa a carta lendária de tempos em tempos.

void fragment() {
	float passa = fract(TIME * 0.28) * 4.0 - 0.6;
	float d = abs(UV.x + UV.y * 0.45 - passa);
	COLOR = vec4(1.0, 0.98, 0.86, 0.55 * smoothstep(0.22, 0.0, d));
}
