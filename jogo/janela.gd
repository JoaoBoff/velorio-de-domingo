class_name Janela
extends ColorRect
## Um painel por cima da tela, que fecha no botão ou tocando fora. Quem herda preenche `v` em `montar`.
## Continua aberto quando a tela de trás muda.

const TINTA := Color("231a1c")
const PAPEL := Color("f6ecd6")
const CERVEJA := Color("efb62c")
const CLARO := Color("dcc39c")

static var aberta: Janela

var jogo: Control
var titulo := ""
var largura := 440.0
var v: VBoxContainer
var _folha: Control
var _rolo: ScrollContainer
var _pedido := false


func _init(principal: Control, frase: String, tamanho := 440.0) -> void:
	jogo = principal
	titulo = frase
	largura = tamanho


func _ready() -> void:
	if is_instance_valid(aberta):
		aberta.queue_free()
	aberta = self
	# Sem isto, o Esc iria para o campo de texto da tela de trás.
	get_viewport().gui_release_focus()
	color = Color(Teatro.FUNDO, 0.80)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var meio := CenterContainer.new()
	meio.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	meio.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(meio)
	var f: Array = jogo._folha(12)
	_folha = f[0]
	meio.add_child(_folha)
	f[1].add_child(jogo._texto(titulo, 32, CERVEJA, true))
	v = jogo._coluna(12)
	_rolo = jogo._rolar(v)
	f[1].add_child(_rolo)
	var fechar: Button = jogo._botao("Pronto", queue_free, false)
	f[1].add_child(fechar)
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			queue_free())
	montar()


func montar() -> void:
	pass


## Muda o conteúdo inteiro, mas só uma vez por quadro.
func remontar() -> void:
	if _pedido:
		return
	_pedido = true
	(func() -> void:
		_pedido = false
		if is_inside_tree():
			jogo._esvaziar(v)
			montar()).call_deferred()


func _process(_d: float) -> void:
	var tela := get_viewport_rect().size
	_folha.custom_minimum_size.x = minf(largura, tela.x - 24)
	_rolo.custom_minimum_size.y = minf(v.get_combined_minimum_size().y, tela.y - 230)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		accept_event()
		queue_free()


func titulinho(t: String) -> void:
	v.add_child(jogo._texto(t, 22, CERVEJA, true))


func nota(t: String) -> Label:
	var l: Label = jogo._texto(t, 15, CLARO)
	v.add_child(l)
	return l


## Botões lado a lado em que só um fica escolhido. itens: [[valor, nome], ...]
func escolha(itens: Array, atual: Variant, ao_mudar: Callable) -> void:
	var l: HBoxContainer = jogo._linha(8)
	for i: Array in itens:
		var b: Button = jogo._botao(i[1], ao_mudar.bind(i[0]), false)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 16)
		jogo._vestir(b, "azul" if i[0] == atual else "creme", 8)
		l.add_child(b)
	v.add_child(l)


## Uma régua com o nome de um lado e a porcentagem do outro.
func regua(nome: String, valor: float, maximo: float, ao_mudar: Callable) -> Regua:
	var l: HBoxContainer = jogo._linha(10)
	var t: Label = jogo._texto(nome, 17)
	t.custom_minimum_size.x = 112 if jogo.retrato else 138
	t.size_flags_horizontal = SIZE_SHRINK_BEGIN
	t.size_flags_vertical = SIZE_SHRINK_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_child(t)
	var r := Regua.new(valor, maximo)
	l.add_child(r)
	var n: Label = jogo._texto("", 16, CLARO)
	n.custom_minimum_size.x = 48
	n.size_flags_horizontal = SIZE_SHRINK_END
	n.size_flags_vertical = SIZE_SHRINK_CENTER
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_child(n)
	var escrever := func(x: float) -> void: n.text = "%d%%" % roundi(x * 100)
	escrever.call(valor)
	r.mudou.connect(func(x: float) -> void:
		escrever.call(x)
		ao_mudar.call(x))
	v.add_child(l)
	return r
