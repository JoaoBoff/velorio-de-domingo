class_name BotaoSom
extends Button
## Alto-falante que troca entre normal, baixo e mudo. Fica ao lado de "Sair".

const TINTA := Color("1f1a20")
const PAPEL := Color("fbfaf6")


func _init() -> void:
	custom_minimum_size = Vector2(50, 50)
	size_flags_vertical = SIZE_SHRINK_CENTER
	focus_mode = FOCUS_NONE
	tooltip_text = "Som"


func _draw() -> void:
	var c := size / 2 - Vector2(4, 0)
	draw_colored_polygon([c + Vector2(-10, -5), c + Vector2(-4, -5), c + Vector2(4, -12), c + Vector2(4, 12), c + Vector2(-4, 5), c + Vector2(-10, 5)], PAPEL)
	if Som.nivel == 0:
		draw_line(c + Vector2(9, -6), c + Vector2(20, 6), PAPEL, 3.0, true)
		draw_line(c + Vector2(20, -6), c + Vector2(9, 6), PAPEL, 3.0, true)
	for i in Som.nivel:
		draw_arc(c + Vector2(4, 0), 8.0 + i * 6.0, -0.85, 0.85, 14, PAPEL, 3.0, true)
