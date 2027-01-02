class_name Roleta
extends Control
## Abre a rodada: a roleta do palco gira, para na regra que o servidor sorteou e sobe de volta sozinha.
## Um toque pula o giro; outro toque fecha. Aqui ficam só o texto e o tempo; a roda é RodaDaSorte.

signal acabou

const GIRO := 3.6
const LEITURA := 3.2
const VOLTAS := 5
const TINTA := Color("1f1a20")
const PAPEL := Color("fbfaf6")
const CERVEJA := Color("ffc233")
const FONTE := preload("res://fontes/zilla-slab.woff2")

var regras: Array
var sorteada := 0
var mesa: Mesa
## A regra saiu do voto da plateia.
var votada := false
var _parou := false
var _fatia := 0
var _giro: Tween
var _texto: VBoxContainer
var _nome: Label
var _detalhe: Label


func _init(lista: Array, id: String, cena: Mesa, da_plateia := false) -> void:
	votada = da_plateia
	regras = lista
	mesa = cena
	for i in regras.size():
		if regras[i].id == id:
			sorteada = i


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_texto = VBoxContainer.new()
	_texto.mouse_filter = MOUSE_FILTER_IGNORE
	_texto.add_theme_constant_override("separation", 2)
	add_child(_texto)
	_nome = _rotulo("A plateia escolheu..." if votada else "Que regra vai ser?", 34, CERVEJA)
	_nome.add_theme_font_override("font", FONTE)
	_detalhe = _rotulo(" ", 20, PAPEL)
	resized.connect(_arrumar)
	_arrumar()
	mesa.descer_roleta(regras)
	# A seta fica em cima. O desvio dentro da fatia evita parar sempre no meio dela.
	var fatia := TAU / regras.size()
	var destino := -(sorteada + 0.5 + randf_range(-0.35, 0.35)) * fatia
	Som.tocar("tambor", 0.75, 0.0)
	_giro = create_tween()
	_giro.tween_method(_girar, destino - VOLTAS * TAU - randf() * TAU, destino, GIRO).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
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
	l.add_theme_constant_override("outline_size", 10)
	_texto.add_child(l)
	return l


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _parou:
			_fechar()
		else:
			_giro.custom_step(GIRO)


## Cada fatia que passa bate na seta.
func _girar(a: float) -> void:
	mesa.roleta.girar(a)
	var f := floori(a / (TAU / regras.size()))
	if f != _fatia:
		_fatia = f
		Som.tocar("tique_roda", 0.55, 0.04)


func _parar() -> void:
	_parou = true
	Som.parar("tambor")
	Som.tocar("roleta_para", 0.9)
	_nome.text = regras[sorteada].nome
	_detalhe.text = regras[sorteada].texto
	create_tween().tween_method(func(f: float) -> void: mesa.roleta.parar(sorteada, f), 0.0, 1.0, 0.3)
	get_tree().create_timer(LEITURA).timeout.connect(_fechar)


func _fechar() -> void:
	if is_queued_for_deletion():
		return
	acabou.emit()
	queue_free()


func _exit_tree() -> void:
	Som.parar("tambor")
	mesa.subir_roleta()


func _arrumar() -> void:
	var largura := minf(size.x - 32, 620)
	_texto.position = Vector2((size.x - largura) / 2, size.y - (150 if size.x > size.y else 210))
	_texto.size = Vector2(largura, 0)
	queue_redraw()


## Sombra embaixo, para o texto não brigar com a mesa.
func _draw() -> void:
	var alto := 260.0
	var de := Vector2(0, size.y - alto)
	var forte := Color(0.10, 0.07, 0.11, 0.92)
	draw_polygon([de, Vector2(size.x, de.y), size, Vector2(0, size.y)], [Color(forte, 0.0), Color(forte, 0.0), forte, forte])
