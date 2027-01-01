// A carta inclina e vira em torno do próprio meio, com a perspectiva de cartas/index.html.
uniform vec2 giro = vec2(0.0);
// Distância do canto desta peça ao meio da carta, e do olho à carta.
uniform vec2 onde = vec2(0.0);
uniform float longe = 700.0;

vec2 virar(vec2 v) {
	vec3 p = vec3(v + onde, 0.0);
	p = vec3(p.x * cos(giro.y), p.y, -p.x * sin(giro.y));
	p = vec3(p.x, p.y * cos(giro.x) - p.z * sin(giro.x), p.y * sin(giro.x) + p.z * cos(giro.x));
	return p.xy * longe / (longe - p.z) - onde;
}
