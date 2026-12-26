class_name Subida
extends Control
## Animação de quando uma carta vira épica ou lendária: ela gira no meio da tela, estoura em luz e mostra o nível novo.
## Some sozinha; um toque fecha antes.

const FONTE := preload("res://fontes/sansita.woff2")
const ESTOURO := preload("res://sombreadores/estouro.gdshader")
const ESPERA := 1.1
const LEITURA := 2.6

var _antes: Control
var _depois: Control
var _carta: Control
var _titulo: Label
var _luz: ShaderMaterial


## antes e depois são a mesma carta, já desenhada em cada nível.
func _init(antes: Control, depois: Control, titulo: String, cor: Color) -> void:
	_antes = antes
	_depois = depois
	_luz = ShaderMaterial.new()
	_luz.shader = ESTOURO
	_luz.set_shader_parameter("cor", cor)
	_titulo = Label.new()
	_titulo.text = titulo
	_titulo.add_theme_color_override("font_color", cor.lightened(0.45))


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	var fundo := ColorRect.new()
	fundo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fundo.mouse_filter = MOUSE_FILTER_IGNORE
	fundo.material = _luz
	add_child(fundo)
	_carta = Control.new()
	_carta.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_carta)
	for f: Control in [_antes, _depois]:
		_carta.add_child(f)
	# Transparente em vez de escondida: escondida, ela não calcularia as linhas do texto.
	_depois.modulate.a = 0.0
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo.mouse_filter = MOUSE_FILTER_IGNORE
	_titulo.add_theme_font_override("font", FONTE)
	_titulo.add_theme_font_size_override("font_size", 40)
	_titulo.add_theme_color_override("font_outline_color", Color("1f0d12"))
	_titulo.add_theme_constant_override("outline_size", 12)
	_titulo.modulate.a = 0.0
	add_child(_titulo)
	resized.connect(_arrumar)
	_arrumar()

	# Primeiro a mesa vê quem ganhou; só depois a carta vem para a frente.
	var t := create_tween()
	t.tween_interval(ESPERA)
	t.tween_callback(_aparecer)
	t.tween_property(self, "modulate:a", 1.0, 0.2)
	t.parallel().tween_method(_por.bind("raios"), 0.0, 0.6, 0.5)
	_carta.scale = Vector2.ONE * 0.3
	t.parallel().tween_property(_carta, "scale", Vector2.ONE * 0.92, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Treme juntando força.
	for i in 7:
		t.tween_property(_carta, "rotation", (0.012 + i * 0.006) * (1 if i % 2 == 0 else -1), 0.05)
	t.tween_property(_carta, "scale:x", 0.0, 0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_virar)
	t.tween_property(_carta, "scale", Vector2.ONE * 1.12, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_carta, "rotation", 0.0, 0.2)
	t.parallel().tween_property(_titulo, "modulate:a", 1.0, 0.25)
	t.tween_property(_carta, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_SINE)
	t.tween_interval(LEITURA)
	t.tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_callback(queue_free)


func _aparecer() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	# Só agora o texto já quebrou as linhas; antes disso ele esticaria a carta.
	for f: Control in [_antes, _depois]:
		f.size = f.custom_minimum_size
		f.position = -f.size / 2


func _por(valor: float, nome: String) -> void:
	_luz.set_shader_parameter(nome, valor)


func _virar() -> void:
	_antes.visible = false
	_depois.modulate.a = 1.0
	var t := create_tween().set_parallel()
	t.tween_method(_por.bind("clarao"), 0.9, 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_method(_por.bind("voo"), 0.002, 1.0, 1.8)
	t.tween_method(_por.bind("raios"), 1.5, 1.0, 1.2)


func _arrumar() -> void:
	_carta.position = Vector2(size.x / 2, size.y * 0.46)
	_luz.set_shader_parameter("tamanho", size)
	_titulo.position = Vector2(0, _carta.position.y + _depois.custom_minimum_size.y / 2 + 42)
	_titulo.size.x = size.x


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		queue_free()
