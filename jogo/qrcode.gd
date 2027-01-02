class_name QrCode
extends Control
## Desenha o QR code que o servidor mandou, em linhas de 0 e 1, com a margem branca que os leitores pedem.

const MARGEM := 3
var linhas: Array


func _init(dados: Array, lado: float) -> void:
	linhas = dados
	custom_minimum_size = Vector2.ONE * lado
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var n := linhas.size()
	if n == 0:
		return
	# Cada quadradinho tem um número inteiro de pontos, para não aparecer risco entre eles.
	var p := floorf(minf(size.x, size.y) / (n + MARGEM * 2))
	var canto := ((size - Vector2.ONE * p * n) / 2).floor()
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
	for y in n:
		var x := 0
		while x < n:
			var de := x
			while x < n and linhas[y][x] == "1":
				x += 1
			if x > de:
				draw_rect(Rect2(canto + Vector2(de, y) * p, Vector2((x - de) * p, p)), Color("231a1c"))
			x += 1
