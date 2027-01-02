extends Control
## Cliente do Velório de Domingo. O servidor manda o estado; aqui só se desenha.

const TINTA := Color("231a1c")
const PAPEL := Color("f6ecd6")
const CERVEJA := Color("efb62c")
const BRASA := Color("c1362c")
const AZUL := Color("285a86")
## Texto secundário: no papel e nas placas de madeira escura.
const APAGADO := Color("6b5546")
const CLARO := Color("dcc39c")
## Nível da carta, que o servidor calcula: [nome, cor do contorno do aviso, letra do aviso].
const NIVEIS := [
	["", PAPEL, PAPEL],
	["Rara", Color("2560ad"), Color("bcdcfa")],
	["Única", Color("7a45b0"), Color("e6c6fa")],
	["Lendária", Color("e0ac3c"), Color("ffe2a0")],
]
## Cores da carta de pergunta, no guia das cartas.
const OSSO := Color("f3e9d0")
const AMARELO := Color("efb62c")
const ARQUIVO := "user://cartas.json"
const PASTA_IMAGENS := "user://imagens/"
## Altura máxima da carta de pergunta no PC.
const PERGUNTA := 287.0
const MAX_TEXTO := 140
const MAX_IMAGENS := 60
const MAX_CARTAS := 200
const SEM_PLATEIA := {"canal": "", "total": 0, "gente": [], "fila": []}
const LETREIRO := preload("res://fontes/sansita.woff2")
const FONTE_TITULO := preload("res://fontes/zilla-slab.woff2")

var rede: Rede
var tela := "inicio"
var estado := {}
## Quem assiste pela Twitch: {canal, nome, conta, enquete, total, gente, fila}.
var plateia := SEM_PLATEIA
## Se este servidor tem registro na Twitch, e dá para entrar com a conta de quem faz a live.
var tem_conta := false
## Tela de palco: a mesa para a TV ou para a live. Só olha, e não mostra a mão de ninguém.
var telao := false
var _tela_cheia: Button
var _mexeu := -9999
var _tocou := 0
var _em_volta := []
var _urna := []
var _favoritas := 0
## O que fica no alto da tela do celular durante a votação, para as plaquinhas não irem para trás.
var _faixas: Control
var selecao: Array[int] = []
## Perguntas são textos. Respostas são {"texto", "imagem"}, onde imagem é o hash do arquivo ou "".
var minhas := {"nome": "", "perguntas": [], "respostas": [], "figura": -1.0, "som": -1.0, "codigo": "", "chave": "",
	"volumes": {}, "pessoas": {}, "voz": {"modo": "tecla", "aparelho": "", "ganho": 1.0}, "twitch": {}, "oficina": {}}
var aba := "respostas"
var rascunho := {"respostas": "", "perguntas": ""}
var rascunho_imagem := ""
var rascunho_bytes := PackedByteArray()
## A carta que está sendo alterada, ou null quando é uma carta nova.
var editando: Variant = null
var codigo_digitado := ""
## O código de um baralho guardado, que a pessoa digitou ou recebeu num link.
var baralho_digitado := ""
## Enquanto as fotos de um baralho guardado sobem ou descem.
var _ocupado := false
## Marcando as cartas que vão embora na troca da mão.
var trocando := false
var conectado := false
var retrato := false
var _largura := 0.0

var mesa: Mesa
var voz: Voz
## Microfone, gestos e som. Não é refeito com a tela, para o dedo poder segurar o microfone.
var ferramentas: BoxContainer
var _vaga: Control
var _salvar_em := 0
var veu: ColorRect
var etiquetas: Control
var palco: MarginContainer
var aviso: Label
## Cartas que já estavam levantadas, para só animar as que mudaram.
var _altas := {}
## A rodada cujas jogadas já viraram na tela.
var _reveladas := ""
var _viradas := 0
var _fase_desenhada := ""
## Último segundo que o relógio bateu.
var _batida := 0
var rolagem: ScrollContainer
var roleta: Roleta
var subida: Subida
## O pódio já está na tela.
var no_podio := false
var cartaz: Cartaz
var cortina: ColorRect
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
# Tempo da jogada, no relógio deste aparelho.
var _prazo := 0
var _tempo_acabou := true
# Modo leve: 0 é a cena completa, 2 é a mais simples. Sobe sozinho em aparelho lento.
var _leveza := 0
var _lentas := 0
var _quadros := 0
var _medindo_desde := 0


func _ready() -> void:
	_carregar()
	add_child(Som.new())
	voz = Voz.new()
	voz.modo = minhas.voz.get("modo", "tecla")
	voz.aparelho = minhas.voz.get("aparelho", "")
	voz.ganho = minhas.voz.get("ganho", 1.0)
	add_child(voz)
	mouse_filter = MOUSE_FILTER_IGNORE
	mesa = Mesa.new()
	mesa.fonte_letreiro = LETREIRO
	mesa.fazer_face = func(dados: Variant, pergunta: bool, tam := Mesa.FACE) -> Control:
		var c := _face(dados, pergunta, tam)
		c.so_texto = true
		return c
	add_child(mesa)
	mesa.eu.pedir_cartas = _mover_mao
	# A toalha é estampada demais para servir de fundo de texto.
	veu = ColorRect.new()
	veu.color = Color(Teatro.FUNDO, 0.86)
	veu.set_anchors_preset(PRESET_FULL_RECT)
	veu.mouse_filter = MOUSE_FILTER_IGNORE
	veu.visible = false
	add_child(veu)
	etiquetas = Control.new()
	etiquetas.set_anchors_preset(PRESET_FULL_RECT)
	etiquetas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(etiquetas)
	var gritos := Control.new()
	gritos.set_anchors_preset(PRESET_FULL_RECT)
	gritos.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(gritos)
	mesa.arquibancada.gritos = gritos
	palco = MarginContainer.new()
	palco.set_anchors_preset(PRESET_FULL_RECT)
	palco.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(palco)
	_por_ferramentas()
	cortina = ColorRect.new()
	cortina.color = Color(Teatro.FUNDO.darkened(0.5), 0.0)
	cortina.set_anchors_preset(PRESET_FULL_RECT)
	cortina.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cortina)
	aviso = Label.new()
	aviso.custom_minimum_size.x = 380
	aviso.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	aviso.offset_top = 14
	aviso.grow_horizontal = GROW_DIRECTION_BOTH
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.add_theme_stylebox_override("normal", Placa.nova("vermelho", 14))
	aviso.add_theme_color_override("font_color", PAPEL)
	aviso.add_theme_font_size_override("font_size", 18)
	aviso.mouse_filter = MOUSE_FILTER_IGNORE
	aviso.visible = false
	add_child(aviso)

	rede = Rede.new()
	Som.endereco = rede.url_http()
	_ajustar_som()
	rede.recebeu.connect(_ao_receber)
	rede.mudou.connect(_ao_mudar_conexao)
	if OS.has_feature("web"):
		codigo_digitado = str(JavaScriptBridge.eval("(new URLSearchParams(location.search).get('sala')||'').slice(0,4).toUpperCase()"))
		var ver := str(JavaScriptBridge.eval("(new URLSearchParams(location.search).get('palco')||'').slice(0,4).toUpperCase()"))
		if ver != "":
			rede.retomada = {"t": "telao", "codigo": ver}
		var salvo: Variant = JavaScriptBridge.eval("sessionStorage.getItem('velorio')||''")
		var r: Variant = JSON.parse_string(salvo) if salvo else null
		if r is Dictionary and ver == "":
			rede.retomada = r
		baralho_digitado = str(JavaScriptBridge.eval("(new URLSearchParams(location.search).get('baralho')||'').slice(0,9).toUpperCase()"))
		if baralho_digitado != "" and rede.retomada.is_empty():
			tela = "codigo"
		# Quem volta, ou foi chamado da plateia, não passa pela tela inicial.
		if not rede.retomada.is_empty():
			tela = "sala"
	add_child(rede)
	add_child(Oficina.new(self))
	get_window().size_changed.connect(_ajustar)
	_ajustar()
	_desenhar()


func _process(d: float) -> void:
	_medir(d)
	if aviso.visible and Time.get_ticks_msec() > _aviso_ate:
		aviso.visible = false
	if not _tempo_acabou and Time.get_ticks_msec() >= _prazo:
		_tempo_acabou = true
		_ao_acabar_tempo()
	_bater_relogio()
	_mover_etiquetas()
	_mover_ferramentas()
	_apontar()
	if _salvar_em > 0 and Time.get_ticks_msec() > _salvar_em:
		_salvar()
	if telao:
		_passear(d)


## Se a média fica abaixo de 24 quadros em duas medidas seguidas de 4 segundos, a cena perde detalhe.
func _medir(d: float) -> void:
	if _leveza == 3:
		return
	var agora := Time.get_ticks_msec()
	# No começo os sombreadores ainda estão compilando, e uma aba escondida quase não desenha.
	if agora < 8000 or d > 0.5:
		_medindo_desde = 0
		_lentas = 0
		return
	if _medindo_desde == 0:
		_medindo_desde = agora
		_quadros = 0
		return
	_quadros += 1
	if agora - _medindo_desde < 4000:
		return
	if _quadros * 1000.0 / (agora - _medindo_desde) < 24.0:
		_lentas += 1
		if _lentas == 2:
			_lentas = 0
			_aliviar(_leveza + 1)
	else:
		_lentas = 0
	_medindo_desde = 0


## Primeiro saem a sombra e parte da plateia, só depois a resolução.
## As bordas nunca ficam sem suavização: é isso que deixa a imagem quadriculada.
func _aliviar(nivel: int) -> void:
	_leveza = nivel
	get_viewport().msaa_3d = Viewport.MSAA_2X
	mesa.aliviar()
	_largura = 0.0
	_ajustar()


func _ajustar() -> void:
	var t := Vector2(get_window().size)
	# O teclado do celular encolhe a janela: não é motivo para virar o layout.
	if OS.has_feature("web") and _largura == t.x and CampoWeb.ponte().digitando():
		return
	_largura = t.x
	var novo := t.x < t.y
	get_window().content_scale_size = Vector2i(430, 760) if novo else Vector2i(1100, 680)
	# Num celular, de tela muito densa, o 3D não precisa de todos os pixels; o texto continua nítido.
	var celular := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	get_viewport().scaling_3d_scale = clampf(sqrt((1900000.0 if celular else 4200000.0) / maxf(1.0, t.x * t.y)), 0.5, 1.0) * [1.0, 1.0, 0.8, 0.65][_leveza]
	if novo != retrato:
		retrato = novo
		mesa.ajustar(retrato)
		_redesenhar()


# --- Rede ---------------------------------------------------------------

func _ao_mudar_conexao(ok: bool) -> void:
	conectado = ok
	if not ok:
		_avisar("Conexão caiu. Tentando voltar...")


func _ao_receber(m: Dictionary) -> void:
	match m.t:
		"entrou":
			tem_conta = m.get("conta", false)
			_sentar_plateia(SEM_PLATEIA)
			voz.entrar(rede.url(), m.codigo, m.token)
			rede.retomada = {"t": "voltar", "codigo": m.codigo, "token": m.token}
			_guardar_sessao(JSON.stringify(rede.retomada))
			_tentativas.clear()
			_enviar_cartas()
			if tela == "inicio":
				tela = "sala"
		"telao":
			telao = true
			rede.retomada = {"t": "telao", "codigo": m.codigo}
			estado = {}
			tela = "sala"
			_por_tela_cheia()
		"expirou":
			_voltar_ao_inicio()
			_avisar("Aquela sala já foi enterrada.")
		"outra_aba":
			rede.retomada = {}
			estado = {}
			voz.sair()
			_por_no_podio(false)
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
		"sino":
			_tocar_sino(m)
		"guardado":
			_baralho_guardado(m)
		"baralho":
			_baralho_chegou(m)
		"erro":
			_avisar(m.msg)
		"plateia":
			var antes_n: int = int(plateia.total)
			_sentar_plateia(m)
			if (antes_n == 0) != (int(m.total) == 0) or estado.get("fase") == "lobby":
				_redesenhar()
			if is_instance_valid(Janela.aberta) and Janela.aberta is PainelTwitch:
				Janela.aberta.remontar()
		"twitch":
			if m.has("chave"):
				minhas.twitch.chave = m.chave
				_salvar()
			elif is_instance_valid(Janela.aberta) and Janela.aberta is PainelTwitch:
				Janela.aberta.chegou(m)
		"fila":
			if is_instance_valid(Janela.aberta) and Janela.aberta is PainelFila:
				Janela.aberta.chegou(m)
		"subiu":
			rede.retomada = {"t": "voltar", "codigo": m.codigo, "token": m.token}
			if is_instance_valid(Janela.aberta):
				Janela.aberta.queue_free()
			rede.enviar(rede.retomada)
			_avisar("É tua vez! Tu senta na mesa agora.")
		"gesto":
			_ver_gesto(int(m.de), int(m.n))
		"reacoes":
			if not veu.visible and not (is_instance_valid(roleta) and not roleta.is_queued_for_deletion()):
				mesa.reagir(m.lista)
		"apontar":
			if not estado.is_empty() and int(m.de) != int(estado.eu):
				mesa.apontar(int(m.de), m)
		"urna":
			_urna = m.votos
			_favoritas = int(m.get("favoritas", 0))
			_contar_urna()
		"estado":
			var antes: Dictionary = estado
			estado = m
			_ajustar_som()
			_soar(antes)
			for j in m.jogadores:
				if not voz.volumes.has(int(j.id)) and minhas.pessoas.has(j.nome):
					voz.regular(int(j.id), float(minhas.pessoas[j.nome]))
			for j in m.jogadores:
				if j.id == m.eu and j.figura != minhas.figura:
					minhas.figura = j.figura
					_salvar()
			_prazo = Time.get_ticks_msec() + int(m.resta)
			_tempo_acabou = int(m.resta) <= 0
			if antes.get("rodada") != m.rodada or antes.get("fase") != m.fase:
				selecao.clear()
				trocando = false
				_urna = []
				_favoritas = 0
			elif trocando and (m.trocou or _estou_pronto()):
				selecao.clear()
				trocando = false
			if tela in ["editor", "codigo"]:
				if m.fase == "lobby" or antes.get("fase") == m.fase:
					return
				_avisar("O jogo começou!")
			if tela != "ajustes" or m.fase != "lobby":
				tela = "sala"
			# Quem acabou de entrar ou reconectar não vê o giro.
			if antes.has("rodada") and antes.rodada != m.rodada and m.fase in ["passando", "jogando"] and m.regra != null:
				_girar_roleta()
			if antes.get("rodada") == m.rodada and antes.get("fase") != m.fase and m.fase in ["resultado", "fim"]:
				_mostrar_subida()
			elif antes.get("rodada") != m.rodada and is_instance_valid(subida):
				subida.queue_free()
			_cuidar_do_podio(antes)
			_redesenhar()


## No fim, a mesa vê quem ganhou a rodada e só depois as luzes apagam e acendem no pódio.
func _cuidar_do_podio(antes: Dictionary) -> void:
	if estado.fase != "fim":
		_por_no_podio(false)
		return
	if no_podio or antes.get("fase") == "fim":
		return
	if antes.is_empty():
		_por_no_podio(true)
		return
	var codigo: String = estado.codigo
	await get_tree().create_timer(3.6).timeout
	while is_instance_valid(subida):
		await get_tree().process_frame
	if estado.get("fase") != "fim" or estado.codigo != codigo:
		return
	var t := create_tween()
	t.tween_property(cortina, "color:a", 1.0, 0.45)
	t.tween_callback(func() -> void:
		if estado.get("fase") == "fim":
			_por_no_podio(true)
			_redesenhar())
	t.tween_interval(0.35)
	t.tween_property(cortina, "color:a", 0.0, 0.7)


func _por_no_podio(sim: bool) -> void:
	if sim and not no_podio:
		Som.tocar("podio", 1.0, 0.0)
	no_podio = sim
	mesa.podio(sim)
	if not sim and is_instance_valid(cartaz):
		cartaz.queue_free()


func _girar_roleta() -> void:
	if is_instance_valid(roleta):
		roleta.queue_free()
	roleta = Roleta.new(estado.roleta, estado.regra, mesa, estado.get("regraDaPlateia", false))
	add_child(roleta)
	_esconder_mesa(true)
	roleta.tree_exiting.connect(_esconder_mesa.bind(false))
	move_child(aviso, -1)


## Com a roleta na frente, as cartas e as plaquinhas esperam.
func _esconder_mesa(sim: bool) -> void:
	for c in [palco, etiquetas]:
		c.visible = true
		create_tween().tween_property(c, "modulate:a", 0.0 if sim else 1.0, 0.25)


## Só carta única e lendária param a mesa. A rara fica na faixa de aviso.
func _mostrar_subida() -> void:
	var grandes: Array = estado.subiram.filter(func(c: Dictionary) -> bool: return int(c.nivel) >= 2)
	if grandes.is_empty():
		return
	var c: Dictionary = grandes[0]
	var tam := Vector2(230, 322)
	var nivel: Array = NIVEIS[int(c.nivel)]
	var antes := c.duplicate()
	antes.nivel = c.antes
	if is_instance_valid(subida):
		subida.queue_free()
	subida = Subida.new(_face(antes, false, tam), _face(c, false, tam), "Carta %s!" % nivel[0].to_lower(), nivel[1])
	add_child(subida)
	move_child(aviso, -1)


func _voltar_ao_inicio() -> void:
	if is_instance_valid(subida):
		subida.queue_free()
	if is_instance_valid(roleta):
		roleta.queue_free()
	rede.retomada = {}
	if not telao:
		_guardar_sessao("")
	telao = false
	if is_instance_valid(_tela_cheia):
		_tela_cheia.queue_free()
	estado = {}
	voz.sair()
	voz.volumes.clear()
	if is_instance_valid(Janela.aberta):
		Janela.aberta.queue_free()
	Som.fundo(false)
	_ajustar_som()
	_sentar_plateia(SEM_PLATEIA)
	_por_no_podio(false)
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


## Para as réguas, que mudam dezenas de vezes por segundo.
func _salvar_logo() -> void:
	_salvar_em = Time.get_ticks_msec() + 600


func _salvar() -> void:
	_salvar_em = 0
	var f := FileAccess.open(ARQUIVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(minhas))
		f.close()


# --- Imagens ----------------------------------------------------------------

func _arquivo_imagem(id: String) -> String:
	# As fotos de um baralho da oficina ficam na pasta da Steam.
	if Oficina.no and Oficina.no.fotos.has(id):
		return Oficina.no.fotos[id]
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


## Imagem na proporção original, no espaço que a carta der.
func _imagem(id: String) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	r.size_flags_vertical = SIZE_EXPAND_FILL
	if _texturas.has(id) or _criar_textura(id, FileAccess.get_file_as_bytes(_arquivo_imagem(id)) if FileAccess.file_exists(_arquivo_imagem(id)) else PackedByteArray()):
		r.texture = _texturas[id]
		return r
	var l := _texto("Carregando imagem...", 14, APAGADO)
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
		else:
			r.get_child(0).text = "A imagem não carregou."
	mesa.atualizar_faces()


# --- Peças de interface ---------------------------------------------------

func _texto(t: String, tam := 18, cor := PAPEL, titulo := false) -> Label:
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
	b.add_theme_font_override("font", FONTE_TITULO)
	b.add_theme_font_size_override("font_size", 19)
	_vestir(b, "vermelho" if forte else "creme")
	b.pressed.connect(func() -> void: Som.tocar("carta_pega", 0.3))
	b.pressed.connect(acao)
	return b


## Botão de madeira pintada: creme, com destaque vermelho (a ação da tela) ou azul (o que está escolhido).
func _vestir(b: Button, peca: String, margem := 18.0) -> void:
	var escuro := peca == "creme"
	for e in ["normal", "hover", "pressed", "disabled"]:
		var s := Placa.nova("gasto" if e == "disabled" else peca, 10)
		s.content_margin_left = margem
		s.content_margin_right = margem
		if e == "hover":
			s.tom = Color(1.1, 1.08, 1.04)
		elif e == "pressed":
			s.tom = Color(0.86, 0.84, 0.84)
			s.desce = 2.0
			s.sombra = 0.0
		elif e == "disabled":
			s.sombra = 0.15
		b.add_theme_stylebox_override(e, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, TINTA if escuro else PAPEL)
	b.add_theme_color_override("font_disabled_color", Color("3d2c22"))


func _campo(valor: String, dica: String, maximo: int, mudou: Callable, foco := false) -> LineEdit:
	var c := LineEdit.new()
	c.text = valor
	c.placeholder_text = dica
	c.max_length = maximo
	c.custom_minimum_size.y = 50
	c.add_theme_font_size_override("font_size", 19)
	var fundo := Placa.nova("campo", 14, 0.5, 0.0)
	c.add_theme_stylebox_override("normal", fundo)
	c.add_theme_stylebox_override("read_only", fundo)
	var borda := StyleBoxFlat.new()
	borda.draw_center = false
	borda.set_border_width_all(3)
	borda.border_color = CERVEJA
	borda.set_corner_radius_all(9)
	c.add_theme_stylebox_override("focus", borda)
	for n in ["font_color", "font_uneditable_color", "caret_color"]:
		c.add_theme_color_override(n, TINTA)
	c.add_theme_color_override("font_placeholder_color", Color(TINTA, 0.55))
	c.text_changed.connect(mudou)
	if OS.has_feature("web"):
		c.editable = false
		c.mouse_filter = MOUSE_FILTER_IGNORE
		# Quem mostra o texto é o <input>, que é transparente e fica por cima.
		for n in ["font_uneditable_color", "font_placeholder_color"]:
			c.add_theme_color_override(n, Color.TRANSPARENT)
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


func _tampa() -> Placa:
	var s := Placa.nova("painel", 27 if retrato else 32, 0.34 if retrato else 0.42)
	s.content_margin_left = 27 if retrato else 38
	s.content_margin_right = s.content_margin_left
	return s


## A tampa de caixão que segura os controles por cima da cena.
func _folha(sep := 12) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _tampa())
	var v := _coluna(sep)
	p.add_child(v)
	return [p, v]


func _vao() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


## Uma carta do pacote, com o texto ou a foto. Serve para a mão e para as cartas da mesa 3D.
func _face(dados: Dictionary, pergunta: bool, tam: Vector2) -> Carta:
	if pergunta:
		return Carta.new("pergunta", tam, _trechos(dados.texto, []))
	var oculta: bool = dados.get("oculta", false)
	var c := Carta.new(Carta.nome_de(false, int(dados.get("nivel", 0))), tam, "" if oculta else dados.texto, oculta)
	var id := _imagem_de(dados)
	if id != "" and not oculta:
		c.foto = _imagem(id)
	return c


## A pergunta em pedaços, com as respostas escolhidas no lugar das lacunas.
func _trechos(pergunta: String, respostas: Array) -> Array:
	var lista := []
	var partes := pergunta.split("____")
	for i in partes.size():
		lista.append([partes[i], null])
		if i < partes.size() - 1:
			var r := "______"
			if i < respostas.size():
				r = str(respostas[i].texto).trim_suffix(".")
				if r == "":
					r = "(carta virada)" if respostas[i].get("oculta", false) else "(imagem)"
			lista.append([r, AMARELO])
	return lista


## Carta clicável. Várias cartas juntas são uma jogada só.
## Com vez de 0 em diante, ela chega de costas e vira, uma depois da outra.
func _carta_viva(chave: Variant, cartas: Array, tam: Vector2, acesa: bool, acao: Callable, marca := "", vez := -1) -> Control:
	const FOLGA := 26.0
	var passo := tam.x * 0.93
	var largura := tam.x + passo * (cartas.size() - 1)
	var vaga := Control.new()
	vaga.custom_minimum_size = Vector2(largura, tam.y + FOLGA + 14)
	vaga.mouse_filter = MOUSE_FILTER_PASS
	var b := Button.new()
	b.flat = true
	b.focus_mode = FOCUS_NONE
	b.mouse_filter = MOUSE_FILTER_PASS
	for e in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	b.size = Vector2(largura, tam.y)
	b.pivot_offset = Vector2(largura / 2, tam.y)
	b.disabled = not acao.is_valid()
	vaga.add_child(b)
	# Imagem inclinada fica com a borda serrilhada.
	var inclina := not cartas.any(func(c: Dictionary) -> bool: return _imagem_de(c) != "")
	var faces: Array[Carta] = []
	for i in cartas.size():
		var f := _face(cartas[i], false, tam)
		f.acesa = acesa
		f.fase = float(hash(str(chave) + str(i)) % 42) / 10.0
		f.position = Vector2(i * passo, 0)
		f.pivot_offset = tam / 2
		f.rotation = sin(hash(chave) % 50 + i * 2.0) * 0.012 if inclina else 0.0
		f.raios_no_fundo()
		if vez >= 0 and not cartas[i].get("oculta", false):
			f.volta = PI
			f.ready.connect(f.virar.bind(false, 0.25 + vez * 0.14))
		b.add_child(f)
		faces.append(f)
	# O toque não inclina: ele já marca a carta.
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION:
			for f in faces:
				f.inclinar(((e.position - f.position) / tam).clampf(0.0, 1.0)))
	b.mouse_exited.connect(func() -> void:
		for f in faces:
			f.endireitar())
	if marca.length() > 2:
		# Recado inteiro: fica no meio, em cima da carta.
		var n := _texto(marca, 15)
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
		n.add_theme_stylebox_override("normal", Placa.nova("vermelho", 7, 0.4))
		n.size = n.get_combined_minimum_size()
		n.position = Vector2((largura - n.size.x) / 2, -12)
		b.add_child(n)
	elif marca != "":
		var n := _texto(marca, 21, PAPEL, true)
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_theme_stylebox_override("normal", Placa.nova("vermelho", 4, 0.4))
		n.position = Vector2(largura - 30, -10)
		n.custom_minimum_size = Vector2(36, 34)
		b.add_child(n)
	var baixo := FOLGA
	var alto := 6.0
	b.position.y = alto if _altas.get(chave, false) else baixo
	var mover := func(y: float) -> void:
		b.create_tween().tween_property(b, "position:y", y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if acesa != _altas.get(chave, false):
		vaga.ready.connect(mover.bind(alto if acesa else baixo))
	_altas[chave] = acesa
	if acao.is_valid():
		b.pressed.connect(acao)
		if not acesa:
			b.mouse_entered.connect(mover.bind(baixo - 10.0))
			b.mouse_exited.connect(mover.bind(baixo))
	return vaga


## Fileira de cartas que rola para os lados quando não cabe.
func _fileira(cartas: Array, altura: float, vao := 8) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size.y = altura
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# Chifres, sol e franja passam da fileira.
	s.clip_contents = false
	var l := _linha(vao)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_PASS
	for c in cartas:
		l.add_child(c)
	s.add_child(l)
	return s


## Etiqueta de papel de cordel. A amarela é a de destaque.
func _papelzinho(destaque := false) -> Placa:
	var s := Placa.nova("papel", 5, 0.34, 0.35)
	s.content_margin_left = 11
	s.content_margin_right = 11
	if destaque:
		s.tom = Color(1.08, 0.86, 0.34)
	return s


## Folheto de papel que divide o texto de um botão ao lado dele, dentro de um painel.
func _folheto(margem := 12.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.mouse_filter = MOUSE_FILTER_PASS
	var s := Placa.nova("papel", margem, 0.5, 0.25)
	s.content_margin_left = margem + 5
	p.add_theme_stylebox_override("panel", s)
	return p


## A pergunta em cima da tela do celular, onde a carta inteira não cabe: as cores e a letra são as dela.
func _faixa_pergunta(t: String, tam := 23, respostas: Array = []) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Placa.nova("preto", 18 if retrato else 22))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	l.add_theme_font_override("normal_font", Carta.FONTE)
	l.add_theme_font_size_override("normal_font_size", tam)
	l.add_theme_color_override("default_color", OSSO)
	l.add_theme_constant_override("line_separation", -int(tam * 0.08))
	for x in _trechos(t, respostas):
		var limpo: String = x[0].replace("[", "[lb]")
		l.text += limpo if x[1] == null else "[color=#%s]%s[/color]" % [x[1].to_html(false), limpo]
	p.add_child(l)
	return p


## Aviso das cartas que subiram de nível nesta rodada.
func _faixa_subiu(carta: Dictionary) -> Control:
	var nivel: Array = NIVEIS[int(carta.nivel)]
	return _faixa_carta("Carta virou %s: " % nivel[0].to_lower(), carta)


func _faixa_carta(antes: String, carta: Dictionary) -> Control:
	var nivel: Array = NIVEIS[int(carta.nivel)]
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var s := Placa.nova("preto", 9, 0.36)
	s.content_margin_left = 14
	s.content_margin_right = 14
	p.add_theme_stylebox_override("panel", s)
	# No celular, o aviso precisa caber numa linha para não cobrir as plaquinhas.
	var limite := 22 if retrato else 48
	var t: String = carta.texto if carta.texto != "" else "carta de imagem"
	if t.length() > limite:
		t = t.left(limite - 2).strip_edges() + "..."
	p.add_child(_texto(antes + t, 15 if retrato else 17, nivel[2]))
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
	var posicao := Vector2i(rolagem.scroll_horizontal, rolagem.scroll_vertical) if is_instance_valid(rolagem) else Vector2i.ZERO
	# Noutra fase as cartas são outras: a fileira volta para o começo, onde está quem venceu.
	if estado.get("fase", "") != _fase_desenhada and tela == "sala":
		posicao = Vector2i.ZERO
		_fase_desenhada = estado.get("fase", "")
	rolagem = null
	for f in palco.get_children():
		palco.remove_child(f)
		f.queue_free()
	_esvaziar(etiquetas)
	_vaga = null
	var m := MarginContainer.new()
	m.mouse_filter = MOUSE_FILTER_IGNORE
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 12 if retrato else 24)
	palco.add_child(m)
	_por_cena()
	match tela:
		"editor": _tela_editor(m)
		"ajustes": _tela_ajustes(m)
		"codigo": _tela_codigo(m)
		"sala":
			if estado.is_empty():
				m.add_child(_texto("Entrando na sala...", 22))
			elif estado.fase == "lobby":
				if telao:
					_lobby_do_telao(m)
				else:
					_tela_lobby(m)
			elif no_podio:
				_tela_podio(m)
			else:
				_tela_jogo(m)
		_: _tela_inicio(m)
	var fim_da_fila: bool = tela == "sala" and estado.get("fase") == "revelando"
	if is_instance_valid(rolagem) and (posicao != Vector2i.ZERO or fim_da_fila):
		var alvo := rolagem
		await get_tree().process_frame
		if fim_da_fila and is_instance_valid(alvo):
			# A resposta que acabou de aparecer é sempre a que está à vista.
			alvo.scroll_horizontal = posicao.x
			alvo.create_tween().tween_property(alvo, "scroll_horizontal", int(alvo.get_h_scroll_bar().max_value), 0.3)
		elif is_instance_valid(alvo):
			alvo.scroll_horizontal = posicao.x
			alvo.scroll_vertical = posicao.y


## Diz à mesa 3D o que mostrar e de onde olhar.
func _por_cena() -> void:
	var sala := tela == "sala" and not estado.is_empty()
	if sala:
		mesa.mostrar(estado, _prazo)
	elif estado.is_empty():
		mesa.enfeitar()
	veu.visible = tela in ["editor", "ajustes", "codigo"]
	if veu.visible:
		mesa.olhar("editor")
	elif sala:
		mesa.olhar("sala" if estado.fase == "lobby" else "jogo")
	else:
		mesa.olhar("inicio")


## Plaquinhas com nome e pontos em cima de cada boneco.
func _por_etiquetas() -> void:
	for j in estado.jogadores:
		# No celular a sala tem pouco espaço: só o próprio boneco leva plaquinha.
		var eu := int(j.id) == int(estado.eu)
		if (eu or not retrato) if estado.fase == "lobby" else (not mesa.de_fora(int(j.id)) if no_podio else not eu):
			var p := _etiqueta(j)
			p.set_meta("id", int(j.id))
			p.position = Vector2(-999, -999)
			etiquetas.add_child(p)


func _etiqueta(j: Dictionary) -> Control:
	var lobby: bool = estado.fase == "lobby"
	var juiz: bool = not lobby and not no_podio and j.id == estado.juiz
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var s := _papelzinho(juiz)
	p.add_theme_stylebox_override("panel", s)
	p.draw.connect(_ondas.bind(p))
	p.set_meta("id", int(j.id))
	var l := _linha(7)
	p.add_child(l)
	var cheia: bool = retrato and estado.jogadores.size() > 7
	var partes := [[j.nome, 13 if cheia else (15 if retrato else 17), TINTA if j.online else APAGADO, false]]
	if not lobby:
		partes.append([str(int(j.pontos)), 15 if cheia else (19 if retrato else 22), TINTA, true])
	var nota := ""
	if j.get("subindo", false):
		nota = "subindo"
	elif not j.online:
		nota = "caiu"
	elif lobby and (j.id == estado.eu or estado.jogadores.size() <= (3 if retrato else 2)):
		nota = Figuras.TODAS[int(j.figura)].nome
	elif juiz:
		nota = "juiz"
	if j.online and not lobby and j.pronto and (not juiz or estado.fase == "passando") and estado.fase in ["passando", "jogando", "votando"]:
		nota = {"passando": "passou", "jogando": "jogou", "votando": "votou"}[estado.fase]
	elif not lobby and not no_podio and int(j.ganhou) != 0:
		nota = "%s%d" % ["+" if j.ganhou > 0 else "−", absi(int(j.ganhou))]
	# Com a mesa cheia, no celular só cabem o nome e os pontos.
	if cheia and int(j.id) != int(estado.eu):
		nota = ""
	if nota != "":
		partes.append([nota, 14, APAGADO if not juiz else TINTA, false])
	for x in partes:
		var t := _texto(x[0], x[1], x[2], x[3])
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(t)
	return p


func _mover_etiquetas() -> void:
	for x: Control in etiquetas.get_children():
		x.visible = mesa.a_vista(x.get_meta("id"))
	var fs := etiquetas.get_children().filter(func(x: Control) -> bool: return x.visible)
	# Quem está mais perto da câmera escolhe o lugar primeiro.
	fs.sort_custom(func(a: Control, b: Control) -> bool: return mesa.acima_de(a.get_meta("id")).y > mesa.acima_de(b.get_meta("id")).y)
	# No PC, a coluna da esquerda ocupa o canto de cima.
	var comeco := 6.0
	if not retrato and not estado.is_empty():
		comeco = 318.0 if estado.fase == "lobby" else (6.0 if no_podio else (240.0 if telao else 362.0))
	var fim := get_viewport_rect().size.x - 6
	# E, na sala, o painel da direita também.
	if not retrato and not estado.is_empty() and estado.fase == "lobby":
		fim -= 418
	elif not retrato and no_podio:
		fim -= 350
	elif not retrato and not estado.is_empty() and (telao or not estado.get("urna", []).is_empty()):
		fim -= 238
	if is_instance_valid(_vaga) and ferramentas.vertical and (retrato or not no_podio):
		fim -= 60
	# No pódio, o nome de quem venceu a noite ocupa o topo.
	var teto := 68.0 if no_podio else 4.0
	if is_instance_valid(_faixas) and not _faixas.is_queued_for_deletion():
		teto = _faixas.get_global_rect().end.y + 4
	var postas: Array[Rect2] = []
	var livre := func(r: Rect2) -> bool: return not postas.any(func(q: Rect2) -> bool: return r.grow(1).intersects(q))
	var agora := Time.get_ticks_msec()
	for f in fs:
		var alvo := mesa.acima_de(f.get_meta("id")) - Vector2(f.size.x / 2, f.size.y)
		var canto := Vector2(maxf(comeco, fim - f.size.x), 9999)
		var em := func(d: Vector2) -> Rect2: return Rect2((alvo + d).clamp(Vector2(comeco, teto), canto), f.size)
		# O desvio de antes continua valendo por um tempo, para a plaquinha não ficar pulando.
		var desvio: Vector2 = f.get_meta("desvio", Vector2.ZERO)
		if agora > f.get_meta("ate", 0) or not livre.call(em.call(desvio)):
			desvio = Vector2.ZERO
			for d in _desvios():
				if livre.call(em.call(d)):
					desvio = d
					break
			f.set_meta("desvio", desvio)
			f.set_meta("ate", agora + 1500)
		var r: Rect2 = em.call(desvio)
		postas.append(r)
		f.position = r.position


## Os lugares em volta da cabeça, do mais perto para o mais longe. Para cima é melhor que para baixo.
func _desvios() -> Array:
	if _em_volta.is_empty():
		for x in range(-190, 191, 10):
			for y in range(-200, 201, 8):
				_em_volta.append(Vector2(x, y))
		var custo := func(d: Vector2) -> float: return absf(d.x) + absf(d.y) * (1.0 if d.y < 0 else 1.5)
		_em_volta.sort_custom(func(p: Vector2, q: Vector2) -> bool: return custo.call(p) < custo.call(q))
	return _em_volta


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
	var f := _folha(12)
	var v: VBoxContainer = f[1]
	m.add_child(f[0])
	if retrato:
		f[0].size_flags_vertical = SIZE_SHRINK_END
	else:
		f[0].custom_minimum_size.x = 350
		f[0].size_flags_horizontal = SIZE_SHRINK_END
		f[0].size_flags_vertical = SIZE_SHRINK_CENTER
	v.add_child(_texto("O morto já esfriou, a carne ainda não. Complete a frase da pior maneira possível.", 18 if retrato else 20))
	v.add_child(_campo(minhas.nome, "Teu nome", 16, func(t: String) -> void:
		minhas.nome = t
		_salvar()))
	v.add_child(_botao_do_boneco())
	v.add_child(_botao("Criar sala", func() -> void: _entrar("criar"), codigo_digitado == ""))
	v.add_child(_texto("Já tem sala? Digita o código:", 17, CLARO))
	var l := _linha()
	var c := _campo(codigo_digitado, "Código", 4, func(t: String) -> void: codigo_digitado = t.to_upper())
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.text_submitted.connect(func(_t: String) -> void: _entrar("entrar"))
	l.add_child(c)
	l.add_child(_botao("Entrar", func() -> void: _entrar("entrar"), codigo_digitado != ""))
	v.add_child(l)
	v.add_child(_botao("Entrar pela live", func() -> void: _abrir(PainelFila.new(self)), false))
	var k := _linha()
	var cartas := _botao("Minhas cartas (%d)" % _total_minhas(), _abrir_editor, false)
	cartas.size_flags_horizontal = SIZE_EXPAND_FILL
	k.add_child(cartas)
	var som := BotaoIcone.new("som")
	som.pressed.connect(func() -> void: _abrir(PainelSom.new(self)))
	k.add_child(som)
	v.add_child(k)


## Quem a pessoa vai ser, com o retrato. Abre todos para escolher.
func _botao_do_boneco() -> Button:
	var qual := int(minhas.figura)
	var b := _botao("Escolher boneco" if qual < 0 else Figuras.TODAS[qual].nome, func() -> void: _abrir(PainelBonecos.new(self)), false)
	if qual >= 0:
		b.icon = PainelBonecos.retrato(qual)
		b.add_theme_constant_override("icon_max_width", 42)
		b.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.add_theme_constant_override("h_separation", 10)
		for e in ["normal", "hover", "pressed", "disabled"]:
			b.get_theme_stylebox(e).content_margin_top = 4
			b.get_theme_stylebox(e).content_margin_bottom = 4
	return b


func _escolher_boneco(qual: int) -> void:
	if estado.is_empty():
		minhas.figura = qual
		_salvar()
		_redesenhar()
	else:
		rede.enviar({"t": "figura", "qual": qual})


## Mostra um painel por cima de tudo, menos do aviso.
func _abrir(j: Janela) -> void:
	add_child(j)
	move_child(aviso, -1)


func _entrar(tipo: String) -> void:
	if str(minhas.nome).strip_edges() == "":
		_avisar("Escreve teu nome primeiro.")
		return
	if tipo == "entrar" and codigo_digitado.strip_edges().length() != 4:
		_avisar("O código tem 4 letras.")
		return
	rede.enviar({"t": tipo, "nome": minhas.nome, "codigo": codigo_digitado, "figura": int(minhas.figura)})
	if not conectado:
		_avisar("Conectando ao servidor...")


func _abrir_editor() -> void:
	tela = "editor"
	_redesenhar()


func _tela_lobby(m: Control) -> void:
	var dono: bool = estado.eu == estado.dono
	var caixa: BoxContainer = VBoxContainer.new() if retrato else HBoxContainer.new()
	caixa.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(caixa)
	var fa := _folha(4 if retrato else 8)
	var fb := _folha(8 if retrato else 10)
	caixa.add_child(fa[0])
	caixa.add_child(_vao_com_ferramentas(false))
	caixa.add_child(fb[0])
	if retrato:
		_faixas = fa[0]
	else:
		fa[0].custom_minimum_size.x = 284
		fa[0].size_flags_vertical = SIZE_SHRINK_BEGIN
		fb[0].custom_minimum_size.x = 394
		fb[0].size_flags_vertical = SIZE_SHRINK_END

	var a: VBoxContainer = fa[1]
	var b: VBoxContainer = fb[1]
	# Quem está na sala: o código, o convite, os bonecos e a plateia.
	var topo: BoxContainer = HBoxContainer.new() if retrato else VBoxContainer.new()
	topo.add_theme_constant_override("separation", 10)
	a.add_child(topo)
	var codigo := _coluna(-8)
	codigo.add_child(_texto("Código da sala", 16, CLARO))
	var letras := _texto(estado.codigo, 44 if retrato else 60, CERVEJA, true)
	letras.autowrap_mode = TextServer.AUTOWRAP_OFF
	codigo.add_child(letras)
	topo.add_child(codigo)
	var convite := _botao("Copiar convite", _copiar_convite, false)
	convite.size_flags_vertical = SIZE_SHRINK_CENTER
	topo.add_child(convite)
	a.add_child(_texto("Na mesa (%d): %s" % [estado.jogadores.size(), ", ".join(estado.jogadores.map(func(j: Dictionary) -> String:
		return j.nome + (" (subindo ao palco)" if j.get("subindo", false) else " (caiu)" if not j.online else (" (criou a sala)" if j.id == estado.dono else (" (robô)" if j.robo else "")))))], 16))
	var bonecos := _linha(6)
	bonecos.add_child(_botao("Boneco" if retrato else "Escolher boneco", func() -> void: _abrir(PainelBonecos.new(self)), false))
	var robos := bonecos if retrato else _linha(8)
	if dono:
		robos.add_child(_botao("Pôr robô", func() -> void: rede.enviar({"t": "robo"}), false, estado.jogadores.size() < 10))
		if estado.jogadores.any(func(j: Dictionary) -> bool: return j.robo):
			robos.add_child(_botao("Tirar", func() -> void: rede.enviar({"t": "robo", "tirar": true}), false))
	if retrato:
		b.add_child(bonecos)
	else:
		a.add_child(bonecos)
		a.add_child(robos)
	var fila: Array = plateia.get("fila", [])
	var live := _botao_plateia()
	if retrato:
		bonecos.add_child(live)
	else:
		a.add_child(live)
	_apertar(live)
	for x in bonecos.get_children() + robos.get_children():
		_apertar(x)
	if dono and not fila.is_empty():
		var n := fila.size()
		var chamar := _botao("1 pessoa da live quer jogar" if n == 1 else "%d da live querem jogar" % n, _abrir_plateia)
		_apertar(chamar)
		b.add_child(chamar)
	# O que vai ser jogado: o baralho, os ajustes e as cartas de vocês.
	b.add_child(_opcoes("Baralho", estado.baralhos.map(func(x: Dictionary) -> Array: return [x.id, x.nome]), estado.config.baralho, "baralho", dono))
	for x: Dictionary in estado.baralhos:
		if x.id == estado.config.baralho:
			b.add_child(_texto(x.texto, 16))
	if dono and Oficina.no.ponte:
		var of := _botao("Baralhos da oficina", func() -> void: _abrir(PainelOficina.new(self, false)), false)
		_apertar(of)
		b.add_child(of)
	var fim := "%d rodadas" % int(estado.config.rodadas) if estado.config.rodadas > 0 else "Até %d pontos" % int(estado.config.meta)
	var ajustes := _botao("Ajustes", func() -> void:
		tela = "ajustes"
		_redesenhar(), false)
	var cartas := _botao("Cartas (%d)" % _total_minhas() if retrato else "Minhas (%d)" % _total_minhas(), _abrir_editor, false)
	var resumo := "%d segundos por jogada. %s. %s." % [int(estado.config.tempo), "Só cartas leves" if estado.config.peso == "leve" else "Cartas leves e pesadas", _resumo_da_roleta()]
	if retrato:
		# No celular os dois botões dividem o mesmo folheto, para sobrar cena.
		b.add_child(_linha_de_papel(fim, resumo, [ajustes, cartas]))
	else:
		b.add_child(_linha_de_papel(fim, resumo, [ajustes]))
		b.add_child(_linha_de_papel("Cartas de vocês", _quantas(estado.nossas), [cartas]))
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
	_por_etiquetas()


func _quantas(c: Dictionary) -> String:
	var n := [int(c.perguntas), int(c.respostas)]
	if n[0] + n[1] == 0:
		return "Nenhuma ainda."
	return "%d %s e %d %s." % [n[0], "pergunta" if n[0] == 1 else "perguntas", n[1], "resposta" if n[1] == 1 else "respostas"]


## Folheto com um título, uma explicação e os botões que mexem naquilo.
func _linha_de_papel(titulo: String, texto: String, botoes: Array) -> Control:
	var p := _folheto(11)
	var l := _linha(8)
	p.add_child(l)
	var t := _coluna(-1)
	t.size_flags_vertical = SIZE_SHRINK_CENTER
	t.add_child(_texto(titulo, 17, TINTA, true))
	t.add_child(_texto(texto, 15, APAGADO))
	l.add_child(t)
	var v := _coluna(6)
	v.size_flags_horizontal = SIZE_SHRINK_END
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	l.add_child(v)
	for b: Button in botoes:
		_apertar(b)
		b.custom_minimum_size = Vector2(98, 44)
		v.add_child(b)
	return p


## Botão que divide a linha com outros.
func _apertar(b: Button) -> void:
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 16)
	for e in ["normal", "hover", "pressed", "disabled"]:
		b.get_theme_stylebox(e).content_margin_left = 8
		b.get_theme_stylebox(e).content_margin_right = 8


func _resumo_da_roleta() -> String:
	var n: int = estado.config.roleta.size()
	if n == 0:
		return "Sem roleta"
	return "Roleta com %s" % ("todas as regras" if n == estado.regras.size() else ("1 regra" if n == 1 else "%d regras" % n))


## Pontos, tempo da jogada e as regras que a roleta pode sortear. Só quem criou a sala muda; os outros leem.
func _tela_ajustes(m: Control) -> void:
	var dono: bool = estado.eu == estado.dono
	var ligadas: Array = estado.config.roleta
	var cols := _duas_colunas(m)
	var a: VBoxContainer = cols[0]
	var b: VBoxContainer = cols[1]
	if not retrato:
		a.size_flags_stretch_ratio = 1.14
	a.add_child(_texto("Ajustes da partida", 32 if retrato else 40, PAPEL, true))
	var f := _folha(10)
	a.add_child(f[0])
	var peso := _opcoes("Cartas", [["leve", "Só leves"], ["pesado", "Com as pesadas"]], estado.config.peso, "peso", dono)
	var ver := _opcoes("Respostas", [[true, "Uma por vez"], [false, "Todas juntas"]], estado.config.get("revelar", true), "revelar", dono)
	var cenario := _opcoes("Cenário", [["circo", "Circo"], ["boteco", "Boteco"], ["capela", "Capela"]], estado.config.get("cenario", "circo"), "cenario", dono)
	for par: Array in [[peso, ver], [cenario]]:
		if retrato:
			for x: Control in par:
				f[1].add_child(x)
		else:
			var l := _linha(16)
			for x: Control in par:
				l.add_child(x)
			f[1].add_child(l)
	# Pontos ou rodadas: escolher um desliga o outro.
	var fins: Array = estado.metas.map(func(n: float) -> Array: return [{"meta": int(n), "rodadas": 0}, "%d pontos" % int(n)])
	for n: float in estado.rodadas:
		if n > 0:
			fins.append([{"rodadas": int(n)}, "%d rodadas" % int(n)])
	var fim := {"rodadas": int(estado.config.rodadas)} if estado.config.rodadas > 0 else {"meta": int(estado.config.meta), "rodadas": 0}
	f[1].add_child(_opcoes("A partida vai até", fins, fim, "fim", dono, 0 if retrato else 4))
	f[1].add_child(_opcoes("Segundos por jogada", estado.tempos.map(func(t: float) -> Array: return [int(t), str(int(t))]), int(estado.config.tempo), "tempo", dono))
	f[1].add_child(_texto("Com mais de 4 respostas na mesa, quem julga ganha 3 segundos por resposta a mais.", 15, CLARO))
	if dono:
		var l := _linha(8)
		l.add_child(_botao("Todas as regras", func() -> void: _mudar_roleta(estado.regras.map(func(r: Dictionary) -> String: return r.id)), false, ligadas.size() < estado.regras.size()))
		l.add_child(_botao("Sem roleta", func() -> void: _mudar_roleta([]), false, not ligadas.is_empty()))
		for x in l.get_children():
			x.size_flags_horizontal = SIZE_EXPAND_FILL
			x.add_theme_font_size_override("font_size", 17)
		f[1].add_child(l)
	else:
		f[1].add_child(_texto("Só quem criou a sala muda isso.", 15, CLARO))
	var lista := _coluna(8)
	for regra in estado.regras:
		lista.add_child(_linha_regra(regra, ligadas.has(regra.id), dono))
	if retrato:
		# No celular não cabe tudo: os ajustes rolam junto com as regras.
		a.remove_child(f[0])
		lista.add_child(f[0])
		lista.move_child(f[0], 0)
	rolagem = _rolar(lista)
	b.add_child(rolagem)
	b.add_child(_botao("Pronto", func() -> void:
		tela = "sala"
		_redesenhar()))


func _mudar_roleta(ids: Array) -> void:
	rede.enviar({"t": "config", "roleta": ids})


func _linha_regra(regra: Dictionary, ligada: bool, dono: bool) -> Control:
	var p := _folheto()
	if not ligada:
		p.get_theme_stylebox("panel").tom = Color(0.70, 0.64, 0.60)
	var l := _linha(10)
	p.add_child(l)
	var t := _coluna(0)
	t.mouse_filter = MOUSE_FILTER_IGNORE
	t.add_child(_texto(regra.nome, 18, TINTA, true))
	t.add_child(_texto(regra.texto, 15, APAGADO if ligada else TINTA))
	l.add_child(t)
	if dono:
		var b := _botao("Tirar" if ligada else "Pôr", func() -> void:
			var ids: Array = estado.config.roleta.duplicate()
			if ligada:
				ids.erase(regra.id)
			else:
				ids.append(regra.id)
			_mudar_roleta(ids), false)
		if not ligada:
			_vestir(b, "azul")
		b.custom_minimum_size = Vector2(84, 46)
		b.add_theme_font_size_override("font_size", 16)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(b)
	elif not ligada:
		var fora := _texto("fora", 15, TINTA)
		fora.autowrap_mode = TextServer.AUTOWRAP_OFF
		fora.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(fora)
	return p


func _opcoes(titulo: String, itens: Array, atual: Variant, chave: String, ativo: bool, colunas := 0) -> Control:
	var v := _coluna(4)
	v.add_child(_texto(titulo, 15, CLARO))
	# Sem número de colunas, cada opção ocupa o que precisa e a linha se completa sozinha.
	var l: Container = GridContainer.new() if colunas > 0 else HFlowContainer.new()
	var juntas := maxi(colunas, itens.size() if itens.size() < 5 else 3)
	if colunas > 0:
		l.columns = colunas
	l.add_theme_constant_override("h_separation", 8)
	l.add_theme_constant_override("v_separation", 8)
	for i in itens:
		var escolhido: bool = i[0] == atual
		var b := _botao(i[1], func() -> void: rede.enviar({"t": "config"}.merged(i[0] if i[0] is Dictionary else {chave: i[0]})), false, ativo or escolhido)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 46
		b.add_theme_font_size_override("font_size", 15 if juntas > 2 or not retrato else 16)
		_vestir(b, "azul" if escolhido else "creme", (6 if juntas > 2 else 12) if retrato else 8)
		if not ativo:
			b.mouse_filter = MOUSE_FILTER_IGNORE
		l.add_child(b)
	v.add_child(l)
	return v


# --- Plateia ----------------------------------------------------------------

func _sentar_plateia(m: Dictionary) -> void:
	plateia = m
	mesa.arquibancada.sentar(m.gente)
	if m.gente.is_empty():
		mesa.arquibancada.limpar()


func _ao_vivo() -> bool:
	return plateia.get("canal") != null and plateia.get("canal", "") != ""


func _botao_plateia() -> Button:
	return _botao("Plateia (%d)" % int(plateia.total) if _ao_vivo() else ("Twitch" if retrato else "Plateia da Twitch"), _abrir_plateia, false)


func _abrir_plateia() -> void:
	_abrir(PainelTwitch.new(self))


# --- Microfone, gestos e som ------------------------------------------------------

func _por_ferramentas() -> void:
	ferramentas = BoxContainer.new()
	ferramentas.add_theme_constant_override("separation", 8)
	ferramentas.visible = false
	var mic := BotaoIcone.new("microfone", "V")
	mic.visible = Voz.existe()
	mic.button_down.connect(voz.apertar.bind(true))
	mic.button_up.connect(voz.apertar.bind(false))
	mic.pressed.connect(func() -> void:
		if voz.modo == "desligado":
			_abrir(PainelSom.new(self))
		elif voz.modo == "aberto":
			voz.calar(not voz.mudo)
			_avisar("Teu microfone está mudo." if voz.mudo else "A mesa está te ouvindo."))
	var gestos := BotaoIcone.new("gestos", "G")
	gestos.pressed.connect(_abrir_gestos)
	var som := BotaoIcone.new("som")
	som.pressed.connect(func() -> void: _abrir(PainelSom.new(self)))
	var camera := BotaoIcone.new("camera", "C")
	camera.name = "Camera"
	camera.pressed.connect(_trocar_camera)
	for b in [mic, gestos, camera, som]:
		ferramentas.add_child(b)
	add_child(ferramentas)
	voz.mudou.connect(func() -> void:
		if voz.erro != "" and voz.erro != get_meta("erro_voz", ""):
			_avisar(voz.erro)
		set_meta("erro_voz", voz.erro))


func _abrir_gestos() -> void:
	_abrir(PainelGestos.new(self))


## O espaço da cena, com o lugar dos três botões num canto dele.
func _vao_com_ferramentas(em_pe: bool) -> Control:
	var v := _vao()
	v.add_child(_lugar_das_ferramentas(em_pe))
	_vaga.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT if em_pe or retrato else PRESET_BOTTOM_LEFT)
	return v


func _lugar_das_ferramentas(em_pe: bool) -> Control:
	ferramentas.get_node("Camera").visible = _sou_da_mesa()
	var n := ferramentas.get_children().filter(func(b: Control) -> bool: return b.visible).size()
	_vaga = Control.new()
	_vaga.mouse_filter = MOUSE_FILTER_IGNORE
	_vaga.custom_minimum_size = Vector2(50, n * 58 - 8) if em_pe else Vector2(n * 58 - 8, 50)
	_vaga.size = _vaga.custom_minimum_size
	_vaga.size_flags_vertical = SIZE_SHRINK_BEGIN
	_vaga.size_flags_horizontal = SIZE_SHRINK_END
	ferramentas.vertical = em_pe
	ferramentas.reset_size()
	return _vaga


func _mover_ferramentas() -> void:
	ferramentas.visible = is_instance_valid(_vaga) and _vaga.is_inside_tree() and not telao
	if ferramentas.visible:
		ferramentas.position = _vaga.global_position
		ferramentas.modulate.a = palco.modulate.a
	elif voz.modo == "tecla" and not is_instance_valid(_vaga):
		voz.apertar(false)
	var quem := voz.falando()
	mesa.ouvir(quem)
	for e: Control in etiquetas.get_children():
		var n := snappedf(quem.get(e.get_meta("id"), 0.0), 0.05) if quem.has(e.get_meta("id")) else -1.0
		if e.get_meta("voz", -1.0) != n:
			e.set_meta("voz", n)
			e.queue_redraw()


## Duas ondas ao lado do nome de quem está falando.
func _ondas(p: Control) -> void:
	var n: float = p.get_meta("voz", -1.0)
	if n < 0.0:
		return
	for lado in [-1, 1]:
		var c := Vector2(0.0 if lado < 0 else p.size.x, p.size.y / 2)
		for i in 2:
			var r := 9.0 + i * 7.0 + n * 5.0
			p.draw_arc(c, r, -0.7 if lado > 0 else PI - 0.7, 0.7 if lado > 0 else PI + 0.7, 12, TINTA, 6.0, true)
			p.draw_arc(c, r, -0.7 if lado > 0 else PI - 0.7, 0.7 if lado > 0 else PI + 0.7, 12, CERVEJA, 3.0, true)


func _na_mesa() -> bool:
	return tela == "sala" and not telao and not estado.is_empty()


## No meio da partida, com a câmera nos olhos do próprio boneco ou atrás dele.
func _sou_da_mesa() -> bool:
	return _na_mesa() and estado.fase != "lobby" and not no_podio


func _trocar_camera() -> void:
	if _sou_da_mesa():
		mesa.eu.trocar()
		_redesenhar()


# As cartas da mão em primeira pessoa: os lugares delas na tela são os mesmos botões de sempre, só que quem
# aparece é a carta 3D que o boneco segura.
var _lugares := []


func _mover_mao() -> Array:
	var lista := []
	if mesa.eu.dentro():
		_lugares = _lugares.filter(func(x: Dictionary) -> bool: return is_instance_valid(x.botao) and x.botao.is_inside_tree())
		var larga := get_viewport_rect().size.x
		for x: Dictionary in _lugares:
			var r: Rect2 = x.botao.get_global_rect()
			# Um leque aberto: as da ponta inclinam e descem um pouco.
			var lado := (r.get_center().x - larga / 2) / (larga / 2)
			lista.append({"chave": x.chave, "dados": x.dados, "centro": r.get_center() + Vector2(0, lado * lado * 15.0), "tam": r.size, "giro": lado * 0.11, "apagada": x.apagada})
	return lista


# --- Apontar e olhar em volta ------------------------------------------------------

var _aponta_ate := 0
var _aponta_desde := 0
var _ultima_mira := {}
var _mandou_mira := 0
var _dedo := Vector2(-1, -1)


## Com a tecla apertada, aponta enquanto ela durar. Com um toque rápido ou pelo menu, por alguns segundos.
func _comecar_a_apontar(ms: int) -> void:
	_aponta_desde = Time.get_ticks_msec()
	_aponta_ate = _aponta_desde + ms
	_dedo = Vector2(-1, -1)


func _apontar() -> void:
	var toque := DisplayServer.is_touchscreen_available()
	var tela_ := get_viewport_rect().size
	var mouse := get_global_mouse_position()
	mesa.eu.ponteiro = (mouse / tela_ * 2.0 - Vector2.ONE).clampf(-1.0, 1.0) if not toque and get_window().has_focus() else Vector2.ZERO
	var agora := Time.get_ticks_msec()
	var ligado := agora < _aponta_ate and _sou_da_mesa() and mesa.eu.boneco != null
	mesa.eu.mirando = ligado
	if not ligado:
		if not _ultima_mira.is_empty():
			_ultima_mira = {}
			rede.enviar({"t": "apontar", "fim": true})
			if mesa.eu.boneco:
				mesa.eu.boneco.apontar(null)
		return
	var onde := mouse
	if toque:
		onde = _dedo if _dedo.x >= 0 else tela_ * Vector2(0.5, 0.33)
		mesa.eu.ponteiro = (onde / tela_ * 2.0 - Vector2.ONE).clampf(-1.0, 1.0) if _dedo.x >= 0 else Vector2.ZERO
	var alvo: Dictionary = mesa.eu.apontar(onde)
	var m := {"t": "apontar"}
	if alvo.has("para"):
		m.para = int(alvo.para)
	else:
		var p: Vector3 = (mesa.eu.boneco.transform.affine_inverse() * alvo.onde).snappedf(0.05)
		m.merge({"x": p.x, "y": p.y, "z": p.z})
	# Parado, repete de vez em quando, para os outros saberem que o braço continua erguido.
	if agora - _mandou_mira > (110 if m != _ultima_mira else 600):
		_mandou_mira = agora
		_ultima_mira = m
		rede.enviar(m)


## Arrastar a cena (botão direito no PC, dedo no celular) vira a cabeça do boneco.
func _unhandled_input(e: InputEvent) -> void:
	if not _sou_da_mesa():
		mesa.eu.arrastando = false
		return
	var toque := DisplayServer.is_touchscreen_available()
	if e is InputEventScreenTouch:
		_dedo = e.position if e.pressed else _dedo
		mesa.eu.arrastando = e.pressed
	elif e is InputEventScreenDrag:
		_dedo = e.position
		if Time.get_ticks_msec() >= _aponta_ate:
			mesa.eu.girar(e.relative, get_viewport_rect().size)
	elif e is InputEventMouseButton and not toque and e.button_index == MOUSE_BUTTON_RIGHT:
		mesa.eu.arrastando = e.pressed
	elif e is InputEventMouseMotion and not toque and mesa.eu.arrastando:
		mesa.eu.girar(e.relative, get_viewport_rect().size)


func _fazer_gesto(n: int) -> void:
	if _sou_da_mesa() and n < Gestos.TODOS.size() and Gestos.TODOS[n].id == "apontar":
		_comecar_a_apontar(6000 if DisplayServer.is_touchscreen_available() else 4000)
	elif _na_mesa() and n < Gestos.TODOS.size():
		rede.enviar({"t": "gesto", "n": n})


func _ver_gesto(de: int, n: int) -> void:
	if n < 0 or n >= Gestos.TODOS.size() or estado.is_empty():
		return
	var g: Dictionary = Gestos.TODOS[n]
	mesa.gesticular(de, n)
	if Gestos.SONS.has(g.id):
		Som.tocar(Gestos.SONS[g.id], 0.35)


## V fala, G abre os gestos, C troca a câmera, e de 1 a 8 cada gesto.
func _unhandled_key_input(e: InputEvent) -> void:
	if not _na_mesa() or e.is_echo():
		return
	if e.keycode == KEY_V:
		voz.apertar(e.pressed)
	elif e.keycode in [KEY_4, KEY_KP_4] and _sou_da_mesa():
		if e.pressed:
			_comecar_a_apontar(3600000)
		else:
			_aponta_ate = 0 if Time.get_ticks_msec() - _aponta_desde > 350 else Time.get_ticks_msec() + 2500
	elif e.pressed and not e.is_command_or_control_pressed() and not e.alt_pressed:
		if e.keycode == KEY_G:
			_abrir_gestos()
		elif e.keycode == KEY_C:
			_trocar_camera()
		var n: int = e.keycode - KEY_1 if e.keycode <= KEY_8 else e.keycode - KEY_KP_1
		if n >= 0 and n < 8:
			_fazer_gesto(n)


func _notification(o_que: int) -> void:
	# Quem troca de janela com a tecla apertada não fica com o microfone aberto.
	if o_que == NOTIFICATION_APPLICATION_FOCUS_OUT and voz:
		voz.apertar(false)
		_aponta_ate = 0


# --- Som ------------------------------------------------------------------------

## Cada aparelho guarda a sua escolha. Sem escolha, o celular fica quieto se houver tela de palco.
func _ajustar_som() -> void:
	var celular := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	Som.ajustar(minhas.volumes, minhas.som == 0.0 or minhas.som < 0.0 and celular and estado.get("telao", false))
	if voz:
		voz.ajustou_som()
	Som.musica(estado.config.get("cenario", "circo") if not estado.is_empty() else "menu")
	for b in ferramentas.get_children() if ferramentas else []:
		b.queue_redraw()


## O que mudou desde o estado anterior e faz barulho. O resto sai da própria cena.
func _soar(antes: Dictionary) -> void:
	Som.fundo(true)
	if antes.is_empty():
		return
	if estado.fase == "lobby" and antes.fase == "lobby" and estado.jogadores.size() > antes.jogadores.size():
		Som.tocar("sobe", 0.5)
	if antes.rodada != estado.rodada and estado.fase in ["passando", "jogando"]:
		Som.tocar("baralho", 0.5, 0.05, 6.8 if estado.regra != null else 0.0)
	if antes.rodada == estado.rodada and antes.fase != estado.fase and estado.fase in ["resultado", "fim"]:
		if estado.juiz != null:
			Som.tocar("martelo", 0.9)
		Som.tocar("vitoria", 0.8, 0.0, 0.45)
		if estado.jogadores.any(func(j: Dictionary) -> bool: return int(j.ganhou) < 0):
			Som.tocar("acabou_tempo", 0.5, 0.05, 1.6)


## Os últimos segundos batem para quem ainda tem o que fazer, e na tela de palco.
func _bater_relogio() -> void:
	if _tempo_acabou or estado.is_empty() or estado.fase not in ["passando", "jogando", "votando", "julgando"]:
		return
	var s := ceili((_prazo - Time.get_ticks_msec()) / 1000.0)
	if s != _batida:
		_batida = s
		if s <= 5 and s > 0 and (telao or _falto_eu()):
			Som.tocar("relogio", 0.9, 0.0)


func _tocar_sino(m: Dictionary) -> void:
	Som.tocar("sino", 0.9, 0.02)
	mesa.tocar_sino(m.para)
	if not telao and m.para.any(func(x: float) -> bool: return x == estado.get("eu")):
		_avisar("%s tocou o sino. Joga logo!" % _nome(m.de))
		if OS.has_feature("web"):
			JavaScriptBridge.eval("navigator.vibrate&&navigator.vibrate([70,50,70])")


# --- Uma resposta por vez -------------------------------------------------------

func _resposta_tal() -> String:
	return "Resposta %d de %d" % [estado.jogadas.size(), int(estado.get("respostas", 0))]


## Quem passa as respostas: o juiz ou, sem juiz, quem criou a sala.
func _passo_eu() -> bool:
	return not telao and estado.eu == (estado.juiz if estado.juiz != null else estado.dono)


func _faltam() -> Array:
	return estado.jogadores.filter(func(j: Dictionary) -> bool: return j.online and not j.pronto).map(func(j: Dictionary) -> String: return j.nome)


# --- Tela de palco ------------------------------------------------------------

func _site() -> String:
	return rede.url_http().trim_prefix("https://").trim_prefix("http://")


func _lobby_do_telao(m: Control) -> void:
	var caixa: BoxContainer = VBoxContainer.new() if retrato else HBoxContainer.new()
	caixa.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(caixa)
	var fa := _folha(6)
	caixa.add_child(fa[0])
	caixa.add_child(_vao())
	fa[1].add_child(_texto("Para jogar", 30, CERVEJA, true))
	fa[1].add_child(_texto("Entra em %s e digita o código:" % _site(), 17))
	var letras := _texto(estado.codigo, 62, PAPEL, true)
	letras.autowrap_mode = TextServer.AUTOWRAP_OFF
	fa[1].add_child(letras)
	fa[1].add_child(_texto("Na mesa: %s." % ", ".join(estado.jogadores.map(func(j: Dictionary) -> String: return j.nome)), 16, CLARO))
	if not retrato:
		fa[0].custom_minimum_size.x = 270
		fa[0].size_flags_vertical = SIZE_SHRINK_BEGIN
	if _ao_vivo():
		var fb := _folha(8)
		caixa.add_child(fb[0])
		fb[1].add_child(_texto("Joga pelo chat", 30, CERVEJA, true))
		fb[1].add_child(_texto("Tu já está na plateia. Escreve no chat de %s:" % plateia.nome, 17))
		for c: Array in PainelTwitch.COMANDOS:
			var l := _coluna(-3)
			l.add_child(_texto(c[0], 19, PAPEL, true))
			l.add_child(_texto(c[1], 15, CLARO))
			fb[1].add_child(l)
		var n := int(plateia.total)
		if n > 0:
			fb[1].add_child(_texto("1 pessoa na plateia" if n == 1 else "%d pessoas na plateia" % n, 17, CERVEJA))
		if not retrato:
			fb[0].custom_minimum_size.x = 310
			fb[0].size_flags_vertical = SIZE_SHRINK_BEGIN
	_por_etiquetas()


## O que o chat pode fazer agora. Só aparece na tela de palco com a Twitch ligada.
func _chamada_da_live() -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Placa.nova("papel", 12, 0.5, 0.3))
	p.visible = _ao_vivo()
	var v := _coluna(1)
	p.add_child(v)
	var frase: Array = ["No chat", "!tomate, !flor, !vaia e !palmas caem na mesa."]
	if estado.fase in ["julgando", "votando"] and estado.jogadas.size() > 1:
		frase = ["Qual é a melhor?", "Digita no chat o número da resposta, de 1 a %d." % estado.jogadas.size()]
	elif estado.fase == "fim":
		frase = ["Quer jogar a próxima?", "Abre %s, toca em Entrar pela live e diz o canal %s." % [_site(), plateia.get("nome", "")]]
	v.add_child(_texto(frase[0], 18, BRASA, true))
	v.add_child(_texto(frase[1], 15, TINTA))
	if estado.fase in ["julgando", "votando"]:
		var n := _texto("", 15, APAGADO)
		n.add_to_group("favoritas")
		v.add_child(n)
		_contar_urna.call_deferred()
	return p


func _titulo_do_telao() -> String:
	match estado.fase:
		"resultado": return _ganhos()
		"fim": return "%s o velório!" % _campeoes()
		"revelando": return _resposta_tal()
		"julgando": return "%s está escolhendo a pior" % _nome(estado.juiz)
		"votando": return "A mesa vota na pior de todas"
	var faltam := _faltam()
	var oque := "passar a carta" if estado.fase == "passando" else "jogar"
	if faltam.size() in [1, 2]:
		return "Só %s %s %s" % ["falta" if faltam.size() == 1 else "faltam", " e ".join(faltam), oque]
	return "Cada um passa uma carta" if estado.fase == "passando" else "A mesa está escolhendo as cartas"


## Na TV ninguém rola a tela: as cartas encolhem até caber. Se nem assim, a fileira passeia sozinha.
func _tamanho_no_telao() -> Vector2:
	var n := 0
	for g in estado.jogadas:
		n += g.cartas.size()
	var w := clampf((get_viewport_rect().size.x - 60) / maxi(1, n) - 14, 112, 145)
	return Vector2(w, roundf(w * 1.4))


func _passear(_d: float) -> void:
	if is_instance_valid(rolagem) and estado.get("fase") != "revelando":
		for eixo in ["h", "v"]:
			var barra: ScrollBar = rolagem.get_h_scroll_bar() if eixo == "h" else rolagem.get_v_scroll_bar()
			var sobra := barra.max_value - barra.page
			if sobra > 4:
				# Vai e volta devagar, parando um pouco em cada ponta.
				barra.value = sobra * smoothstep(0.15, 0.85, pingpong(Time.get_ticks_msec() / 1000.0 / (3.0 + sobra / 60.0), 1.0))
	if is_instance_valid(_tela_cheia):
		var calado: bool = OS.has_feature("web") and Time.get_ticks_msec() > 3000 and _tocou == 0 and JavaScriptBridge.eval("window.velorioSom.state") != "running"
		_tela_cheia.text = "Ligar o som" if calado else "Tela cheia"
		_tela_cheia.visible = calado or Time.get_ticks_msec() - _mexeu < 3000 and get_window().mode != Window.MODE_FULLSCREEN


## Só aparece quando alguém mexe o mouse, para não sair na live.
func _por_tela_cheia() -> void:
	if is_instance_valid(_tela_cheia):
		return
	_tela_cheia = _botao("Tela cheia", func() -> void:
		if _tela_cheia.text == "Tela cheia":
			get_window().mode = Window.MODE_FULLSCREEN)
	# O navegador só solta o som depois de um toque. No OBS e afins ele já vem solto.
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.velorioSom=new AudioContext()")
	_tela_cheia.set_anchors_and_offsets_preset(PRESET_CENTER)
	_tela_cheia.grow_horizontal = GROW_DIRECTION_BOTH
	_tela_cheia.visible = false
	add_child(_tela_cheia)


func _input(e: InputEvent) -> void:
	if telao and (e is InputEventMouseMotion or e is InputEventScreenTouch):
		_mexeu = Time.get_ticks_msec()
	if telao and (e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventKey):
		_tocou = 1


## As três regras que a plateia está votando, com os votos ao vivo.
func _painel_urna() -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Placa.nova("papel", 12, 0.5, 0.3))
	var v := _coluna(1)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(_texto("A live escolhe a próxima regra: digita a letra" if not retrato else "A live escolhe a próxima regra", 14, BRASA))
	# No celular as três ficam lado a lado, para não tapar os bonecos.
	var lugar: Control = v
	if retrato:
		lugar = _linha(6)
		v.add_child(lugar)
	for i in estado.urna.size():
		var l: BoxContainer = _coluna(-4) if retrato else _linha(8)
		l.mouse_filter = MOUSE_FILTER_IGNORE
		var nome := _texto("%s) %s" % ["ABC"[i], estado.urna[i].nome], 12 if retrato else 16, TINTA, true)
		nome.size_flags_horizontal = SIZE_EXPAND_FILL
		nome.autowrap_mode = TextServer.AUTOWRAP_OFF
		var n := _texto("0", 19, TINTA, true)
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
		if retrato:
			nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_to_group("votos")
		n.set_meta("i", i)
		l.add_child(nome)
		l.add_child(n)
		lugar.add_child(l)
	_contar_urna.call_deferred()
	return p


func _contar_urna() -> void:
	for n in get_tree().get_nodes_in_group("votos"):
		if n.get_meta("i") < _urna.size():
			n.text = str(int(_urna[n.get_meta("i")]))
	for n in get_tree().get_nodes_in_group("favoritas"):
		n.text = "Ninguém votou ainda." if _favoritas == 0 else ("1 voto." if _favoritas == 1 else "%d votos." % _favoritas)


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
	var nomes: Array = estado.jogadores.filter(func(j: Dictionary) -> bool: return estado.campeoes.has(j.id)).map(func(j: Dictionary) -> String: return j.nome)
	return " e ".join(nomes) + (" venceram" if nomes.size() > 1 else " venceu")


func _faixa_regra() -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var s := Placa.nova("vermelho", 10)
	s.content_margin_left = 14
	s.content_margin_right = 14
	p.add_theme_stylebox_override("panel", s)
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_color_override("default_color", PAPEL)
	l.add_theme_font_override("bold_font", FONTE_TITULO)
	l.add_theme_font_size_override("bold_font_size", 17 if retrato else 20)
	l.add_theme_font_size_override("normal_font_size", 15 if retrato else 17)
	for regra in estado.roleta:
		if regra.id == estado.regra:
			l.text = "[b]%s[/b]%s%s" % [regra.nome, "  " if retrato else "\n", regra.texto]
	p.add_child(l)
	p.visible = l.text != ""
	# Enquanto a roleta gira, a regra ainda é surpresa.
	if is_instance_valid(roleta) and not roleta.is_queued_for_deletion():
		p.modulate.a = 0.0
		roleta.acabou.connect(p.set_modulate.bind(Color.WHITE))
	return p


func _estou_pronto() -> bool:
	return estado.jogadores.any(func(j: Dictionary) -> bool: return j.id == estado.eu and j.pronto)


## Se é a minha vez de escolher algo nesta fase.
func _falto_eu() -> bool:
	match estado.fase:
		"passando", "votando": return not _estou_pronto()
		"jogando": return estado.eu != estado.juiz and not _estou_pronto()
		"julgando": return estado.eu == estado.juiz
	return false


## Uma vez por partida, cada um troca quantas cartas quiser da mão.
func _modo_troca(sim: bool) -> void:
	trocando = sim
	selecao.clear()
	if sim:
		_avisar("Dá para trocar uma vez por partida, quantas cartas quiser.")
	_redesenhar()


func _trocar_mao() -> void:
	Som.tocar("baralho", 0.6)
	rede.enviar({"t": "trocar", "ids": selecao})


## Na partida rápida, quanto falta para acabar.
func _contagem_de_rodadas() -> Control:
	var total := int(estado.config.rodadas)
	var atual := mini(total, int(estado.feitas) + (0 if estado.fase in ["resultado", "fim"] else 1))
	var t := _texto("Última rodada" if atual == total else "Rodada %d de %d" % [atual, total], 17, CERVEJA, true)
	t.add_theme_color_override("font_outline_color", TINTA)
	t.add_theme_constant_override("outline_size", 8)
	return t


## Manda ao servidor o que está marcado. Devolve false se a escolha está incompleta.
func _confirmar() -> bool:
	if trocando or selecao.size() != (int(estado.lacunas) if estado.fase == "jogando" else 1):
		return false
	Som.tocar("carta_joga", 0.9)
	match estado.fase:
		"passando": rede.enviar({"t": "passar", "id": selecao[0]})
		"votando": rede.enviar({"t": "votar", "indice": selecao[0]})
		"jogando": rede.enviar({"t": "jogar", "ids": selecao})
		"julgando": rede.enviar({"t": "escolher", "indice": selecao[0]})
	return true


## Se a carta já está marcada, vale ela. Senão, o servidor escolhe.
func _ao_acabar_tempo() -> void:
	if tela == "sala" and not estado.is_empty() and _falto_eu() and not _confirmar():
		_avisar("O tempo acabou. O jogo escolhe por ti.")
		Som.tocar("acabou_tempo", 0.6)


func _tela_jogo(m: Control) -> void:
	var fase: String = estado.fase
	var dono: bool = estado.eu == estado.dono
	var juiz: bool = estado.eu == estado.juiz
	var n := int(estado.lacunas)
	var pronto := telao or _estou_pronto()

	var titulo := ""
	match "telao" if telao else fase:
		"telao":
			titulo = _titulo_do_telao()
		"passando":
			titulo = "Carta separada. Esperando os outros." if pronto else "Escolhe uma carta para passar para %s" % _a_esquerda()
		"votando":
			titulo = "Voto dado. Esperando os outros." if pronto else "Vota na pior de todas"
		"jogando":
			if juiz:
				titulo = "Tu é o juiz. Apressa esse povo." if _faltam().size() > 0 else "Tu é o juiz."
			elif pronto:
				titulo = "Carta na mesa. Esperando os outros."
			elif trocando:
				titulo = "Marca as que vão embora"
			else:
				titulo = "Escolhe tua carta" if n == 1 else "Escolhe %d cartas, na ordem" % n
		"revelando":
			titulo = _resposta_tal()
			if _passo_eu():
				titulo = "Lê em voz alta. " + titulo
		"julgando":
			titulo = "Escolhe a pior de todas" if juiz else "%s está julgando vocês" % _nome(estado.juiz)
		"resultado":
			titulo = _ganhos()
		"fim":
			titulo = "%s o velório!" % _campeoes()

	# As cartas de baixo: a mão enquanto se joga, depois as jogadas da mesa.
	var cartas := []
	var legendas := false
	# Na primeira vez que as jogadas aparecem, elas chegam de costas e viram.
	var marca_virada := "%s-%d" % [estado.codigo, int(estado.rodada)]
	if _reveladas != marca_virada:
		_reveladas = marca_virada
		_viradas = 0
	var ja := _viradas
	_viradas = maxi(ja, estado.jogadas.size()) if fase not in ["passando", "jogando"] else 0
	var nova_na_mesa := _viradas > ja
	var escolhidas := []
	var tam := Vector2(140, 198) if not retrato else Vector2(145, 203)
	if telao:
		tam = _tamanho_no_telao()
	var nos_olhos: bool = mesa.eu.ligada and mesa.eu.boneco != null
	_lugares = []
	if fase in ["passando", "jogando"]:
		for c in estado.mao:
			var id := int(c.id)
			var pos := selecao.find(id)
			var pode := not pronto
			var k := _carta_viva("m%d" % id, [c], tam, pos >= 0, _marcar.bind(id) if pode else Callable(), str(pos + 1) if pos >= 0 and n > 1 and fase == "jogando" and not trocando else "")
			if nos_olhos:
				# Quem aparece é a carta 3D que o boneco segura: veja _mover_mao.
				var botao: Button = k.get_child(0)
				botao.get_child(0).visible = false
				_lugares.append({"chave": id, "dados": c, "botao": botao, "apagada": not pode})
			elif not pode:
				k.modulate = Color(0.72, 0.72, 0.78)
			cartas.append(k)
		for id in selecao if fase == "jogando" and not trocando else []:
			escolhidas.append_array(estado.mao.filter(func(c: Dictionary) -> bool: return int(c.id) == id))
	else:
		for i in estado.jogadas.size():
			var g: Dictionary = estado.jogadas[i]
			var venceu: bool = g.get("venceu", false)
			var minha: bool = fase == "votando" and i == int(estado.minha)
			var pode: bool = (juiz and fase == "julgando") or (fase == "votando" and not pronto and not minha)
			var acesa: bool = venceu or selecao.has(i) or fase == "revelando" and i == estado.jogadas.size() - 1
			var v := _coluna(0)
			v.size_flags_horizontal = SIZE_SHRINK_CENTER
			v.mouse_filter = MOUSE_FILTER_PASS
			v.add_child(_carta_viva("j%d-%d" % [int(estado.rodada), i], g.cartas, tam, acesa, _marcar.bind(i) if pode else Callable(), "Plateia +1" if g.get("favorita", false) else (str(i + 1) if _ao_vivo() and fase in ["julgando", "votando"] else ""), i - ja if i >= ja else -1))
			var legenda: String = "Tua carta" if minha else g.get("autor", "")
			if g.has("votos"):
				legenda += " · %d %s" % [int(g.votos), "voto" if int(g.votos) == 1 else "votos"]
			if legenda != "":
				legendas = true
				v.add_child(_nome_na_carta(legenda, venceu))
			if acesa and escolhidas.is_empty():
				escolhidas = g.cartas
			# Quem venceu vem primeiro, para não ficar escondido fora da tela.
			if venceu:
				cartas.push_front(v)
			else:
				cartas.append(v)

	var pilha := _coluna(8)
	pilha.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(pilha)
	var pergunta: Control
	if retrato:
		pergunta = _faixa_pergunta(estado.pergunta, 20, escolhidas)
	else:
		# A carta de verdade, com a folga da sombra em volta.
		# Com avisos embaixo dela, encolhe para as cartas da mesa não saírem da tela.
		var sobra := get_viewport_rect().size.y - tam.y - (172 if legendas else 146) - 44 * mini(3, estado.subiram.size() + mini(1, estado.derrubadas.size())) - (62 if estado.regra else 0) - (24 if estado.config.rodadas > 0 else 0) - (24 if not estado.derrubadas.is_empty() else 0)
		var alto := clampf(sobra, 160.0, PERGUNTA)
		var carta := Carta.new("pergunta", Vector2(alto / 1.4, alto), _trechos(estado.pergunta, escolhidas))
		pergunta = MarginContainer.new()
		pergunta.mouse_filter = MOUSE_FILTER_IGNORE
		pergunta.add_theme_constant_override("margin_bottom", 8)
		carta.size_flags_horizontal = SIZE_SHRINK_BEGIN
		pergunta.add_child(carta)
	var sair := _botao("Sair", _sair, false)
	var topo := _linha(10)
	topo.mouse_filter = MOUSE_FILTER_IGNORE
	var avisos := _coluna(8)
	avisos.mouse_filter = MOUSE_FILTER_IGNORE
	avisos.add_child(pergunta)
	# No celular a pergunta ocupa o topo: as plaquinhas de nome ficam abaixo dela.
	if retrato:
		_faixas = avisos
	if estado.config.rodadas > 0:
		avisos.add_child(_contagem_de_rodadas())
	avisos.add_child(_faixa_regra())
	for c in estado.derrubadas.slice(0, 1):
		avisos.add_child(_faixa_carta("+1 por derrubar a lendária: " if not retrato else "+1, caiu a lendária: ", c))
	for c in estado.subiram.slice(0, (2 if retrato else 3) - mini(1, estado.derrubadas.size())):
		avisos.add_child(_faixa_subiu(c))
	topo.add_child(avisos)
	if not retrato:
		avisos.custom_minimum_size.x = 330
		avisos.size_flags_horizontal = SIZE_SHRINK_BEGIN
		topo.add_child(_vao())
	var canto: Control
	if telao and not retrato:
		canto = _coluna(8)
		canto.custom_minimum_size.x = 224
		canto.size_flags_horizontal = SIZE_SHRINK_END
		canto.size_flags_vertical = SIZE_SHRINK_BEGIN
		canto.add_child(_chamada_da_live())
		topo.add_child(canto)
	if not estado.get("urna", []).is_empty():
		var urna := _painel_urna()
		if canto:
			canto.add_child(urna)
		elif retrato:
			avisos.add_child(urna)
		else:
			urna.custom_minimum_size.x = 224
			urna.size_flags_vertical = SIZE_SHRINK_BEGIN
			topo.add_child(urna)
	if not retrato and not telao:
		topo.add_child(_lugar_das_ferramentas(true))
	pilha.add_child(topo)
	pilha.add_child(_vao_com_ferramentas(true) if retrato and not telao else _vao())

	if nova_na_mesa:
		for k in mini(3, _viradas - ja):
			Som.tocar("carta_vira", 0.9, 0.06, 0.25 + k * 0.14)
	var l := _linha(10)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	for j in estado.jogadores:
		if j.id == estado.eu:
			var minha := _etiqueta(j)
			minha.size_flags_vertical = SIZE_SHRINK_CENTER
			l.add_child(minha)
	if fase in ["passando", "jogando", "votando", "julgando"]:
		var relogio := Relogio.new(_prazo, estado.duracao)
		relogio.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(relogio)
	var recado := _texto(titulo, 19 if retrato else 26, PAPEL, true)
	recado.size_flags_horizontal = SIZE_EXPAND_FILL
	recado.size_flags_vertical = SIZE_SHRINK_CENTER
	recado.add_theme_constant_override("line_spacing", -4)
	recado.add_theme_color_override("font_outline_color", TINTA)
	recado.add_theme_constant_override("outline_size", 9)
	l.add_child(recado)
	var acoes := l
	if retrato:
		acoes = _linha(10)
	if telao:
		sair.free()
		if retrato:
			acoes.add_child(_chamada_da_live())
	else:
		acoes.add_child(sair)
	var acao: Button
	if not telao and not retrato and _ao_vivo():
		acoes.add_child(_botao_plateia())
	if fase == "passando" and not pronto:
		acao = _botao("Passar carta", _confirmar, true, selecao.size() == 1)
	elif fase == "votando" and not pronto:
		acao = _botao("Votar nessa", _confirmar, true, selecao.size() == 1)
	elif fase == "revelando" and _passo_eu():
		acao = _botao("Próxima" if estado.jogadas.size() < int(estado.get("respostas", 0)) else {"mesa": "Votar", "sorteio": "Ver quem ganhou"}.get(estado.regra, "Escolher"), func() -> void: rede.enviar({"t": "mostrar"}))
	elif fase == "jogando" and juiz and int(estado.get("sinos", 0)) > 0 and _faltam().size() > 0:
		acao = _botao("Tocar o sino (%d)" % int(estado.sinos), func() -> void: rede.enviar({"t": "sino"}))
	elif fase == "jogando" and trocando:
		acoes.add_child(_botao("Voltar", _modo_troca.bind(false), false))
		acao = _botao("Trocar %d" % selecao.size() if selecao.size() > 0 else "Trocar", _trocar_mao, true, selecao.size() > 0)
	elif fase == "jogando" and not pronto:
		if not estado.trocou and estado.regra != "cegas":
			acoes.add_child(_botao("Trocar", _modo_troca.bind(true), false))
		acao = _botao("Jogar", _confirmar, true, selecao.size() == n)
	elif fase == "julgando" and juiz:
		acao = _botao("Essa venceu", _confirmar, true, selecao.size() == 1)
	elif fase == "resultado" and (juiz or dono):
		acao = _botao("Próxima rodada", func() -> void: rede.enviar({"t": "proxima"}))
	elif fase == "fim" and dono:
		acao = _botao("Jogar de novo", func() -> void: rede.enviar({"t": "denovo"}))
	if acao:
		acao.custom_minimum_size.x = 120 if retrato else 170
		if retrato:
			acao.size_flags_horizontal = SIZE_EXPAND_FILL
		acoes.add_child(acao)
	pilha.add_child(l)
	if not telao or not cartas.is_empty():
		rolagem = _fileira(cartas, tam.y + (62 if legendas else 36), (-10 if retrato else -14) if nos_olhos and fase in ["passando", "jogando"] else 8)
		pilha.add_child(rolagem)
	if retrato:
		pilha.add_child(acoes)
	_por_etiquetas()


## O fim da noite: o pódio no palco e as melhores respostas do lado (no celular, embaixo).
func _tela_podio(m: Control) -> void:
	var titulo := _texto("%s o velório!" % _campeoes(), 28 if retrato else 38, CERVEJA, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_color_override("font_outline_color", TINTA)
	titulo.add_theme_constant_override("outline_size", 11)
	var recado := _texto("As melhores respostas da noite", 19 if retrato else 20, PAPEL, true)
	recado.add_theme_color_override("font_outline_color", TINTA)
	recado.add_theme_constant_override("outline_size", 9)
	var tam := Vector2(150, 210) if retrato else Vector2(140, 196)
	var grupos := []
	for g in estado.melhores:
		var v := _coluna(0)
		v.size_flags_horizontal = SIZE_SHRINK_CENTER
		v.mouse_filter = MOUSE_FILTER_PASS
		var par := _linha(8)
		par.mouse_filter = MOUSE_FILTER_PASS
		for c in _piada(g, tam):
			par.add_child(c)
		v.add_child(par)
		v.add_child(_nome_na_carta(g.autor, false))
		grupos.append(v)
	var acoes := _linha(10)
	var dono: bool = estado.eu == estado.dono
	if telao:
		acoes.add_child(_chamada_da_live())
	else:
		acoes.add_child(_botao("Sair", _sair, false))
		var mandar := _botao("Mandar no grupo", _abrir_cartaz, not dono)
		mandar.size_flags_horizontal = SIZE_EXPAND_FILL
		if retrato:
			_apertar(mandar)
		acoes.add_child(mandar)
	var outra: Button
	if dono:
		outra = _botao("De novo" if retrato else "Jogar de novo", func() -> void: rede.enviar({"t": "denovo"}))
	if retrato:
		var pilha := _coluna(6)
		pilha.mouse_filter = MOUSE_FILTER_IGNORE
		m.add_child(pilha)
		if outra:
			acoes.add_child(outra)
		for c in [titulo, _vao_com_ferramentas(true), recado]:
			pilha.add_child(c)
		rolagem = _fileira(grupos, tam.y + 44)
		pilha.add_child(rolagem)
		pilha.add_child(acoes)
	else:
		var lados := _linha(20)
		lados.mouse_filter = MOUSE_FILTER_IGNORE
		m.add_child(lados)
		titulo.size_flags_horizontal = SIZE_EXPAND_FILL
		var palquinho := _coluna(0)
		palquinho.mouse_filter = MOUSE_FILTER_IGNORE
		palquinho.add_child(titulo)
		palquinho.add_child(_vao_com_ferramentas(false))
		lados.add_child(palquinho)
		var coluna := _coluna(10)
		coluna.size_flags_horizontal = SIZE_FILL
		coluna.custom_minimum_size.x = 322
		lados.add_child(coluna)
		coluna.add_child(recado)
		var mural := HFlowContainer.new()
		mural.alignment = FlowContainer.ALIGNMENT_CENTER
		mural.mouse_filter = MOUSE_FILTER_PASS
		mural.add_theme_constant_override("h_separation", 8)
		mural.add_theme_constant_override("v_separation", 10)
		for g in grupos:
			mural.add_child(g)
		rolagem = _rolar(mural)
		coluna.add_child(rolagem)
		coluna.add_child(acoes)
		if outra:
			coluna.add_child(outra)
	_por_etiquetas()


## Uma resposta da noite: a pergunta já respondida e, quando a resposta tem foto, a carta dela do lado.
func _piada(g: Dictionary, tam: Vector2) -> Array:
	var lista := [Carta.new("pergunta", tam, _trechos(g.pergunta, g.cartas))]
	# Pergunta sem lacuna não mostra a resposta, então a carta vai junto.
	if not g.pergunta.contains("____") or g.cartas.any(func(c: Dictionary) -> bool: return _imagem_de(c) != ""):
		for c in g.cartas:
			lista.append(_face(c, false, tam))
	return lista


func _abrir_cartaz() -> void:
	if is_instance_valid(cartaz):
		return
	var ordem: Array = estado.jogadores.duplicate()
	ordem.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pontos > b.pontos)
	cartaz = Cartaz.new(self, "%s o velório!" % _campeoes(), ordem, estado.melhores)
	add_child(cartaz)
	move_child(aviso, -1)


func _nome_na_carta(nome: String, venceu: bool) -> Control:
	var l := _texto(nome, 16, TINTA)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = SIZE_SHRINK_CENTER
	var s := _papelzinho(venceu)
	l.add_theme_stylebox_override("normal", s)
	return l


func _marcar(id: int) -> void:
	var limite: int = estado.mao.size() if trocando else int(estado.lacunas) if estado.fase == "jogando" else 1
	if selecao.has(id):
		selecao.erase(id)
	else:
		if selecao.size() >= limite:
			selecao.pop_back()
		selecao.append(id)
	Som.tocar("carta_pega", 0.7)
	_redesenhar()


func _tela_editor(m: Control) -> void:
	var cols := _duas_colunas(m)
	var a: VBoxContainer = cols[0]
	var b: VBoxContainer = cols[1]
	a.size_flags_stretch_ratio = 0.9
	var topo := _linha(8)
	var titulo := _texto("Minhas cartas", 28, PAPEL, true)
	titulo.size_flags_horizontal = SIZE_EXPAND_FILL
	topo.add_child(titulo)
	var guardar := _botao("Código", func() -> void:
		tela = "codigo"
		_redesenhar(), false)
	guardar.size_flags_vertical = SIZE_SHRINK_CENTER
	topo.add_child(guardar)
	topo.add_child(_botao_importar())
	var of := _botao("Oficina", func() -> void: _abrir(PainelOficina.new(self, true)), false)
	of.size_flags_vertical = SIZE_SHRINK_CENTER
	topo.add_child(of)
	titulo.visible = not retrato
	if retrato:
		for x in topo.get_children().slice(1):
			x.size_flags_horizontal = SIZE_EXPAND_FILL
			for e in ["normal", "hover", "pressed"]:
				x.get_theme_stylebox(e).content_margin_left = 12
				x.get_theme_stylebox(e).content_margin_right = 12
	a.add_child(topo)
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
		a.add_child(_texto("Sem conexão com o servidor.", 16, PAPEL))
	_ed_lista = _coluna(8)
	rolagem = _rolar(_ed_lista)
	b.add_child(rolagem)
	b.add_child(_botao("Pronto", func() -> void:
		tela = "inicio" if estado.is_empty() else "sala"
		_redesenhar()))
	_editor_atualizar()


func _botao_importar() -> Button:
	var b := _botao("Importar", func() -> void:
		if not OS.has_feature("web"):
			_escolher_arquivo("*.json,*.txt;Baralho", func(caminho: String) -> void: _importar(FileAccess.get_file_as_string(caminho) if FileAccess.get_size(caminho) < 2_000_000 else "")), false)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	if OS.has_feature("web"):
		var w := CampoWeb.new()
		w.json = true
		w.ao_escolher = _importar
		b.add_child(w)
	return b


## No PC, a janela de arquivos do próprio sistema.
func _escolher_arquivo(filtro: String, ao_escolher: Callable) -> void:
	var j := FileDialog.new()
	j.use_native_dialog = true
	j.access = FileDialog.ACCESS_FILESYSTEM
	j.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	j.filters = PackedStringArray([filtro])
	j.file_selected.connect(func(caminho: String) -> void:
		ao_escolher.call(caminho)
		j.queue_free())
	j.canceled.connect(j.queue_free)
	add_child(j)
	j.popup_centered_ratio(0.7)


## Qualquer foto vira um JPEG de até 512 px, em base64, como no navegador (campo_web.gd). "" se não deu.
func _reduzir(caminho: String) -> String:
	var img := Image.new()
	if img.load(caminho) != OK:
		return ""
	var e := minf(1.0, 512.0 / maxi(img.get_width(), img.get_height()))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(maxi(1, roundi(img.get_width() * e)), maxi(1, roundi(img.get_height() * e)), Image.INTERPOLATE_LANCZOS)
	var papel := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	papel.fill(Color("fbfaf6"))
	papel.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	papel.convert(Image.FORMAT_RGB8)
	var q := 0.85
	var dados := papel.save_jpg_to_buffer(q)
	while dados.size() > 140000 and q > 0.2:
		q -= 0.15
		dados = papel.save_jpg_to_buffer(q)
	return Marshalls.raw_to_base64(dados)


## Soma às cartas deste aparelho as de um arquivo {"perguntas": [...], "respostas": [...]}.
## As imagens não vêm no arquivo: entram depois, em Editar.
func _importar(conteudo: String) -> void:
	var leitor := JSON.new()
	if conteudo.strip_edges() == "":
		_avisar("Não consegui ler esse arquivo.")
		return
	if leitor.parse(conteudo) != OK:
		_avisar("O JSON tem um erro perto da linha %d." % (leitor.get_error_line() + 1))
		return
	var d: Variant = leitor.data
	if not d is Dictionary or not (d.get("perguntas") is Array or d.get("respostas") is Array):
		_avisar("O arquivo precisa ter as listas \"perguntas\" e \"respostas\".")
		return
	_somar(d)


## Junta cartas às deste aparelho. As repetidas e as que não cabem ficam de fora.
func _somar(d: Dictionary, perdidas: Array = []) -> void:
	var entraram := {"perguntas": 0, "respostas": 0}
	var fora := 0
	for tipo: String in entraram:
		var lista: Array = minhas[tipo]
		var novas: Variant = d.get(tipo)
		if not novas is Array:
			continue
		for c: Variant in novas:
			var t: Variant = c.get("texto") if c is Dictionary else c
			t = " ".join(t.split("\n")).strip_edges() if t is String else ""
			if tipo == "perguntas":
				t = _normalizar(t)
			var foto := _imagem_de(c) if c is Dictionary else ""
			if foto != "" and (perdidas.has(foto) or not FileAccess.file_exists(_arquivo_imagem(foto))):
				foto = ""
			if foto != "" and lista.filter(func(x: Dictionary) -> bool: return x.imagem != "").size() >= MAX_IMAGENS:
				fora += 1
				continue
			var repetida := lista.any(func(x: Variant) -> bool: return (x if x is String else x.texto) == t and (x is String or foto == "" or x.imagem == foto))
			if t == "" and foto == "" or t.length() > MAX_TEXTO or t.count("____") > 3 or repetida or lista.size() >= MAX_CARTAS:
				fora += 1
				continue
			if tipo == "perguntas":
				lista.append(t)
			else:
				lista.append({"texto": t, "imagem": foto})
			entraram[tipo] += 1
	var resumo := "Entraram %d perguntas e %d respostas." % [entraram.perguntas, entraram.respostas]
	if fora > 0:
		resumo += " %d ficaram de fora: repetidas, vazias, longas ou acima do limite." % fora
	if not perdidas.is_empty():
		resumo += " %d fotos não chegaram." % perdidas.size()
	_avisar(resumo)
	_apagar_imagens_soltas()
	if entraram.perguntas + entraram.respostas == 0:
		return
	_salvar()
	if not estado.is_empty():
		_enviar_cartas()
	# O arquivo pode terminar de abrir depois que a pessoa já saiu do editor.
	if tela == "editor":
		_editor_atualizar()
	elif tela == "codigo":
		_redesenhar()


# --- Baralho com código -----------------------------------------------------------

## Guarda as cartas deste aparelho no servidor, e abre as que alguém guardou.
func _tela_codigo(m: Control) -> void:
	var centro := CenterContainer.new()
	m.add_child(centro)
	var f := _folha(12)
	f[0].custom_minimum_size.x = 400 if retrato else 520
	centro.add_child(f[0])
	var v: VBoxContainer = f[1]
	v.add_child(_texto("Baralho com código", 32, CERVEJA, true))
	var n := _total_minhas()
	var tem: bool = minhas.codigo != ""
	if tem:
		v.add_child(_texto("O código das tuas cartas. Com ele, tu abre o baralho em outro aparelho ou passa para os amigos.", 17))
		var letras := _texto(_codigo_bonito(minhas.codigo), 46, PAPEL, true)
		letras.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(letras)
	else:
		v.add_child(_texto("Guarda as tuas cartas no servidor, com as fotos, e ganha um código. Com ele, tu abre o baralho em outro aparelho ou passa para os amigos." if n > 0 else "Ainda não tem carta tua para guardar. Escreve alguma ou abre o baralho de um amigo.", 17))
	var l := _linha()
	if tem:
		var copiar := _botao("Copiar link", _copiar_baralho)
		copiar.size_flags_horizontal = SIZE_EXPAND_FILL
		l.add_child(copiar)
	if n > 0:
		var g := _botao("Guardar de novo" if tem else "Guardar %d cartas" % n, _guardar_baralho, not tem, not _ocupado)
		g.size_flags_horizontal = SIZE_EXPAND_FILL
		l.add_child(g)
	v.add_child(l)
	if tem:
		v.add_child(_texto("Mudou alguma carta? Guarda de novo, e o código continua o mesmo.", 15, CLARO))
	v.add_child(_texto("Quem tem o código vê as cartas e as fotos.", 15, CLARO))
	v.add_child(_texto("Abrir um baralho", 22, CERVEJA, true))
	var k := _linha()
	var c := _campo(baralho_digitado, "Código de 8 letras", 9, func(t: String) -> void: baralho_digitado = t.to_upper())
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.text_submitted.connect(func(_t: String) -> void: _abrir_baralho())
	k.add_child(c)
	k.add_child(_botao("Abrir", _abrir_baralho, baralho_digitado != "", not _ocupado))
	v.add_child(k)
	v.add_child(_texto("As cartas dele se somam às tuas.", 15, CLARO))
	v.add_child(_botao("Pronto", func() -> void:
		tela = "editor"
		_redesenhar(), false))


func _codigo_bonito(c: String) -> String:
	return c.left(4) + "-" + c.substr(4)


func _copiar_baralho() -> void:
	DisplayServer.clipboard_set("%s/?baralho=%s" % [rede.url_http(), minhas.codigo])
	_avisar("Link copiado. Manda para os amigos.")


func _guardar_baralho() -> void:
	if not conectado:
		_avisar("Sem conexão com o servidor.")
		return
	rede.enviar({"t": "guardar", "perguntas": minhas.perguntas, "respostas": minhas.respostas, "codigo": minhas.codigo, "chave": minhas.chave})


func _abrir_baralho() -> void:
	if not conectado:
		_avisar("Sem conexão com o servidor.")
	elif baralho_digitado.replace("-", "").strip_edges().length() != 8:
		_avisar("O código do baralho tem 8 letras.")
	elif not _ocupado:
		rede.enviar({"t": "abrir", "codigo": baralho_digitado})


func _baralho_guardado(m: Dictionary) -> void:
	minhas.codigo = m.codigo
	minhas.chave = m.chave
	_salvar()
	_ocupado = true
	_redesenhar()
	var faltou := 0
	for i in m.faltam.size():
		_avisar("Mandando as fotos: %d de %d." % [i + 1, m.faltam.size()])
		var bytes := FileAccess.get_file_as_bytes(_arquivo_imagem(m.faltam[i]))
		if bytes.is_empty() or (await _pedir("/guardados/" + m.codigo, HTTPClient.METHOD_POST, bytes, ["Content-Type: image/jpeg", "X-Chave: " + str(m.chave)]))[0] != 204:
			faltou += 1
	_ocupado = false
	_avisar("Guardado. O código é %s." % _codigo_bonito(m.codigo) if faltou == 0 else "Guardado, mas %d fotos não chegaram. Guarda de novo para tentar outra vez." % faltou)
	if tela == "codigo":
		_redesenhar()


func _baralho_chegou(m: Dictionary) -> void:
	_ocupado = true
	DirAccess.make_dir_recursive_absolute(PASTA_IMAGENS)
	var fotos := []
	for c: Dictionary in m.respostas:
		var id := _imagem_de(c)
		if id != "" and not fotos.has(id) and not FileAccess.file_exists(_arquivo_imagem(id)):
			fotos.append(id)
	var perdidas := []
	for i in fotos.size():
		_avisar("Baixando as fotos: %d de %d." % [i + 1, fotos.size()])
		var r: Array = await _pedir("/guardados/%s/%s.jpg" % [m.codigo, fotos[i]])
		var f := FileAccess.open(_arquivo_imagem(fotos[i]), FileAccess.WRITE) if r[0] == 200 else null
		if f == null:
			perdidas.append(fotos[i])
			continue
		f.store_buffer(r[1])
		f.close()
	_ocupado = false
	baralho_digitado = ""
	_somar(m, perdidas)
	if tela == "codigo":
		_redesenhar()


## Um pedido HTTP ao servidor, com duas novas tentativas. Devolve [status, corpo].
func _pedir(caminho: String, metodo := HTTPClient.METHOD_GET, corpo := PackedByteArray(), cab: Array = []) -> Array:
	var saida := [0, PackedByteArray()]
	for vez in 3:
		var h := HTTPRequest.new()
		h.timeout = 20.0
		add_child(h)
		if h.request_raw(rede.url_http() + caminho, PackedStringArray(cab), metodo, corpo) == OK:
			var r: Array = await h.request_completed
			saida = [r[1], r[3]]
		h.queue_free()
		if saida[0] in [200, 204, 404, 409]:
			break
		await get_tree().create_timer(1.0).timeout
	return saida


func _esvaziar(c: Control) -> void:
	for f in c.get_children():
		c.remove_child(f)
		f.queue_free()


## Atualiza tudo em volta do campo de texto. O campo fica: recriá-lo fecharia o
## teclado do celular e perderia o que foi digitado enquanto isso.
func _editor_atualizar() -> void:
	_esvaziar(_ed_abas)
	for k in ["respostas", "perguntas"]:
		var bt := _botao("%s (%d)" % [k.capitalize(), minhas[k].size()], _trocar_aba.bind(k), false)
		if aba == k:
			_vestir(bt, "azul")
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
				_escolher_arquivo("*.png,*.jpg,*.jpeg,*.webp;Imagem", func(caminho: String) -> void: _imagem_escolhida(_reduzir(caminho))), false)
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
		_ed_lista.add_child(_texto("Nenhuma ainda. Capricha na maldade.", 20, PAPEL))
	for i in range(minhas[aba].size() - 1, -1, -1):
		_ed_lista.add_child(_linha_editor(minhas[aba][i]))


func _editor_previa() -> void:
	_esvaziar(_ed_previa)
	var texto: String = rascunho[aba].strip_edges()
	if texto == "" and (aba == "perguntas" or rascunho_imagem == ""):
		var ajuda := "Ficam guardadas neste aparelho e entram no baralho de toda sala em que tu jogar. A carta pode ter texto, imagem ou os dois."
		if aba == "perguntas":
			ajuda = "A lacuna ____ é onde a resposta entra. Dá para usar até 3. Sem lacuna, vira uma pergunta normal."
		_ed_previa.add_child(_texto(ajuda, 17, PAPEL))
		return
	_ed_previa.add_child(_texto("Como vai ficar", 16, PAPEL))
	var tam := Vector2(118, 165) if retrato else Vector2(186, 260)
	if aba == "perguntas":
		var q := Carta.new("pergunta", tam, _trechos(_normalizar(texto), []))
		q.size_flags_horizontal = SIZE_SHRINK_BEGIN
		_ed_previa.add_child(q)
		return
	var k := _carta_viva("previa", [{"texto": texto, "imagem": rascunho_imagem}], tam, false, Callable())
	k.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_ed_previa.add_child(k)


func _linha_editor(carta: Variant) -> Control:
	var pergunta := carta is String
	var linha := _linha(8)
	var p := _folheto(14)
	if pergunta:
		p.add_theme_stylebox_override("panel", Placa.nova("preto", 14))
	if editando == carta:
		p.get_theme_stylebox("panel").tom = Color(1.35, 1.1, 0.8) if pergunta else Color(1.08, 0.86, 0.34)
	var dentro := _linha(10)
	if not pergunta and carta.imagem != "":
		var img := _imagem(carta.imagem)
		img.custom_minimum_size = Vector2(56, 56)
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
	if editando == null and lista.size() >= MAX_CARTAS:
		_avisar("Limite de %d cartas de cada tipo." % MAX_CARTAS)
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
