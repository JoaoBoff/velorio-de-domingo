// O resplendor da lendária: raios de 6 graus a cada 18, esmaecendo, uma volta a cada 38 s.
float resplendor(vec2 uv, float tempo) {
	vec2 p = (uv - 0.5) * 2.0;
	float r = length(p);
	float grau = degrees(atan(p.x, -p.y)) - tempo * 360.0 / 38.0;
	float no_raio = abs(mod(grau - 3.0 + 9.0, 18.0) - 9.0) - 3.0;
	float macio = 0.35 / max(r, 0.05);
	return (1.0 - smoothstep(-macio, macio, no_raio)) * (1.0 - smoothstep(0.25, 0.78, r)) * 0.333;
}
