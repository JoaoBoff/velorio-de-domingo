class_name Voz
extends Node
## A voz da mesa. Cada pessoa fala por uma conexão própria com o servidor (/voz), que só repassa o som.
## No navegador quem trabalha é o VozWeb, com o que o próprio navegador tem de melhor: cancelamento de eco, redução de
## ruído e Opus. No PC é a ponte nativa (nativo/src/voz.rs): RNNoise e Opus.

signal mudou

## tecla: só enquanto segura. aberto: o tempo todo, e o silêncio não é mandado. desligado: só ouve.
const MODOS := ["tecla", "aberto", "desligado"]
const TAXA := 48000.0
## Depois da última sílaba, o microfone aberto continua um pouco, para não cortar o fim da palavra.
const CAUDA := 350

static var no: Voz

var modo := "tecla"
var mudo := false
## O volume do próprio microfone, de 0 a 2.
var ganho := 1.0
var aparelho := ""
## id de quem está na mesa -> volume, de 0 a 2. 1 é o normal.
var volumes := {}
var nivel := 0.0
var ligado := false
var erro := ""
var ouvindo_a_mim := false

var _endereco := ""
var _quem := {}
var _apertado := false
var _testando := false
var _ws: WebSocketPeer
var _pronto := false
var _espera := 0.0
var _aberto := false
var _apresentou := false
var _ate := 0
var _boca: RefCounted
var _eu: Dictionary
## id -> {toca: AudioStreamPlayer, ouvido, ate, nivel}
var _gente := {}
var _web: VozWeb
var _falando := {}
# No PC, o microfone e a conexão rodam numa linha à parte: o Godot só guarda uns 130 ms do microfone, e um quadro
# demorado do jogo comeria um pedaço da fala. `_trava` protege tudo o que as duas linhas usam.
var _linha: Thread
var _trava := Mutex.new()
var _fim := false


static func existe() -> bool:
	return OS.has_feature("web") or ClassDB.class_exists("PonteBoca")


func _ready() -> void:
	no = self
	if OS.has_feature("web"):
		_web = VozWeb.new()
	elif existe():
		_linha = Thread.new()
		_linha.start(_rodar)


func _exit_tree() -> void:
	if _linha:
		_fim = true
		_linha.wait_to_finish()


func _rodar() -> void:
	while not _fim:
		_trava.lock()
		_conversar(0.008)
		_ouvir_microfone()
		_trava.unlock()
		OS.delay_msec(8)


func entrar(endereco: String, codigo: String, token: String) -> void:
	_endereco = endereco.trim_suffix("/ws") + "/voz"
	_quem = {"codigo": codigo, "token": token}
	erro = ""
	if _web:
		_web.entrar(_endereco, _quem)
		_web.regular(volumes, _geral())
	else:
		_trava.lock()
		_largar()
		_espera = 0.0
		_trava.unlock()


func sair() -> void:
	_quem = {}
	_apertado = false
	_testando = false
	ouvindo_a_mim = false
	_captar()
	if _web:
		_web.sair()
	_trava.lock()
	_largar()
	for id in _gente:
		if _gente[id].toca:
			_gente[id].toca.queue_free()
	_gente.clear()
	_trava.unlock()
	_falando.clear()


func apertar(sim: bool) -> void:
	if modo == "tecla" and sim != _apertado:
		_apertado = sim
		_captar()


func calar(sim: bool) -> void:
	mudo = sim
	_captar()


func por_modo(qual: String) -> void:
	modo = qual
	_apertado = false
	mudo = false
	erro = ""
	_captar()


## Liga o microfone só para ver o nível e, se quiser, se ouvir. Ninguém da mesa escuta.
func testar(sim: bool, ouvir := false) -> void:
	_testando = sim
	ouvindo_a_mim = sim and ouvir
	_captar()


func testando() -> bool:
	return _testando


## Se a minha voz está indo para a mesa agora.
func no_ar() -> bool:
	return not _quem.is_empty() and not _testando and not mudo and (modo == "aberto" or modo == "tecla" and _apertado)


func aparelhos() -> Array:
	if _web:
		return _web.aparelhos
	return Array(AudioServer.get_input_device_list()).map(func(n: String) -> Array: return ["" if n == "Default" else n, "O padrão do computador" if n == "Default" else n])


func por_aparelho(id: String) -> void:
	aparelho = id
	erro = ""
	if not _web:
		AudioServer.input_device = id if id != "" and id in AudioServer.get_input_device_list() else "Default"
	elif ligado:
		_web.desligar()
	_captar()


func regular(id: int, v: float) -> void:
	volumes[id] = v
	if _web:
		_web.regular(volumes, _geral())
	elif _gente.has(id) and _gente[id].toca:
		_gente[id].toca.volume_linear = v * v


## No navegador a voz não passa pelos canais do jogo, então o volume geral vai junto.
func _geral() -> float:
	return 0.0 if Som.calado else pow(Som.volumes.geral * Som.volumes.vozes, 2.0)


func ajustou_som() -> void:
	if _web:
		_web.regular(volumes, _geral())


## Quem está falando agora: id -> volume, de 0 a 1.
func falando() -> Dictionary:
	return _falando


# --- O microfone ---------------------------------------------------------------

func _captar() -> void:
	var quero := no_ar() or _testando
	if _web:
		if quero or modo == "aberto" and not _quem.is_empty():
			_web.ligar(aparelho)
		elif modo == "desligado" or _quem.is_empty():
			_web.desligar()
		_web.falar(no_ar(), modo == "aberto", ganho, ouvindo_a_mim)
	elif existe():
		_trava.lock()
		if quero and not ligado:
			if not _boca:
				_boca = ClassDB.instantiate("PonteBoca")
				_boca.preparar(32000)
			por_aparelho_atual()
			var r := AudioServer.set_input_device_active(true)
			ligado = r == OK
			erro = "" if ligado else "Não consegui abrir o microfone. Confere se o Windows deixa o jogo usar."
			_eu = {}
		elif not quero and ligado:
			AudioServer.set_input_device_active(false)
			ligado = false
			nivel = 0.0
		_trava.unlock()
	mudou.emit()


func por_aparelho_atual() -> void:
	AudioServer.input_device = aparelho if aparelho != "" and aparelho in AudioServer.get_input_device_list() else "Default"


func _process(_delta: float) -> void:
	if _web:
		var antes := [_web.nivel > 0.01, _web.erro, ligado]
		_web.olhar()
		nivel = _web.nivel
		ligado = _web.ligado
		erro = _web.erro
		_falando = _web.falando
		if antes != [nivel > 0.01, erro, ligado]:
			mudou.emit()
	else:
		var agora := Time.get_ticks_msec()
		_falando = {}
		_trava.lock()
		for id in _gente:
			if not _gente[id].toca:
				_por_caixa(id)
			if agora < _gente[id].ate and id >= 0:
				_falando[id] = _gente[id].nivel
		_trava.unlock()
	Som.abaixar(not _falando.is_empty() or no_ar() and nivel > 0.01)


func _ouvir_microfone() -> void:
	if not ligado:
		return
	var n := AudioServer.get_input_frames_available()
	if n <= 0:
		return
	for p: Dictionary in _boca.ouvir(AudioServer.get_input_frames(n), AudioServer.get_input_mix_rate(), ganho):
		nivel = lerpf(nivel, p.nivel, 0.4)
		if ouvindo_a_mim:
			_tocar(-1, p.pacote)
		if not no_ar():
			_abrir(false)
			continue
		if modo == "aberto":
			# Só manda quando parece voz. O teclado e o ventilador ficam de fora.
			if p.fala > 0.6 and p.nivel > 0.004:
				_ate = Time.get_ticks_msec() + CAUDA
			if Time.get_ticks_msec() > _ate:
				continue
		_abrir(true)
		if _pronto:
			_ws.send(p.pacote, WebSocketPeer.WRITE_MODE_BINARY)
	if not no_ar():
		_abrir(false)


# --- A conexão, no PC ------------------------------------------------------------

func _largar() -> void:
	if _ws:
		_ws.close()
	_ws = null
	_pronto = false
	_aberto = false


func _abrir(sim: bool) -> void:
	if _pronto and sim != _aberto:
		_aberto = sim
		_ws.send_text(JSON.stringify({"aberto": sim}))


func _conversar(delta: float) -> void:
	if _quem.is_empty() or not existe():
		return
	if _ws == null:
		_espera -= delta
		if _espera <= 0.0:
			_ws = WebSocketPeer.new()
			_espera = 3.0
			if _ws.connect_to_url(_endereco) != OK:
				_ws = null
			else:
				_pronto = false
				_apresentou = false
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _apresentou:
				_apresentou = true
				_ws.send_text(JSON.stringify(_quem))
			while _ws and _ws.get_available_packet_count() > 0:
				var p := _ws.get_packet()
				if _ws.was_string_packet():
					_pronto = true
				elif p.size() > 2:
					_tocar(p[0] << 8 | p[1], p.slice(2))
			if _pronto and _aberto and not no_ar():
				_abrir(false)
		WebSocketPeer.STATE_CLOSED:
			# 4000: a mesma pessoa abriu o jogo em outro lugar. 4001: ela saiu da sala.
			if _ws.get_close_code() in [4000, 4001]:
				_quem = {}
			_largar()


## A caixa de som de uma pessoa. Nasce na linha do jogo, porque entra na árvore.
func _por_caixa(id: int) -> void:
	var g := AudioStreamGenerator.new()
	g.mix_rate = TAXA
	g.buffer_length = 0.4
	var t := AudioStreamPlayer.new()
	t.stream = g
	t.bus = "vozes"
	t.volume_linear = pow(volumes.get(id, 1.0), 2.0)
	add_child(t)
	t.play()
	_gente[id].toca = t
	_gente[id].fita = t.get_stream_playback()


func _tocar(id: int, pacote: PackedByteArray) -> void:
	if not _gente.has(id):
		_gente[id] = {"toca": null, "fita": null, "ouvido": ClassDB.instantiate("PonteOuvido"), "ate": 0, "nivel": 0.0}
	var q: Dictionary = _gente[id]
	var som: PackedVector2Array = q.ouvido.abrir(pacote, TAXA)
	var fita: AudioStreamGeneratorPlayback = q.fita
	var agora := Time.get_ticks_msec()
	if fita and agora > q.ate:
		# Começo de fala: guarda 60 ms antes de tocar, para a internet poder tropeçar.
		var vazio := PackedVector2Array()
		vazio.resize(int(TAXA * 0.06))
		fita.push_buffer(vazio)
	q.ate = agora + 260
	if fita and fita.can_push_buffer(som.size()):
		fita.push_buffer(som)
	var soma := 0.0
	for i in range(0, som.size(), 8):
		soma += som[i].x * som[i].x
	q.nivel = clampf(sqrt(soma * 8.0 / maxi(1, som.size())) * 5.0, 0.0, 1.0)
