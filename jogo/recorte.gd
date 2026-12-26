@tool
class_name Recorte
extends StyleBox
## Papel recortado à mão: um retângulo de cantos macios e bordas levemente tortas.
## O mesmo tamanho dá sempre o mesmo recorte, então nada treme quando a tela é refeita.

var cor := Color.WHITE
var raio := 14.0
var torto := 1.6
var sombra := 0.28
var contorno := Color.TRANSPARENT
var grossura := 0.0


static func novo(c: Color, r := 14.0, margem := 14.0, tortura := 1.6, forca_sombra := 0.28) -> Recorte:
	var s := Recorte.new()
	s.cor = c
	s.raio = r
	s.torto = tortura
	s.sombra = forca_sombra
	s.set_content_margin_all(margem)
	return s


func _forma(rect: Rect2) -> PackedVector2Array:
	var r := minf(raio, minf(rect.size.x, rect.size.y) / 2)
	var pontos := PackedVector2Array()
	var fase := rect.size.x * 0.37 + rect.size.y * 0.73
	var cantos := [rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r), rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)]
	for c in 4:
		var de := PI + c * PI / 2
		for i in 7:
			pontos.append(cantos[c] + Vector2.from_angle(de + PI / 2 * i / 6.0) * r)
		# Pontos no meio de cada lado, para a borda poder ondular.
		var a: Vector2 = pontos[-1]
		var b: Vector2 = cantos[(c + 1) % 4] + Vector2.from_angle(de + PI / 2) * r
		var n := int(a.distance_to(b) / 14.0)
		for i in range(1, n):
			pontos.append(a.lerp(b, float(i) / n))
	var centro := rect.get_center()
	for i in pontos.size():
		var p := pontos[i]
		var onda := sin(p.x * 0.021 + p.y * 0.034 + fase) + 0.55 * sin(p.x * 0.057 - p.y * 0.049 + fase * 1.7)
		pontos[i] = p + (p - centro).sign() * onda * torto * 0.65
	return pontos


func _draw(destino: RID, rect: Rect2) -> void:
	if rect.size.x < 2 or rect.size.y < 2:
		return
	var forma := _forma(rect)
	if sombra > 0.0:
		for i in 3:
			_pintar(destino, Transform2D(0, Vector2(1.5, 2.0 + i * 2.0)) * forma, Color(0.09, 0.06, 0.10, sombra / 3.0))
	_pintar(destino, forma, cor)
	if grossura > 0.0:
		_linha(destino, forma, contorno, grossura)


func _pintar(destino: RID, forma: PackedVector2Array, c: Color) -> void:
	# Leque a partir do meio: a triangulação automática falha quando dois cantos se encostam.
	var pontos := forma.duplicate()
	var meio := Vector2.ZERO
	for p in forma:
		meio += p / forma.size()
	pontos.append(meio)
	var indices := PackedInt32Array()
	for i in forma.size():
		indices.append_array([i, (i + 1) % forma.size(), forma.size()])
	var cores := PackedColorArray()
	cores.resize(pontos.size())
	cores.fill(c)
	RenderingServer.canvas_item_add_triangle_array(destino, indices, pontos, cores)
	if c.a >= 1.0:
		_linha(destino, forma, c, 1.0)


func _linha(destino: RID, forma: PackedVector2Array, c: Color, largura: float) -> void:
	var volta := forma.duplicate()
	volta.append(forma[0])
	RenderingServer.canvas_item_add_polyline(destino, volta, PackedColorArray([c]), largura, true)
