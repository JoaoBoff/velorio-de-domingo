class_name Roleta
extends Control
## Roleta que abre a rodada: gira, para na regra que o servidor sorteou e some sozinha.
## Um toque pula o giro; outro toque fecha.

signal acabou

const GIRO := 3.6
const LEITURA := 3.2
const VOLTAS := 5
const TINTA := Color("1f1a20")
const PAPEL := Color("fbfaf6")
const CERVEJA := Color("ffc233")
const CORES := [Color("c2402a"), Color("fbfaf6"), Color("285a86")]
const FONTE := preload("res://fontes/sansita.woff2")

var regras: Array
var sorteada := 0
var angulo := 0.0:
	set(v):
		angulo = v
		queue_redraw()
var _parou := false
var _giro: Tween
var _texto: VBoxContainer
var _nome: Label
var _detalhe: Label


func _init(lista: Array, id: String) -> void:
	regras = lista
	for i in regras.size():
		if regras[i].id == id:
			sorteada = i


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_texto = VBoxContainer.new()
	_texto.mouse_filter = MOUSE_FILTER_IGNORE
	_texto.add_theme_constant_override("separation", 6)
	add_child(_texto)
	_nome = _rotulo("Que regra vai ser?", 32, CERVEJA)
	_nome.add_theme_font_override("font", FONTE)
	_detalhe = _rotulo("", 19, PAPEL)
	resized.connect(_arrumar)
	_arrumar()
	# O ponteiro fica em cima. O desvio dentro da fatia evita parar sempre no meio dela.
	var fatia := TAU / regras.size()
	var destino := -PI / 2 - (sorteada + 0.5 + randf_range(-0.35, 0.35)) * fatia
	angulo = destino - VOLTAS * TAU - randf() * TAU
	_giro = create_tween()
	_giro.tween_property(self, "angulo", destino, GIRO).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_giro.tween_callback(_parar)


func _rotulo(t: String, tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", TINTA)
	l.add_theme_constant_override("outline_size", 8)
	_texto.add_child(l)
	return l


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _parou:
			_fechar()
		else:
			_giro.custom_step(GIRO)


func _parar() -> void:
	_parou = true
	_nome.text = regras[sorteada].nome
	_detalhe.text = regras[sorteada].texto
	queue_redraw()
	get_tree().create_timer(LEITURA).timeout.connect(_fechar)


func _fechar() -> void:
	if is_queued_for_deletion():
		return
	acabou.emit()
	queue_free()


func _raio() -> float:
	return minf(size.x * 0.44, (size.y - 190) * 0.48)


func _centro() -> Vector2:
	return Vector2(size.x / 2, 30 + _raio() + maxf(0, (size.y - 190 - 2 * _raio()) / 2))


func _arrumar() -> void:
	var largura := minf(size.x - 32, 620)
	_texto.position = Vector2((size.x - largura) / 2, _centro().y + _raio() + 18)
	_texto.size = Vector2(largura, 0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.07, 0.11, 0.88))
	var c := _centro()
	var r := _raio()
	var n := regras.size()
	var fatia := TAU / n
	draw_circle(c + Vector2(3, 9), r + 11, Color(0.05, 0.03, 0.06, 0.45), true, -1, true)
	draw_circle(c, r + 9, TINTA, true, -1, true)
	for i in n:
		# Com três cores, a última fatia pode encostar na primeira com a mesma cor.
		var k := 1 if i == n - 1 and i % 3 == 0 else i % 3
		var cor: Color = CORES[k]
		if _parou and i != sorteada:
			cor = cor.darkened(0.55)
		var pontos := PackedVector2Array([c])
		for p in 13:
			pontos.append(c + Vector2.from_angle(angulo + (i + p / 12.0) * fatia) * r)
		draw_colored_polygon(pontos, cor)
	var maximo := r * 0.68
	for i in n:
		var k := 1 if i == n - 1 and i % 3 == 0 else i % 3
		var nome: String = regras[i].nome
		var tam := 17
		while tam > 9 and FONTE.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > maximo:
			tam -= 1
		var w := FONTE.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		draw_set_transform(c, angulo + (i + 0.5) * fatia)
		draw_string(FONTE, Vector2(r - 22 - w, tam * 0.36), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, TINTA if k == 1 else PAPEL)
	draw_set_transform(Vector2.ZERO)
	draw_circle(c, r * 0.17, TINTA, true, -1, true)
	draw_circle(c, r * 0.11, CERVEJA, true, -1, true)
	var topo := c + Vector2(0, -r)
	draw_colored_polygon([topo + Vector2(-17, -20), topo + Vector2(17, -20), topo + Vector2(0, 14)], TINTA)
	draw_colored_polygon([topo + Vector2(-12, -17), topo + Vector2(12, -17), topo + Vector2(0, 8)], PAPEL)
