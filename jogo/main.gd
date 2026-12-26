extends Control
## Cliente do Velório de Domingo. O servidor manda o estado; aqui só se desenha.

const FUNDO := Color("0e332a")
const FUNDO_CLARO := Color("1b4a3d")
const TINTA := Color("1d1216")
const PAPEL := Color("fbf1dc")
const CERVEJA := Color("f5b82e")
const BRASA := Color("c8352b")
const APAGADO := Color("a9c2b6")
const ARQUIVO := "user://cartas.json"
const PASTA_IMAGENS := "user://imagens/"
const MAX_TEXTO := 140
const MAX_IMAGENS := 60
const FONTE_TITULO := preload("res://fontes/alfa.woff2")

var rede: Rede
var tela := "inicio"
var estado := {}
var selecao: Array[int] = []
## Perguntas são textos. Respostas são {"texto", "imagem"}, onde imagem é o hash do arquivo ou "".
var minhas := {"nome": "", "perguntas": [], "respostas": []}
var aba := "respostas"
var rascunho := {"respostas": "", "perguntas": ""}
var rascunho_imagem := ""
var rascunho_bytes := PackedByteArray()
## A carta que está sendo alterada, ou null quando é uma carta nova.
var editando: Variant = null
var codigo_digitado := ""
var conectado := false
var retrato := false
var _largura := 0.0

var palco: MarginContainer
var aviso: Label
var rolagem: ScrollContainer
var roleta: Roleta
var _aviso_ate := 0.0
# Partes do editor que mudam sem recriar o campo de texto.
var _ed_campo: LineEdit
var _ed_abas: HBoxContainer
var _ed_acoes: HBoxContainer
var _ed_previa: VBoxContainer
var _ed_lista: VBoxContainer
# Imagens
var _texturas := {}
var _esperando := {}
var _envios: Array[String] = []
var _tentativas := {}
var _enviando := false
var _pendente := false


func _ready() -> void:
	_carregar()
	var fundo := ColorRect.new()
	fundo.color = FUNDO
	fundo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fundo)
	palco = MarginContainer.new()
	palco.set_anchors_preset(PRESET_FULL_RECT)
	add_child(palco)
	aviso = Label.new()
	aviso.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	aviso.offset_top = -120
	aviso.offset_bottom = -76
	aviso.offset_left = 16
	aviso.offset_right = -16
	aviso.grow_vertical = GROW_DIRECTION_BEGIN
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.add_theme_stylebox_override("normal", _caixa(BRASA, 8, 12))
	aviso.add_theme_color_override("font_color", PAPEL)
	aviso.mouse_filter = MOUSE_FILTER_IGNORE
	aviso.visible = false
	add_child(aviso)

	rede = Rede.new()
	rede.recebeu.connect(_ao_receber)
	rede.mudou.connect(_ao_mudar_conexao)
	if OS.has_feature("web"):
		codigo_digitado = str(JavaScriptBridge.eval("(new URLSearchParams(location.search).get('sala')||'').slice(0,4).toUpperCase()"))
		var salvo: Variant = JavaScriptBridge.eval("sessionStorage.getItem('velorio')||''")
		var r: Variant = JSON.parse_string(salvo) if salvo else null
		if r is Dictionary:
			rede.retomada = r
	add_child(rede)
	get_window().size_changed.connect(_ajustar)
	_ajustar()
	_desenhar()


func _process(_d: float) -> void:
	if aviso.visible and Time.get_ticks_msec() > _aviso_ate:
		aviso.visible = false


func _ajustar() -> void:
	var t := Vector2(get_window().size)
	# O teclado do celular encolhe a janela: não é motivo para virar o layout.
	if OS.has_feature("web") and _largura == t.x and CampoWeb.ponte().digitando():
		return
	_largura = t.x
	var novo := t.x < t.y
	get_window().content_scale_size = Vector2i(430, 760) if novo else Vector2i(1100, 680)
	if novo != retrato:
		retrato = novo
		_redesenhar()


# --- Rede ---------------------------------------------------------------

func _ao_mudar_conexao(ok: bool) -> void:
	conectado = ok
	if not ok:
		_avisar("Conexão caiu. Tentando voltar...")


func _ao_receber(m: Dictionary) -> void:
	match m.t:
		"entrou":
			rede.retomada = {"t": "voltar", "codigo": m.codigo, "token": m.token}
			_guardar_sessao(JSON.stringify(rede.retomada))
			_tentativas.clear()
			_enviar_cartas()
			if tela == "inicio":
				tela = "sala"
		"expirou":
			_voltar_ao_inicio()
			_avisar("Aquela sala já foi enterrada.")
		"outra_aba":
			rede.retomada = {}
			estado = {}
			if is_instance_valid(roleta):
				roleta.queue_free()
			tela = "inicio"
			_avisar("O jogo foi aberto em outra aba. Recarrega para voltar.")
			_redesenhar()
		"faltam":
			for id in m.ids:
				if not _envios.has(id):
					_envios.append(id)
			_enviar_imagem()
		"erro":
			_avisar(m.msg)
		"estado":
			var antes: Dictionary = estado
			estado = m
			if antes.get("rodada") != m.rodada or antes.get("fase") != m.fase:
				selecao.clear()
			if tela == "editor":
				if m.fase == "lobby" or antes.get("fase") == m.fase:
					return
				_avisar("O jogo começou!")
			tela = "sala"
			# Quem acabou de entrar ou reconectar não vê o giro.
			if antes.has("rodada") and antes.rodada != m.rodada and m.fase in ["passando", "jogando"]:
				_girar_roleta()
			_redesenhar()


func _girar_roleta() -> void:
	if is_instance_valid(roleta):
		roleta.queue_free()
	roleta = Roleta.new(estado.roleta, estado.regra)
	add_child(roleta)
	move_child(aviso, -1)


func _voltar_ao_inicio() -> void:
	if is_instance_valid(roleta):
		roleta.queue_free()
	rede.retomada = {}
	_guardar_sessao("")
	estado = {}
	_envios.clear()
	_texturas.clear()
	tela = "inicio"
	_redesenhar()


func _guardar_sessao(texto: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("sessionStorage.setItem('velorio', %s)" % JSON.stringify(texto))


func _enviar_cartas() -> void:
	rede.enviar({"t": "cartas", "perguntas": minhas.perguntas, "respostas": minhas.respostas})


# --- Cartas próprias, guardadas no aparelho -------------------------------

func _carregar() -> void:
	if not FileAccess.file_exists(ARQUIVO):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARQUIVO))
	if d is Dictionary:
		for k in minhas:
			if d.has(k) and typeof(d[k]) == typeof(minhas[k]):
				minhas[k] = d[k]
	minhas.perguntas = minhas.perguntas.filter(func(c: Variant) -> bool: return c is String)
	# Versões antigas guardavam a resposta como texto puro.
	minhas.respostas = minhas.respostas.filter(func(c: Variant) -> bool: return c is String or c is Dictionary).map(func(c: Variant) -> Dictionary:
		return {"texto": c, "imagem": ""} if c is String else {"texto": str(c.get("texto", "")), "imagem": str(c.get("imagem", ""))})


func _salvar() -> void:
	var f := FileAccess.open(ARQUIVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(minhas))
		f.close()


# --- Imagens ----------------------------------------------------------------

func _arquivo_imagem(id: String) -> String:
	return PASTA_IMAGENS + id + ".jpg"


func _apagar_imagens_soltas() -> void:
	if not DirAccess.dir_exists_absolute(PASTA_IMAGENS):
		return
	for nome in DirAccess.get_files_at(PASTA_IMAGENS):
		var id := nome.get_basename()
		if not minhas.respostas.any(func(c: Dictionary) -> bool: return c.imagem == id):
			DirAccess.remove_absolute(PASTA_IMAGENS + nome)


## Manda ao servidor, uma por vez, as imagens que ele pediu.
func _enviar_imagem() -> void:
	if _enviando or _envios.is_empty() or estado.is_empty() and rede.retomada.is_empty():
		return
	var id: String = _envios.pop_front()
	var bytes := FileAccess.get_file_as_bytes(_arquivo_imagem(id))
	if bytes.is_empty():
		_enviar_imagem()
		return
	_enviando = true
	var h := HTTPRequest.new()
	h.timeout = 20.0
	add_child(h)
	h.request_completed.connect(func(_r: int, status: int, _c: PackedStringArray, _b: PackedByteArray) -> void:
		h.queue_free()
		_enviando = false
		# 409: o servidor não quer mais essa imagem. 403: a sala já é outra.
		if not status in [204, 403, 409]:
			_tentativas[id] = _tentativas.get(id, 0) + 1
			if _tentativas[id] < 3:
				_envios.append(id)
				await get_tree().create_timer(1.0).timeout
			else:
				_avisar("Uma imagem tua não chegou ao servidor.")
		_enviar_imagem())
	var cab := ["Content-Type: image/jpeg", "X-Sala: " + str(rede.retomada.get("codigo", "")), "X-Token: " + str(rede.retomada.get("token", ""))]
	if h.request_raw(rede.url_http() + "/imagens", cab, HTTPClient.METHOD_POST, bytes) != OK:
		h.queue_free()
		_enviando = false


func _criar_textura(id: String, bytes: PackedByteArray) -> bool:
	var img := Image.new()
	if bytes.is_empty() or img.load_jpg_from_buffer(bytes) != OK:
		return false
	img.generate_mipmaps()
	_texturas[id] = ImageTexture.create_from_image(img)
	return true


## Imagem na proporção original, na largura da carta e com altura limitada.
func _imagem(id: String, altura_max: float) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	r.custom_minimum_size.y = minf(90, altura_max)
	var ajustar := func() -> void:
		if r.texture and r.size.x > 0:
			r.custom_minimum_size.y = minf(altura_max, r.size.x * r.texture.get_height() / r.texture.get_width())
	r.resized.connect(ajustar, CONNECT_DEFERRED)
	r.set_meta("ajustar", ajustar)
	if _texturas.has(id) or _criar_textura(id, FileAccess.get_file_as_bytes(_arquivo_imagem(id)) if FileAccess.file_exists(_arquivo_imagem(id)) else PackedByteArray()):
		r.texture = _texturas[id]
		return r
	var l := _texto("Carregando imagem...", 14, Color(TINTA, 0.6))
	l.set_anchors_preset(PRESET_FULL_RECT)
	r.add_child(l)
	_baixar_imagem(id, r)
	return r


func _baixar_imagem(id: String, r: TextureRect) -> void:
	if _esperando.has(id):
		_esperando[id].append(r)
		return
	_esperando[id] = [r]
	var h := HTTPRequest.new()
	h.timeout = 20.0
	add_child(h)
	h.request_completed.connect(func(_r: int, status: int, _c: PackedStringArray, corpo: PackedByteArray) -> void:
		h.queue_free()
		_imagem_chegou(id, status == 200 and _criar_textura(id, corpo)))
	if h.request("%s/imagens/%s/%s.jpg" % [rede.url_http(), estado.get("codigo", ""), id]) != OK:
		h.queue_free()
		_imagem_chegou.call_deferred(id, false)


func _imagem_chegou(id: String, ok: bool) -> void:
	var quem: Array = _esperando.get(id, [])
	_esperando.erase(id)
	for r in quem:
		if not is_instance_valid(r):
			continue
		if ok:
			r.get_child(0).queue_free()
			r.texture = _texturas[id]
			r.get_meta("ajustar").call()
		else:
			r.get_child(0).text = "A imagem não carregou."


# --- Peças de interface ---------------------------------------------------

func _caixa(cor: Color, raio := 10, margem := 14, chanfro := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio)
	s.corner_detail = 1 if chanfro else 6
	s.set_content_margin_all(margem)
	return s


func _texto(t: String, tam := 17, cor := PAPEL, titulo := false) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	if titulo:
		l.add_theme_font_override("font", FONTE_TITULO)
	return l


func _botao(t: String, acao: Callable, forte := true, ativo := true) -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = not ativo
	b.custom_minimum_size.y = 50
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	var cor := CERVEJA if forte else FUNDO_CLARO
	var tinta := TINTA if forte else PAPEL
	for e in ["normal", "hover", "pressed", "disabled"]:
		var s := _caixa(cor, 8, 12)
		s.border_width_bottom = 4
		s.border_color = cor.darkened(0.35)
		if e == "hover":
			s.bg_color = cor.lightened(0.12)
		elif e == "pressed":
			s.border_width_bottom = 0
			s.border_width_top = 4
			s.border_color = FUNDO
		elif e == "disabled":
			s.bg_color = FUNDO_CLARO
			s.border_color = FUNDO_CLARO
		b.add_theme_stylebox_override(e, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, tinta)
	b.add_theme_color_override("font_disabled_color", APAGADO)
	b.pressed.connect(acao)
	return b


func _campo(valor: String, dica: String, maximo: int, mudou: Callable, foco := false) -> LineEdit:
	var c := LineEdit.new()
	c.text = valor
	c.placeholder_text = dica
	c.max_length = maximo
	c.custom_minimum_size.y = 50
	c.add_theme_font_size_override("font_size", 18)
	c.add_theme_stylebox_override("normal", _caixa(PAPEL, 8, 12))
	c.add_theme_stylebox_override("read_only", _caixa(PAPEL, 8, 12))
	var borda := _caixa(Color.TRANSPARENT, 8, 12)
	borda.set_border_width_all(3)
	borda.border_color = CERVEJA
	c.add_theme_stylebox_override("focus", borda)
	for n in ["font_color", "font_uneditable_color", "caret_color"]:
		c.add_theme_color_override(n, TINTA)
	c.add_theme_color_override("font_placeholder_color", Color(TINTA, 0.55))
	c.text_changed.connect(mudou)
	if OS.has_feature("web"):
		c.editable = false
		c.mouse_filter = MOUSE_FILTER_IGNORE
		var w := CampoWeb.new()
		w.foco = foco
		c.add_child(w)
	elif foco:
		c.ready.connect(func() -> void:
			c.grab_focus()
			c.edit()
			c.caret_column = c.text.length())
	return c


func _coluna(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	return v


func _linha(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	return h


func _rolar(filho: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Espaço fixo para a barra: se ela mudasse a largura das cartas, a altura das imagens
	# mudaria junto, a barra sumiria, e o layout ficaria nesse vaivém até travar.
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	filho.size_flags_horizontal = SIZE_EXPAND_FILL
	s.add_child(filho)
	return s


## Carta de pergunta: preta, com os cantos cortados como tampa de caixão.
func _carta_pergunta(t: String, tam := 23) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _caixa(TINTA, 24, 24, true)
	s.set_border_width_all(2)
	s.border_color = CERVEJA
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	var l := _texto(t.replace("____", "______"), tam)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Carta de resposta. Recebe mais de uma quando a pergunta tem várias lacunas.
func _carta_resposta(cartas: Array, marca := "", acesa := false, acao := Callable(), altura_max := 260.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	p.mouse_filter = MOUSE_FILTER_PASS
	p.custom_minimum_size = Vector2(0, 118)
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_FILL
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.mouse_filter = MOUSE_FILTER_PASS
	for e in ["normal", "hover", "pressed", "disabled"]:
		var s := _caixa(CERVEJA if acesa else PAPEL, 8, 14)
		if e == "hover" and not acesa:
			s.bg_color = Color.WHITE
		s.border_width_bottom = 5
		s.border_color = s.bg_color.darkened(0.25)
		b.add_theme_stylebox_override(e, s)
	if acao.is_valid():
		b.pressed.connect(acao)
	else:
		b.disabled = true
	p.add_child(b)

	var margem := MarginContainer.new()
	margem.mouse_filter = MOUSE_FILTER_IGNORE
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 14)
	var v := _coluna(8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	margem.add_child(v)
	for i in cartas.size():
		var id: String = _imagem_de(cartas[i])
		var t: String = cartas[i].texto
		if id != "":
			v.add_child(_imagem(id, altura_max))
		if t != "":
			v.add_child(_texto("+ " + t if i > 0 else t, 14 if t.length() > 80 else 17, TINTA))
	p.add_child(margem)
	if marca != "":
		var frente := Control.new()
		frente.mouse_filter = MOUSE_FILTER_IGNORE
		var n := _texto(marca, 20, PAPEL, true)
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_theme_stylebox_override("normal", _caixa(BRASA, 8, 4))
		n.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		n.offset_left = -38
		n.offset_top = 6
		n.offset_right = -6
		n.offset_bottom = 40
		frente.add_child(n)
		p.add_child(frente)
	return p


func _imagem_de(carta: Dictionary) -> String:
	var id: Variant = carta.get("imagem")
	return id if id is String else ""


func _avisar(t: String) -> void:
	aviso.text = t
	aviso.visible = true
	_aviso_ate = Time.get_ticks_msec() + 4000
	get_tree().create_timer(4.1).timeout.connect(func() -> void: pass)


# --- Telas ----------------------------------------------------------------

func _redesenhar() -> void:
	if not _pendente:
		_pendente = true
		_desenhar.call_deferred()


func _desenhar() -> void:
	_pendente = false
	var posicao := rolagem.scroll_vertical if is_instance_valid(rolagem) else 0
	rolagem = null
	for f in palco.get_children():
		palco.remove_child(f)
		f.queue_free()
	var raiz := _coluna(0)
	palco.add_child(raiz)
	raiz.add_child(Toalha.new())
	var m := MarginContainer.new()
	m.size_flags_vertical = SIZE_EXPAND_FILL
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 16 if retrato else 24)
	raiz.add_child(m)
	match tela:
		"editor": _tela_editor(m)
		"sala":
			if estado.is_empty():
				m.add_child(_texto("Entrando na sala...", 22))
			elif estado.fase == "lobby":
				_tela_lobby(m)
			else:
				_tela_jogo(m)
		_: _tela_inicio(m)
	if is_instance_valid(rolagem) and posicao > 0:
		var alvo := rolagem
		await get_tree().process_frame
		if is_instance_valid(alvo):
			alvo.scroll_vertical = posicao


func _duas_colunas(m: Control) -> Array:
	var caixa: BoxContainer = VBoxContainer.new() if retrato else HBoxContainer.new()
	caixa.add_theme_constant_override("separation", 14 if retrato else 32)
	m.add_child(caixa)
	var a := _coluna(12)
	var b := _coluna(12)
	b.size_flags_vertical = SIZE_EXPAND_FILL
	if not retrato:
		a.size_flags_stretch_ratio = 0.55
	caixa.add_child(a)
	caixa.add_child(b)
	return [a, b]


func _total_minhas() -> int:
	return minhas.perguntas.size() + minhas.respostas.size()


func _tela_inicio(m: Control) -> void:
	var cols := _duas_colunas(m)
	var a: VBoxContainer = cols[0]
	var b: VBoxContainer = cols[1]
	if not retrato:
		a.size_flags_stretch_ratio = 1.0
		a.alignment = BoxContainer.ALIGNMENT_CENTER
		b.alignment = BoxContainer.ALIGNMENT_CENTER
	var nome_jogo := _texto("Velório\nde Domingo", 48 if retrato else 72, CERVEJA, true)
	nome_jogo.add_theme_constant_override("line_spacing", -14 if retrato else -24)
	a.add_child(nome_jogo)
	a.add_child(_texto("O morto já esfriou, a carne ainda não. Complete a frase da pior maneira possível.", 18))
	b.add_child(_campo(minhas.nome, "Teu nome", 16, func(t: String) -> void:
		minhas.nome = t
		_salvar()))
	b.add_child(_botao("Criar sala", func() -> void: _entrar("criar"), codigo_digitado == ""))
	b.add_child(_texto("Já tem sala? Digita o código:", 16, APAGADO))
	var l := _linha()
	var c := _campo(codigo_digitado, "Código", 4, func(t: String) -> void: codigo_digitado = t.to_upper())
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.text_submitted.connect(func(_t: String) -> void: _entrar("entrar"))
	l.add_child(c)
	l.add_child(_botao("Entrar", func() -> void: _entrar("entrar"), codigo_digitado != ""))
	b.add_child(l)
	b.add_child(_botao("Minhas cartas (%d)" % _total_minhas(), _abrir_editor, false))


func _entrar(tipo: String) -> void:
	if str(minhas.nome).strip_edges() == "":
		_avisar("Escreve teu nome primeiro.")
		return
	if tipo == "entrar" and codigo_digitado.strip_edges().length() != 4:
		_avisar("O código tem 4 letras.")
		return
	rede.enviar({"t": tipo, "nome": minhas.nome, "codigo": codigo_digitado})
	if not conectado:
		_avisar("Conectando ao servidor...")


func _abrir_editor() -> void:
	tela = "editor"
	_redesenhar()


func _tela_lobby(m: Control) -> void:
	var dono: bool = estado.eu == estado.dono
	var cols := _duas_colunas(m)
	var a: VBoxContainer = cols[0]
	var b: VBoxContainer = cols[1]
	a.size_flags_stretch_ratio = 1.0
	a.add_child(_texto("Código da sala", 16, APAGADO))
	a.add_child(_texto(estado.codigo, 56 if retrato else 84, CERVEJA, true))
	a.add_child(_botao("Copiar convite", _copiar_convite, false))
	a.add_child(_botao("Minhas cartas (%d)" % _total_minhas(), _abrir_editor, false))
	a.add_child(_texto("Cartas de vocês no baralho. Perguntas: %d. Respostas: %d." % [estado.nossas.perguntas, estado.nossas.respostas], 15, APAGADO))

	b.add_child(_texto("Na mesa (%d)" % estado.jogadores.size(), 22, PAPEL, true))
	var lista := _coluna(6)
	for j in estado.jogadores:
		var nome: String = j.nome
		if j.id == estado.dono:
			nome += "  (criou a sala)"
		if not j.online:
			nome += "  (caiu)"
		lista.add_child(_texto(nome, 18, PAPEL if j.online else APAGADO))
	rolagem = _rolar(lista)
	b.add_child(rolagem)
	b.add_child(_opcoes("Pontos para vencer", [[3, "3"], [5, "5"], [7, "7"], [10, "10"]], int(estado.config.meta), "meta", dono))
	b.add_child(_opcoes("Baralho", [["misturado", "Do jogo + nossas"], ["nossas", "Só as nossas"]], estado.config.baralho, "baralho", dono))
	var falta: int = int(estado.minimo) - estado.jogadores.filter(func(j: Dictionary) -> bool: return j.online).size()
	var l := _linha()
	l.add_child(_botao("Sair", _sair, false))
	var texto := "Começar"
	if falta > 0:
		texto = "Falta %d pessoa" % falta if falta == 1 else "Faltam %d pessoas" % falta
	elif not dono:
		texto = "Esperando começar"
	var comecar := _botao(texto, func() -> void: rede.enviar({"t": "iniciar"}), true, dono and falta <= 0)
	comecar.size_flags_horizontal = SIZE_EXPAND_FILL
	l.add_child(comecar)
	b.add_child(l)


func _opcoes(titulo: String, itens: Array, atual: Variant, chave: String, ativo: bool) -> Control:
	var v := _coluna(4)
	v.add_child(_texto(titulo, 15, APAGADO))
	var l := _linha(8)
	for i in itens:
		var escolhido: bool = i[0] == atual
		var b := _botao(i[1], func() -> void: rede.enviar({"t": "config", chave: i[0]}), escolhido, ativo or escolhido)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 16)
		if not ativo:
			b.mouse_filter = MOUSE_FILTER_IGNORE
		l.add_child(b)
	v.add_child(l)
	return v


func _copiar_convite() -> void:
	var t: String = estado.codigo
	if OS.has_feature("web"):
		t = str(JavaScriptBridge.eval("location.origin+location.pathname")) + "?sala=" + t
	DisplayServer.clipboard_set(t)
	_avisar("Convite copiado. Manda no grupo.")


func _sair() -> void:
	rede.enviar({"t": "sair"})
	_voltar_ao_inicio()


func _nome(id: Variant) -> String:
	for j in estado.jogadores:
		if j.id == id:
			return j.nome
	return "alguém"


## Quem recebe a carta que eu passar: o próximo da lista que está na mesa.
func _a_esquerda() -> String:
	var lista: Array = estado.jogadores
	for i in lista.size():
		if lista[i].id == estado.eu:
			for k in range(1, lista.size()):
				var j: Dictionary = lista[(i + k) % lista.size()]
				if j.online:
					return j.nome
	return "alguém"


## Ex.: "Ana +2, Beto −1".
func _ganhos() -> String:
	var partes: Array[String] = []
	for j in estado.jogadores:
		if int(j.ganhou) != 0:
			partes.append("%s %s%d" % [j.nome, "+" if j.ganhou > 0 else "−", absi(int(j.ganhou))])
	return ", ".join(partes) if partes else "Ninguém pontuou"


func _campeoes() -> String:
	var nomes: Array = estado.jogadores.filter(func(j: Dictionary) -> bool: return j.pontos >= estado.config.meta).map(func(j: Dictionary) -> String: return j.nome)
	return " e ".join(nomes) + (" venceram" if nomes.size() > 1 else " venceu")


func _faixa_regra() -> Control:
	for regra in estado.roleta:
		if regra.id == estado.regra:
			var v := _coluna(0)
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", _caixa(BRASA, 8, 10))
			p.add_child(v)
			v.add_child(_texto(regra.nome, 17, PAPEL, true))
			v.add_child(_texto(regra.texto, 14))
			return p
	return Control.new()


func _tela_jogo(m: Control) -> void:
	var fase: String = estado.fase
	var dono: bool = estado.eu == estado.dono
	var juiz: bool = estado.eu == estado.juiz
	var n := int(estado.lacunas)
	var pronto := false
	for j in estado.jogadores:
		if j.id == estado.eu:
			pronto = j.pronto
	var cols := _duas_colunas(m)
	var a: VBoxContainer = cols[0]
	var b: VBoxContainer = cols[1]

	var carta := _carta_pergunta(estado.pergunta, 20 if retrato else 25)
	if not retrato:
		carta.custom_minimum_size.y = 250
	a.add_child(carta)
	a.add_child(_faixa_regra())
	a.add_child(_placar())

	var titulo := ""
	match fase:
		"passando":
			titulo = "Carta separada. Esperando os outros." if pronto else "Escolhe uma carta para passar para %s" % _a_esquerda()
		"votando":
			titulo = "Voto dado. Esperando os outros." if pronto else "Vota na pior de todas"
		"jogando":
			if juiz:
				titulo = "Tu é o juiz. Espera o pessoal jogar."
			elif pronto:
				titulo = "Carta na mesa. Esperando os outros."
			else:
				titulo = "Escolhe tua carta" if n == 1 else "Escolhe %d cartas, na ordem" % n
		"julgando":
			titulo = "Escolhe a pior de todas" if juiz else "%s está julgando vocês" % _nome(estado.juiz)
		"resultado":
			titulo = _ganhos()
		"fim":
			titulo = "%s o velório!" % _campeoes()
	b.add_child(_texto(titulo, 21 if retrato else 26, CERVEJA, true))

	var grade := GridContainer.new()
	grade.columns = 2 if retrato else 3
	grade.add_theme_constant_override("h_separation", 10)
	grade.add_theme_constant_override("v_separation", 10)
	if fase in ["passando", "jogando"]:
		for c in estado.mao:
			var id := int(c.id)
			var pos := selecao.find(id)
			var pode := not pronto
			var k := _carta_resposta([{"texto": "?"}] if c.get("oculta", false) else [c], str(pos + 1) if pos >= 0 and n > 1 and fase == "jogando" else "", pos >= 0, _marcar.bind(id) if pode else Callable())
			if not pode:
				k.modulate.a = 0.5
			grade.add_child(k)
	else:
		for i in estado.jogadas.size():
			var g: Dictionary = estado.jogadas[i]
			var v := _coluna(4)
			var venceu: bool = g.get("venceu", false)
			var minha: bool = fase == "votando" and i == int(estado.minha)
			var pode: bool = (juiz and fase == "julgando") or (fase == "votando" and not pronto and not minha)
			v.add_child(_carta_resposta(g.cartas, "", venceu or selecao.has(i), _marcar.bind(i) if pode else Callable()))
			var legenda: String = "Tua carta" if minha else g.get("autor", "")
			if g.has("votos"):
				legenda += " · %d %s" % [int(g.votos), "voto" if int(g.votos) == 1 else "votos"]
			if legenda != "":
				v.add_child(_texto(legenda, 15, CERVEJA if venceu else APAGADO))
			grade.add_child(v)
	rolagem = _rolar(grade)
	b.add_child(rolagem)

	var l := _linha()
	l.add_child(_botao("Sair", _sair, false))
	if dono and fase in ["passando", "jogando", "votando", "julgando"]:
		l.add_child(_botao("Pular espera", func() -> void: rede.enviar({"t": "pular"}), false))
	var acao: Button
	if fase == "passando" and not pronto:
		acao = _botao("Passar carta", func() -> void: rede.enviar({"t": "passar", "id": selecao[0]}), true, selecao.size() == 1)
	elif fase == "votando" and not pronto:
		acao = _botao("Votar nessa", func() -> void: rede.enviar({"t": "votar", "indice": selecao[0]}), true, selecao.size() == 1)
	elif fase == "jogando" and not pronto:
		acao = _botao("Jogar", func() -> void: rede.enviar({"t": "jogar", "ids": selecao}), true, selecao.size() == n)
	elif fase == "julgando" and juiz:
		acao = _botao("Essa venceu", func() -> void: rede.enviar({"t": "escolher", "indice": selecao[0]}), true, selecao.size() == 1)
	elif fase == "resultado" and (juiz or dono):
		acao = _botao("Próxima rodada", func() -> void: rede.enviar({"t": "proxima"}))
	elif fase == "fim" and dono:
		acao = _botao("Jogar de novo", func() -> void: rede.enviar({"t": "denovo"}))
	if acao:
		acao.size_flags_horizontal = SIZE_EXPAND_FILL
		l.add_child(acao)
	b.add_child(l)


func _marcar(id: int) -> void:
	var limite := int(estado.lacunas) if estado.fase == "jogando" else 1
	if selecao.has(id):
		selecao.erase(id)
	else:
		if selecao.size() >= limite:
			selecao.pop_back()
		selecao.append(id)
	_redesenhar()


func _placar() -> Control:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 6)
	for j in estado.jogadores:
		var e_juiz: bool = j.id == estado.juiz
		var t := "%s %d" % [j.nome, int(j.pontos)]
		if e_juiz:
			t += " · juiz"
		elif not j.online:
			t += " · caiu"
		if j.online and j.pronto and (not e_juiz or estado.fase == "passando") and estado.fase in ["passando", "jogando", "votando"]:
			t += " · " + {"passando": "passou", "jogando": "jogou", "votando": "votou"}[estado.fase]
		var l := _texto(t, 14, TINTA if e_juiz else (PAPEL if j.online else APAGADO))
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.add_theme_stylebox_override("normal", _caixa(CERVEJA if e_juiz else FUNDO_CLARO, 6, 7))
		f.add_child(l)
	return f


func _tela_editor(m: Control) -> void:
	var cols := _duas_colunas(m)
	var a: VBoxContainer = cols[0]
	var b: VBoxContainer = cols[1]
	a.size_flags_stretch_ratio = 0.9
	a.add_child(_texto("Minhas cartas", 30 if retrato else 40, CERVEJA, true))
	_ed_abas = _linha(8)
	a.add_child(_ed_abas)
	var dica := "Escreve a pergunta" if aba == "perguntas" else "Escreve a resposta"
	_ed_campo = _campo(rascunho[aba], dica, MAX_TEXTO, func(t: String) -> void:
		rascunho[aba] = t
		_editor_previa(), true)
	_ed_campo.text_submitted.connect(func(_t: String) -> void: _guardar_carta())
	a.add_child(_ed_campo)
	_ed_acoes = _linha(8)
	a.add_child(_ed_acoes)
	_ed_previa = _coluna(6)
	a.add_child(_ed_previa)
	if not conectado and not OS.has_feature("web"):
		a.add_child(_texto("Sem conexão com o servidor.", 15, APAGADO))
	_ed_lista = _coluna(8)
	rolagem = _rolar(_ed_lista)
	b.add_child(rolagem)
	b.add_child(_botao("Pronto", func() -> void:
		tela = "inicio" if estado.is_empty() else "sala"
		_redesenhar()))
	_editor_atualizar()


func _esvaziar(c: Control) -> void:
	for f in c.get_children():
		c.remove_child(f)
		f.queue_free()


## Atualiza tudo em volta do campo de texto. O campo fica: recriá-lo fecharia o
## teclado do celular e perderia o que foi digitado enquanto isso.
func _editor_atualizar() -> void:
	_esvaziar(_ed_abas)
	for k in ["respostas", "perguntas"]:
		var bt := _botao("%s (%d)" % [k.capitalize(), minhas[k].size()], _trocar_aba.bind(k), aba == k)
		bt.size_flags_horizontal = SIZE_EXPAND_FILL
		_ed_abas.add_child(bt)

	_esvaziar(_ed_acoes)
	if aba == "perguntas":
		_ed_acoes.add_child(_botao("Pôr lacuna", _por_lacuna, false))
	elif rascunho_imagem != "":
		_ed_acoes.add_child(_botao("Tirar imagem", func() -> void:
			_limpar_imagem()
			_editor_atualizar(), false))
	else:
		var bi := _botao("Pôr imagem", func() -> void:
			if not OS.has_feature("web"):
				_avisar("Para pôr imagem, abre o jogo no navegador."), false)
		if OS.has_feature("web"):
			var w := CampoWeb.new()
			w.ao_escolher = _imagem_escolhida
			bi.add_child(w)
		_ed_acoes.add_child(bi)
	if editando != null:
		_ed_acoes.add_child(_botao("Cancelar", func() -> void:
			_limpar_rascunho()
			_editor_atualizar(), false))
	var ok := _botao("Adicionar" if editando == null else "Salvar", func() -> void:
		_guardar_carta()
		_focar_campo())
	ok.size_flags_horizontal = SIZE_EXPAND_FILL
	_ed_acoes.add_child(ok)

	_editor_previa()
	_esvaziar(_ed_lista)
	if minhas[aba].is_empty():
		_ed_lista.add_child(_texto("Nenhuma ainda. Capricha na maldade.", 18, APAGADO))
	for i in range(minhas[aba].size() - 1, -1, -1):
		_ed_lista.add_child(_linha_editor(minhas[aba][i]))


func _editor_previa() -> void:
	_esvaziar(_ed_previa)
	var texto: String = rascunho[aba].strip_edges()
	if texto == "" and (aba == "perguntas" or rascunho_imagem == ""):
		var ajuda := "Ficam guardadas neste aparelho e entram no baralho de toda sala em que tu jogar. A carta pode ter texto, imagem ou os dois."
		if aba == "perguntas":
			ajuda = "A lacuna ____ é onde a resposta entra. Dá para usar até 3. Sem lacuna, vira uma pergunta normal."
		_ed_previa.add_child(_texto(ajuda, 15, APAGADO))
		return
	_ed_previa.add_child(_texto("Como vai ficar", 15, APAGADO))
	if aba == "perguntas":
		_ed_previa.add_child(_carta_pergunta(_normalizar(texto), 18))
		return
	var k := _carta_resposta([{"texto": texto, "imagem": rascunho_imagem}], "", false, Callable(), 110.0 if retrato else 180.0)
	if not retrato:
		k.custom_minimum_size.x = 230
		k.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_ed_previa.add_child(k)


func _linha_editor(carta: Variant) -> Control:
	var pergunta := carta is String
	var linha := _linha(8)
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.mouse_filter = MOUSE_FILTER_PASS
	var s := _caixa(TINTA if pergunta else PAPEL, 8, 12)
	if editando == carta:
		s.set_border_width_all(3)
		s.border_color = CERVEJA
	p.add_theme_stylebox_override("panel", s)
	var dentro := _linha(10)
	if not pergunta and carta.imagem != "":
		var img := _imagem(carta.imagem, 56)
		img.custom_minimum_size.x = 56
		img.size_flags_horizontal = SIZE_SHRINK_BEGIN
		dentro.add_child(img)
	var l := _texto(carta if pergunta else carta.texto, 16, PAPEL if pergunta else TINTA)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	dentro.add_child(l)
	p.add_child(dentro)
	linha.add_child(p)
	for b in [_botao("Editar", _editar.bind(carta), false), _botao("Apagar", _apagar.bind(carta), false)]:
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.mouse_filter = MOUSE_FILTER_PASS
		b.add_theme_font_size_override("font_size", 16)
		linha.add_child(b)
	return linha


func _trocar_aba(qual: String) -> void:
	if editando != null:
		_limpar_rascunho()
	aba = qual
	rolagem.scroll_vertical = 0
	_redesenhar()


func _campo_web() -> CampoWeb:
	for f in _ed_campo.get_children():
		if f is CampoWeb:
			return f
	return null


func _definir_texto(t: String) -> void:
	rascunho[aba] = t
	_ed_campo.text = t
	var w := _campo_web()
	if w:
		w.definir(t)


func _focar_campo() -> void:
	var w := _campo_web()
	if w:
		w.focar()
	else:
		_ed_campo.grab_focus()


func _limpar_imagem() -> void:
	rascunho_imagem = ""
	rascunho_bytes = PackedByteArray()


func _limpar_rascunho() -> void:
	editando = null
	_definir_texto("")
	if aba == "respostas":
		_limpar_imagem()


func _imagem_escolhida(base64: String) -> void:
	var bytes := Marshalls.base64_to_raw(base64) if base64 != "" else PackedByteArray()
	var c := HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		c.update(bytes)
	var id := c.finish().hex_encode()
	if not _criar_textura(id, bytes):
		_avisar("Não consegui abrir essa imagem.")
		return
	# A foto pode terminar de abrir depois que a pessoa já saiu do editor.
	rascunho_imagem = id
	rascunho_bytes = bytes
	if tela == "editor" and aba == "respostas":
		_editor_atualizar()
		_focar_campo()


func _normalizar(t: String) -> String:
	return RegEx.create_from_string("_{2,}").sub(t, "____", true)


func _por_lacuna() -> void:
	if _normalizar(rascunho[aba]).count("____") >= 3:
		_avisar("Dá para usar até 3 lacunas.")
		return
	var w := _campo_web()
	if w:
		if not w.inserir("____"):
			_avisar("Não cabe mais uma lacuna.")
	elif _ed_campo.text.length() + 6 <= MAX_TEXTO:
		_ed_campo.insert_text_at_caret(" ____ ")
		rascunho[aba] = _ed_campo.text
		_editor_previa()
	_focar_campo()


func _guardar_carta() -> void:
	var lista: Array = minhas[aba]
	var t: String = rascunho[aba].strip_edges()
	var nova: Variant = {"texto": t, "imagem": rascunho_imagem}
	if aba == "perguntas":
		t = _normalizar(t)
		nova = t
		if t.count("____") > 3:
			_avisar("Dá para usar até 3 lacunas.")
			return
	if t == "" and (aba == "perguntas" or rascunho_imagem == ""):
		_avisar("Escreve a pergunta primeiro." if aba == "perguntas" else "Escreve a resposta ou põe uma imagem.")
		return
	if lista.has(nova) and nova != editando:
		_avisar("Essa carta já existe.")
		return
	if editando == null and lista.size() >= 200:
		_avisar("Limite de 200 cartas de cada tipo.")
		return
	if aba == "respostas" and rascunho_imagem != "":
		if lista.filter(func(c: Dictionary) -> bool: return c.imagem != "" and c != editando).size() >= MAX_IMAGENS:
			_avisar("Limite de %d cartas com imagem." % MAX_IMAGENS)
			return
		if not rascunho_bytes.is_empty() and not _gravar_imagem():
			_avisar("Não consegui guardar a imagem neste aparelho.")
			return
	var i := lista.find(editando) if editando != null else -1
	if i >= 0:
		lista[i] = nova
	else:
		lista.append(nova)
		rolagem.scroll_vertical = 0
	_limpar_rascunho()
	_cartas_mudaram()


func _gravar_imagem() -> bool:
	DirAccess.make_dir_recursive_absolute(PASTA_IMAGENS)
	var f := FileAccess.open(_arquivo_imagem(rascunho_imagem), FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_buffer(rascunho_bytes)
	f.close()
	return ok


func _editar(carta: Variant) -> void:
	editando = carta
	_definir_texto(carta if carta is String else carta.texto)
	if carta is Dictionary:
		_limpar_imagem()
		rascunho_imagem = carta.imagem
	_editor_atualizar()
	_focar_campo()


func _apagar(carta: Variant) -> void:
	if editando == carta:
		_limpar_rascunho()
	minhas[aba].erase(carta)
	_cartas_mudaram()


func _cartas_mudaram() -> void:
	_salvar()
	_apagar_imagens_soltas()
	if not estado.is_empty():
		_enviar_cartas()
	_editor_atualizar()
