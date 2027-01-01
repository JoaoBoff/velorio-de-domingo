shader_type sky;
// O que os materiais do pacote refletem: uma sala neutra com luminárias, mais o tom de céu e de chão do guia.
// Só serve de luz; o fundo da cena é o circo.
uniform float forca = 0.38;

float painel(vec3 d, vec3 onde, float abre) {
	return smoothstep(abre, abre + 0.06, dot(d, normalize(onde)));
}

void sky() {
	vec3 d = EYEDIR;
	float alto = d.y * 0.5 + 0.5;
	vec3 c = vec3(mix(0.50, 0.78, alto));
	c += 4.0 * painel(d, vec3(0.1, 1.0, 0.1), 0.93);
	c += 5.0 * painel(d, vec3(-1.0, 0.45, 0.35), 0.955);
	c += 5.0 * painel(d, vec3(1.0, 0.5, -0.4), 0.965);
	c += 4.0 * painel(d, vec3(0.1, 0.35, 1.0), 0.97);
	vec3 meia = mix(vec3(0.042, 0.014, 0.029), vec3(0.58, 0.47, 1.0), alto) * 0.111;
	COLOR = c * forca + meia;
}
