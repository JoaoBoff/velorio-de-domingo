class_name Som
extends Node
## Os sons do jogo. Som.tocar("carta_joga") escolhe uma das gravações carta_joga1, carta_joga2...
## Os arquivos saem de arte/sons/fazer_sons.py.

const PASTA := "res://sons/"
const VOZES := 14
## Volume de cada nível do botão: mudo, baixo e normal.
const NIVEIS := [0.0, 0.25, 0.75]

static var no: Som
static var nivel := 2

var _sons := {}
var _vozes: Array[AudioStreamPlayer] = []
var _fundo: AudioStreamPlayer
var _ultimo := {}


func _ready() -> void:
	no = self
	for f in ResourceLoader.list_directory(PASTA):
		if f.ends_with(".ogg"):
			var nome := f.get_basename()
			var base := nome.rstrip("0123456789")
			if not _sons.has(base):
				_sons[base] = []
			_sons[base].append(load(PASTA + f))
	for i in VOZES:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_vozes.append(v)
	_fundo = AudioStreamPlayer.new()
	add_child(_fundo)
	volume(nivel)


func _exit_tree() -> void:
	if no == self:
		no = null


static func volume(n: int) -> void:
	nivel = clampi(n, 0, 2)
	AudioServer.set_bus_mute(0, nivel == 0)
	AudioServer.set_bus_volume_linear(0, NIVEIS[nivel])


## forca vai de 0 a 1. varia muda um pouco o tom, para o mesmo som não cansar.
static func tocar(nome: String, forca := 1.0, varia := 0.05, espera := 0.0) -> void:
	if no == null or nivel == 0:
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
