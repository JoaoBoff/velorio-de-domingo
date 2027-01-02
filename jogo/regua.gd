class_name Regua
extends Control
## Régua de volume: um trilho na madeira e um botão do kit. Se passar de 1, a marca do meio é o volume normal.

signal mudou(valor: float)

const BOTAO := Vector2(26, 34)

var valor := 1.0
var maximo := 1.0
## Uma luz por cima do trilho, de 0 a 1: o som do microfone.
var luz := 0.0:
	set(x):
		if absf(x - luz) > 0.005:
			luz = x
			queue_redraw()
var _puxando := false
var _fundo := StyleBoxFlat.new()


func _init(x := 1.0, ate := 1.0) -> void:
	valor = x
	maximo = ate
	custom_minimum_size = Vector2(90, 42)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_fundo.set_corner_radius_all(6)


func _draw() -> void:
	var y := size.y / 2
	var l := size.x - BOTAO.x
	var x := BOTAO.x / 2 + l * clampf(valor / maximo, 0, 1)
	_trilho(0, size.x, y, Color(0.07, 0.03, 0.05, 0.75))
	_trilho(0, x, y, Color("efb62c"))
	if luz > 0.0:
		_trilho(0, size.x * minf(1.0, luz), y, Color("6fb85a"))
	if maximo > 1.0:
		draw_rect(Rect2(BOTAO.x / 2 + l / maximo - 1, y - 11, 2, 22), Color("dcc39c"))
	draw_style_box(Placa.nova("creme", 4, 0.3, 0.5), Rect2(Vector2(x - BOTAO.x / 2, y - BOTAO.y / 2), BOTAO))


func _trilho(de: float, ate: float, y: float, cor: Color) -> void:
	_fundo.bg_color = cor
	draw_style_box(_fundo, Rect2(de, y - 6, maxf(12, ate - de), 12))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_puxando = e.pressed
		if e.pressed:
			_por(e.position.x)
		accept_event()
	elif e is InputEventMouseMotion and _puxando:
		_por(e.position.x)
		accept_event()


func _por(x: float) -> void:
	var novo := clampf((x - BOTAO.x / 2) / (size.x - BOTAO.x), 0, 1) * maximo
	# Perto do normal, encaixa no normal.
	if maximo > 1.0 and absf(novo - 1.0) < 0.05:
		novo = 1.0
	novo = snappedf(novo, 0.01)
	if novo != valor:
		valor = novo
		queue_redraw()
		mudou.emit(valor)
