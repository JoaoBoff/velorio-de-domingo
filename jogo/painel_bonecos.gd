class_name PainelBonecos
extends Janela
## Todos os personagens de uma vez: a pessoa toca no que quer e já fica com ele. Na sala, mostra quem já tem dono.

const LADO := 92.0

var _vistos := []


func _init(principal: Control) -> void:
	super(principal, "Quem tu vai ser?", 700.0)


static func retrato(qual: int) -> Texture2D:
	return load("res://retratos/%s.webp" % Figuras.TODAS[qual].arquivo)


## Quem está com cada boneco: número -> jogador.
func _donos() -> Dictionary:
	var d := {}
	for j: Dictionary in jogo.estado.get("jogadores", []):
		d[int(j.figura)] = j
	return d


func _situacao() -> Array:
	return [jogo.retrato, int(jogo.minhas.figura)] + jogo.estado.get("jogadores", []).map(func(j: Dictionary) -> Array: return [j.id, j.figura])


func _process(d: float) -> void:
	super(d)
	# A partida começou com o painel aberto: não dá mais para trocar.
	if not jogo.estado.is_empty() and jogo.estado.fase != "lobby":
		queue_free()
	elif _vistos != _situacao():
		remontar()


func montar() -> void:
	_vistos = _situacao()
	var donos := _donos()
	var g := GridContainer.new()
	g.columns = 3 if jogo.retrato else 5
	g.size_flags_horizontal = SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for i in Figuras.TODAS.size():
		var dono: Dictionary = donos.get(i, {})
		var meu: bool = dono.get("id") == jogo.estado.eu if not jogo.estado.is_empty() and not dono.is_empty() else jogo.estado.is_empty() and int(jogo.minhas.figura) == i
		var ocupado: bool = not dono.is_empty() and not meu and not dono.robo
		g.add_child(_ficha(i, meu, dono.nome if ocupado else "", ocupado))
	nota("Escolhe um. Os que têm nome já são de alguém." if not jogo.estado.is_empty() else "Se alguém da sala já estiver com ele, tu entra com o próximo livre.")


func _ficha(i: int, meu: bool, dono: String, ocupado: bool) -> Button:
	var b: Button = jogo._botao("", jogo._escolher_boneco.bind(i), false, not ocupado)
	jogo._vestir(b, "azul" if meu else "creme", 6)
	b.custom_minimum_size = Vector2(LADO, LADO + 42)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(queue_free)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 0)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 7)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(c)
	var t := TextureRect.new()
	t.texture = retrato(i)
	t.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = SIZE_EXPAND_FILL
	t.mouse_filter = MOUSE_FILTER_IGNORE
	if ocupado:
		t.modulate = Color(0.45, 0.42, 0.45, 0.75)
	c.add_child(t)
	var n: Label = jogo._texto(dono if ocupado else Figuras.TODAS[i].nome, 15, PAPEL if meu else TINTA)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.mouse_filter = MOUSE_FILTER_IGNORE
	c.add_child(n)
	return b
