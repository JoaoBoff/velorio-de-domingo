class_name Carta
extends Control
## Uma carta do pacote (arte/mamulengo/cartas/ESTETICA-CARTAS.md): a imagem pronta, o texto escrito pelo
## jogo e os efeitos de cartas/index.html. `size` é o corpo da carta; chifres, sol, fitas e franja passam dele.

const LAYOUT := preload("res://cartas/cartas.json")
const FONTE := preload("res://fontes/zilla-slab.woff2")
## A ordem é a dos níveis do servidor.
const NIVEIS := ["comum", "rara", "unica", "lendaria"]
const ARTES := {
	"pergunta": preload("res://cartas/pergunta.png"),
	"comum": preload("res://cartas/comum.png"),
	"rara": preload("res://cartas/rara.png"),
	"unica": preload("res://cartas/unica.png"),
	"lendaria": preload("res://cartas/lendaria.png"),
}
const MASCARAS := {
	"rara": preload("res://cartas/brilho-rara.png"),
	"unica": preload("res://cartas/brilho-unica.png"),
	"lendaria": preload("res://cartas/brilho-lendaria.png"),
}
const VERSOS := {"pergunta": preload("res://cartas/verso-pergunta.png"), "resposta": preload("res://cartas/verso-resposta.png")}
const IMAGEM := Vector2(1080, 1512)
const CORPO := Rect2(90, 126, 900, 1260)
const ENTRELINHA := 1.12
const DOURADO := Color("fff3c4")

var nome := "comum"
## Mostra só o texto, para a carta da mesa 3D, que desenha a imagem por conta própria.
var so_texto := false
## Para onde a carta está virada: 0 é a frente e PI é o verso.
var volta := 0.0:
	set(v):
		volta = v
		_girar()
var acesa := false
## Cada carta reflete no seu tempo.
var fase := 0.0
## Trechos do texto: [texto, cor ou null].
var trechos := []
## A foto da carta, quando tem.
var foto: Control

var _inclina := Vector2.ZERO
var _inclina_alvo := Vector2.ZERO
var _passa := 1.2
var _solto := 1.0
var _mexe := false
var _arte: Control
var _escrita: Control
var _raios: ColorRect
var _graos := []
var _po: Control


static func nome_de(pergunta: bool, nivel: int) -> String:
	return "pergunta" if pergunta else NIVEIS[nivel]


static func dados_de(qual: String) -> Dictionary:
	return LAYOUT.data.cartas[qual]


func _init(qual: String, corpo: Vector2, texto: Variant = "", virada := false) -> void:
	nome = qual
	trechos = texto if texto is Array else [[texto, null]]
	custom_minimum_size = corpo
	size = corpo
	mouse_filter = MOUSE_FILTER_IGNORE
	volta = PI if virada else 0.0


func _ready() -> void:
	var escala := custom_minimum_size.x / CORPO.size.x
	var info := dados_de(nome)
	var tem_raios: bool = info.get("efeito", "") == "resplendor"
	if not so_texto:
		if tem_raios:
			_raios = ColorRect.new()
			_raios.mouse_filter = MOUSE_FILTER_IGNORE
			_raios.material = ShaderMaterial.new()
			_raios.material.shader = preload("res://sombreadores/raios.gdshader")
			_raios.size = Vector2.ONE * IMAGEM.x * 1.7 * escala
			_raios.position = (_ponto(info.centro) - CORPO.position) * escala - _raios.size / 2
			add_child(_raios)
		_arte = Control.new()
		_arte.mouse_filter = MOUSE_FILTER_IGNORE
		_arte.position = -CORPO.position * escala
		_arte.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_arte.material = _material(preload("res://sombreadores/carta_arte.gdshader"), _arte.position)
		_arte.draw.connect(_desenhar_arte.bind(IMAGEM * escala))
		if MASCARAS.has(nome):
			_arte.material.set_shader_parameter("reflete", true)
			_arte.material.set_shader_parameter("mascara", MASCARAS[nome])
			_arte.material.set_shader_parameter("cor_brilho", DOURADO if tem_raios else Color.WHITE)
		if info.has("pontos"):
			var pontos := PackedVector2Array(info.pontos.map(_ponto))
			_arte.material.set_shader_parameter("pontos", pontos)
			_arte.material.set_shader_parameter("quantos", pontos.size())
		_arte.material.set_shader_parameter("fase", fase)
		_arte.material.set_shader_parameter("aceso", 1.0 if acesa else 0.0)
		add_child(_arte)
	var caixa := Rect2((Vector2(info.texto[0], info.texto[1]) - CORPO.position) * escala, Vector2(info.texto[2], info.texto[3]) * escala)
	if foto:
		var com_texto: bool = trechos.any(func(t: Array) -> bool: return t[0] != "")
		foto.position = caixa.position
		foto.size = Vector2(caixa.size.x, caixa.size.y * (0.64 if com_texto else 1.0))
		foto.material = _material(preload("res://sombreadores/carta_escrita.gdshader"), foto.position)
		add_child(foto)
		caixa = caixa.grow_side(SIDE_TOP, -caixa.size.y * 0.68)
	_escrita = Control.new()
	_escrita.mouse_filter = MOUSE_FILTER_IGNORE
	_escrita.position = caixa.position
	_escrita.size = caixa.size
	_escrita.material = _material(preload("res://sombreadores/carta_escrita.gdshader"), caixa.position)
	_escrita.draw.connect(_desenhar_texto.bind(caixa.size, info.tamanho * escala, Color(info.cor)))
	add_child(_escrita)
	if tem_raios and not so_texto:
		for i in 34:
			_graos.append({"x": randf_range(40, 500), "y": randf() * 756, "r": randf_range(1, 3.6), "v": randf_range(12, 42), "f": randf() * TAU})
		_po = Control.new()
		_po.mouse_filter = MOUSE_FILTER_IGNORE
		_po.position = -CORPO.position * escala
		_po.draw.connect(_desenhar_po.bind(escala * 2.0))
		add_child(_po)
	_girar()
	set_process(_po != null)


static func _ponto(p: Array) -> Vector2:
	return Vector2(p[0], p[1])


func _material(sombreador: Shader, canto: Vector2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sombreador
	m.set_shader_parameter("onde", canto - custom_minimum_size / 2)
	m.set_shader_parameter("longe", custom_minimum_size.x * IMAGEM.x / CORPO.size.x * 1100.0 / 330.0)
	return m


## Meia volta no eixo vertical.
func virar(para_o_verso: bool, espera := 0.0) -> Tween:
	var t := create_tween()
	t.tween_interval(espera)
	t.tween_property(self, "volta", PI if para_o_verso else 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return t


## Põe o resplendor atrás de tudo que está na tela, e não só desta carta.
func raios_no_fundo() -> void:
	ready.connect(func() -> void:
		if _raios:
			_raios.z_index = -1)


## O ponteiro em cima da carta, de (0, 0) a (1, 1).
func inclinar(p: Vector2) -> void:
	_inclina_alvo = Vector2(deg_to_rad((0.5 - p.y) * 12.0), deg_to_rad((p.x - 0.5) * 16.0))
	_passa = 1.1 - p.x * 1.2
	_solto = 0.0
	_mexe = true
	set_process(true)


func endireitar() -> void:
	_inclina_alvo = Vector2.ZERO
	_solto = 1.0
	_mexe = true
	set_process(true)


func _process(d: float) -> void:
	if _mexe:
		_inclina = _inclina.lerp(_inclina_alvo, 1.0 - exp(-9.0 * d))
		if _inclina.distance_to(_inclina_alvo) < 0.0005:
			_inclina = _inclina_alvo
			_mexe = false
			set_process(_po != null)
		_girar()
	if _po:
		for g in _graos:
			g.y -= g.v * d
			g.f += d * 2.0
			if g.y < -5:
				g.y = 760.0
		_po.queue_redraw()


func _girar() -> void:
	if not _escrita:
		return
	var giro := _inclina + Vector2(0, volta)
	var costas := cos(giro.y) < 0.0
	for c: Control in [_arte, _escrita, foto]:
		if c:
			c.material.set_shader_parameter("giro", giro)
	_escrita.visible = not costas
	if foto:
		foto.visible = not costas
	if _po:
		_po.visible = not costas
	if _raios:
		_raios.modulate.a = clampf(1.0 - volta / (PI / 2), 0.0, 1.0)
	if _arte:
		_arte.material.set_shader_parameter("ponteiro", _passa)
		_arte.material.set_shader_parameter("solto", _solto)
		if costas != _arte.get_meta("costas", false):
			_arte.set_meta("costas", costas)
			_arte.material.set_shader_parameter("costas", costas)
			_arte.queue_redraw()


## A imagem vai numa grade, porque com dois triângulos só ela entortaria ao virar.
func _desenhar_arte(tam: Vector2) -> void:
	const N := Vector2i(8, 10)
	var pontos := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for y in N.y + 1:
		for x in N.x + 1:
			uvs.append(Vector2(x, y) / Vector2(N))
			pontos.append(uvs[-1] * tam)
			if x < N.x and y < N.y:
				var i := y * (N.x + 1) + x
				indices.append_array([i, i + 1, i + N.x + 2, i, i + N.x + 2, i + N.x + 1])
	var textura: Texture2D = ARTES[nome]
	if _arte.get_meta("costas", false):
		textura = VERSOS["pergunta" if nome == "pergunta" else "resposta"]
	# Sem isto, o Godot some com a imagem quando ela encosta na beira da tela.
	RenderingServer.canvas_item_set_custom_rect(_arte.get_canvas_item(), true, Rect2(Vector2.ZERO, tam))
	RenderingServer.canvas_item_add_triangle_array(_arte.get_canvas_item(), indices, pontos, PackedColorArray([Color.WHITE]), uvs, PackedInt32Array(), PackedFloat32Array(), textura.get_rid())


func _desenhar_po(escala: float) -> void:
	for g in _graos:
		var c := Color("ffe08a", 0.35 + 0.55 * absf(sin(g.f)))
		var p := Vector2(g.x + sin(g.f) * 8.0, g.y) * escala
		_po.draw_circle(p, (g.r + 4.0) * escala, Color(1.0, 0.70, 0.0, c.a * 0.10), true, -1.0, true)
		_po.draw_circle(p, (g.r + 1.5) * escala, Color(1.0, 0.70, 0.0, c.a * 0.25), true, -1.0, true)
		_po.draw_circle(p, g.r * escala, c, true, -1.0, true)


# --- Texto: centralizado, na maior letra que cabe na caixa -------------------

func _desenhar_texto(caixa: Vector2, maximo: float, cor: Color) -> void:
	# Cada palavra é [texto, cor, sem espaço antes, presa à anterior (como um ponto final)].
	var palavras := []
	var cola := true
	for t in trechos:
		var texto: String = t[0].replace("\n", " ").replace("-", "- \u200b")
		for parte in texto.split(" "):
			if parte != "":
				palavras.append([parte.trim_prefix("\u200b"), t[1] if t[1] else cor, cola or parte.begins_with("\u200b"), cola])
			cola = false
		cola = not texto.ends_with(" ")
	if palavras.is_empty():
		return
	var letra := int(maximo)
	var linhas := _quebrar(palavras, caixa.x, letra)
	while letra > 6 and (linhas.is_empty() or linhas.size() * letra * ENTRELINHA > caixa.y):
		letra -= 1
		linhas = _quebrar(palavras, caixa.x, letra)
	if linhas.is_empty():
		linhas = _quebrar(palavras, INF, letra)
	# Linhas de larguras parecidas, com o mesmo número de linhas.
	var menor := 0.0
	var maior := caixa.x
	for i in 9:
		var meio := (menor + maior) / 2
		var l := _quebrar(palavras, meio, letra)
		if l.is_empty() or l.size() > linhas.size():
			menor = meio
		else:
			maior = meio
			linhas = l
	var passo := letra * ENTRELINHA
	var y := (caixa.y - linhas.size() * passo) / 2 + (passo - FONTE.get_height(letra)) / 2 + FONTE.get_ascent(letra)
	for l in linhas:
		var x: float = (caixa.x - l.largura) / 2
		for p in l.palavras:
			_escrita.draw_string(FONTE, Vector2(x + p[1], y), p[0][0], HORIZONTAL_ALIGNMENT_LEFT, -1, letra, p[0][1])
		y += passo


## Devolve vazio quando alguma palavra não cabe na largura.
func _quebrar(palavras: Array, largura: float, letra: int) -> Array:
	var espaco := FONTE.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, letra).x
	var linhas := []
	for p in palavras:
		var w := FONTE.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letra).x
		if w > largura:
			return []
		var vao := 0.0 if p[2] else espaco
		if linhas.is_empty() or linhas[-1].largura + vao + w > largura:
			var junto: Variant = null
			if p[3] and not linhas.is_empty() and linhas[-1].palavras.size() > 1:
				junto = linhas[-1].palavras.pop_back()
				linhas[-1].largura = linhas[-1].palavras[-1][2]
			linhas.append({"largura": 0.0, "palavras": []})
			vao = 0.0
			if junto:
				var wj := FONTE.get_string_size(junto[0][0], HORIZONTAL_ALIGNMENT_LEFT, -1, letra).x
				if wj + w > largura:
					return []
				linhas[-1].palavras.append([junto[0], 0.0, wj])
				linhas[-1].largura = wj
		linhas[-1].palavras.append([p, linhas[-1].largura + vao, linhas[-1].largura + vao + w])
		linhas[-1].largura += vao + w
	return linhas
