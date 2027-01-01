shader_type canvas_item;
// O texto e a foto acompanham a inclinação da carta.
#include "res://sombreadores/vira.gdshaderinc"

void vertex() {
	VERTEX = virar(VERTEX);
}
