class_name Som
extends Node
## Os sons do jogo. Som.tocar("carta_joga") escolhe uma das gravações carta_joga1, carta_joga2...
## Os arquivos saem de arte/sons/fazer_sons.py.

const PASTA := "res://sons/"
const MUSICAS := "res://musicas/"
const VOZES := 14
## Cada pessoa escolhe os seus, de 0 a 1. As vozes de cada um da mesa ficam em Voz.
const CANAIS := ["geral", "musica", "efeitos", "vozes"]
const PADRAO := {"geral": 1.0, "musica": 1.0, "efeitos": 1.0, "vozes": 1.0}
## Com tudo em 100%, a música ainda fica atrás dos efeitos e das vozes.
const MISTURA := {"geral": 0.8, "musica": 0.25, "efeitos": 0.9, "vozes": 1.0}

static var no: Som
static var volumes := PADRAO.duplicate()
static var calado := false
## De onde o navegador baixa as músicas, que não vêm no pacote do jogo.
static var endereco := ""

var _sons := {}
var _vozes: Array[AudioStreamPlayer] = []
var _fundo: AudioStreamPlayer
var _musica: AudioStreamPlayer
var _tocando := ""
var _ultimo := {}


func _ready() -> void:
	no = self
	for c: String in CANAIS.slice(1):
		if AudioServer.get_bus_index(c) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, c)
	for f in ResourceLoader.list_directory(PASTA):
		if f.ends_with(".ogg"):
			var nome := f.get_basename()
			var base := nome.rstrip("0123456789")
			if not _sons.has(base):
				_sons[base] = []
			_sons[base].append(load(PASTA + f))
	for i in VOZES:
		var v := AudioStreamPlayer.new()
		v.bus = "efeitos"
		add_child(v)
		_vozes.append(v)
	_fundo = AudioStreamPlayer.new()
	_fundo.bus = "efeitos"
	add_child(_fundo)
	_musica = AudioStreamPlayer.new()
	_musica.bus = "musica"
	add_child(_musica)
	ajustar(volumes, calado)


func _exit_tree() -> void:
	if no == self:
		no = null


static func ajustar(quais: Dictionary, mudo: bool) -> void:
	calado = mudo
	for c: String in CANAIS:
		volumes[c] = clampf(float(quais.get(c, PADRAO[c])), 0.0, 1.0)
		var i := maxi(0, AudioServer.get_bus_index(c))
		if c == "geral" or i > 0:
			# O ouvido não é linear: ao quadrado, o meio da régua soa como metade.
			AudioServer.set_bus_volume_linear(i, volumes[c] * volumes[c] * MISTURA[c])
	AudioServer.set_bus_mute(0, mudo)


## A música do cenário. Troca devagar, e só existe uma de cada vez.
static func musica(qual: String) -> void:
	if no:
		no._trocar_musica(qual)


func _trocar_musica(qual: String) -> void:
	if qual == _tocando:
		return
	_tocando = qual
	var t := create_tween()
	t.tween_property(_musica, "volume_linear", 0.0, 0.8 if _musica.playing else 0.01)
	t.tween_callback(_musica.stop)
	var s := await _abrir_musica(qual) if qual != "" else null
	if t.is_running():
		await t.finished
	if s == null or _tocando != qual:
		return
	s.loop = true
	_musica.stream = s
	_musica.volume_linear = 1.0
	_musica.play()


func _abrir_musica(qual: String) -> AudioStreamOggVorbis:
	var aqui := MUSICAS + qual + ".ogg"
	if ResourceLoader.exists(aqui):
		return load(aqui)
	var h := HTTPRequest.new()
	add_child(h)
	var corpo := PackedByteArray()
	if h.request("%s/musicas/%s.ogg" % [endereco, qual]) == OK:
		var r: Array = await h.request_completed
		corpo = r[3] if r[1] == 200 else corpo
	h.queue_free()
	return null if corpo.is_empty() else AudioStreamOggVorbis.load_from_buffer(corpo)


## Abaixa a música enquanto alguém fala na voz da mesa.
static func abaixar(sim: bool) -> void:
	if no and no._musica.playing:
		no._musica.volume_linear = move_toward(no._musica.volume_linear, 0.35 if sim else 1.0, 0.05)


## forca vai de 0 a 1. varia muda um pouco o tom, para o mesmo som não cansar.
static func tocar(nome: String, forca := 1.0, varia := 0.05, espera := 0.0) -> void:
	if no == null or calado:
		return
	if espera > 0.0:
		no.get_tree().create_timer(espera).timeout.connect(tocar.bind(nome, forca, varia))
		return
	no._tocar(nome, forca, varia)


static func parar(nome: String) -> void:
	if no:
		for v in no._vozes:
			if v.playing and v.get_meta("nome", "") == nome:
				v.stop()


## O burburinho da arquibancada, bem baixo, enquanto a sala está aberta.
static func fundo(sim: bool) -> void:
	if no == null or not no._sons.has("murmurio") or no._fundo.playing == sim:
		return
	if sim:
		var s: AudioStreamOggVorbis = no._sons.murmurio[0]
		s.loop = true
		no._fundo.stream = s
		no._fundo.volume_linear = 0.05
		no._fundo.play()
	else:
		no._fundo.stop()


func _tocar(nome: String, forca: float, varia: float) -> void:
	if not _sons.has(nome):
		push_error("Som que não existe: " + nome)
		return
	# O mesmo som duas vezes quase junto só faz barulho.
	var agora := Time.get_ticks_msec()
	if agora - _ultimo.get(nome, -999) < 45:
		return
	_ultimo[nome] = agora
	var livre: AudioStreamPlayer = null
	for v in _vozes:
		if not v.playing:
			livre = v
			break
	if livre == null:
		return
	livre.stream = _sons[nome].pick_random()
	livre.volume_linear = forca
	livre.pitch_scale = randf_range(1.0 - varia, 1.0 + varia)
	livre.set_meta("nome", nome)
	livre.play()
