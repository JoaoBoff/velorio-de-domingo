class_name Boneco
extends Node3D
## Uma pessoa sentada: o banco, o modelo do pacote Mamulengo e o leque de cartas na mão dele.
## O boneco olha para -Z, com os pés do banco em y = 0.

## Tudo que vem do pacote usa a mesma escala e a mesma altura de assento.
const ESCALA := 1.25
const ASSENTO := 0.31
const BANCO := preload("res://bonecos/banco.glb")
const DEDO := preload("res://bonecos/dedo.glb")

var figura := 0
## Para onde a cabeça vira, somado à animação: lado e altura, em radianos.
var olhar := Vector2.ZERO
var cartas := -1
## Cria a carta do leque, com a frente para +Z.
var nova_carta := Callable()

var _corpo: Node3D
var _leque: Node3D
var _modelo: Node3D
var _anima: AnimationPlayer
var _ossos: Skeleton3D
var _osso_cartas := -1
var _folga := Vector3.ZERO
var _pedida := "parado"
var _giro: OlharDoBoneco
var _apagado := false
var _gesto: Tween
var _dedo: Node3D
## Para onde a mão direita aponta, e quanto do braço já foi.
var _mira := Vector3.ZERO
var _mirando := false
var _mao_da_mira: Variant = null
var _esticado := 0.0


func _init(qual := 0) -> void:
	figura = qual
	_corpo = Node3D.new()
	_corpo.rotation.y = PI
	_corpo.position.y = ASSENTO * ESCALA
	_corpo.scale = Vector3.ONE * ESCALA
	add_child(_corpo)
	_corpo.add_child(BANCO.instantiate())
	_leque = Node3D.new()
	_leque.position = Vector3(0, 0.205, 0.305)
	_leque.visible = false
	_corpo.add_child(_leque)


func _ready() -> void:
	var cena: PackedScene = await Figuras.buscar(figura, self)
	if not cena or not is_inside_tree():
		return
	_modelo = cena.instantiate()
	_corpo.add_child(_modelo)
	_anima = _modelo.find_children("*", "AnimationPlayer", true, false)[0]
	_ossos = _modelo.find_children("*", "Skeleton3D", true, false)[0]
	_osso_cartas = _ossos.find_bone("cartas")
	# O leque acompanha a mão esquerda, mas fica sempre de frente, como na mesa de teste do pacote.
	_folga = Vector3(0, 0.205, 0.305) - _mao()
	_giro = OlharDoBoneco.new()
	_ossos.add_child(_giro)
	_anima.play(_pedida)
	# Cada um no seu tempo, para a mesa não respirar junto.
	_anima.advance(float(hash(get_instance_id()) % 100) / 17.0)
	_leque.visible = true
	_escurecer()
	_modelo.scale = Vector3.ONE * 0.01
	create_tween().tween_property(_modelo, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _mao() -> Vector3:
	return _corpo.global_transform.affine_inverse() * (_ossos.global_transform * _ossos.get_bone_global_pose(_osso_cartas).origin)


## parado e falando repetem. As outras tocam uma vez e voltam para parado.
func tocar(nome: String) -> void:
	_pedida = nome
	if not _anima or (_anima.current_animation == nome and nome in ["parado", "falando"]):
		return
	# Quem está rindo termina de rir: a fila já leva de volta para o parado.
	if nome == "parado" and not _anima.get_queue().is_empty():
		return
	_anima.play(nome, 0.25)
	if nome not in ["parado", "falando"]:
		_anima.queue("parado")
		_pedida = "parado"


## Três pancadas na mesa com a mão livre. `ao_bater` é chamado em cada uma.
func bater(ao_bater := Callable()) -> void:
	if not _giro or _giro.embalo > 0.0:
		return
	var t := create_tween()
	t.tween_property(_giro, "embalo", 1.0, 0.18)
	for i in 3:
		t.parallel().tween_property(_giro, "braco", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_property(_giro, "braco", -0.30, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if ao_bater.is_valid():
			t.tween_callback(ao_bater)
		t.tween_interval(0.07)
	t.tween_property(_giro, "braco", 0.0, 0.2)
	t.parallel().tween_property(_giro, "embalo", 0.0, 0.25)


## Um dos gestos de gestos.gd. `ao_bater` é chamado a cada pancada na mesa.
func gesticular(qual: int, ao_bater := Callable()) -> void:
	var g: Dictionary = Gestos.TODOS[qual]
	if not _giro:
		return
	if g.id == "bater":
		return bater(ao_bater)
	if g.id == "rir":
		return tocar("rindo")
	if _gesto:
		_gesto.kill()
	_gesto = create_tween()
	_gesto.tween_method(func(t: float) -> void:
		var forca := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.84, 1.0, t))
		var pose := Gestos.pose(g.id, t * g.tempo)
		for osso: String in pose:
			pose[osso] *= forca
		_giro.gesto = pose, 0.0, 1.0, g.tempo)
	_gesto.tween_callback(func() -> void: _giro.gesto = {})


func segurar(quantas: int) -> void:
	if quantas == cartas:
		return
	cartas = quantas
	for c in _leque.get_children():
		c.queue_free()
	for i in quantas:
		var c: Node3D = nova_carta.call()
		# O verso é que fica virado para a mesa. Medidas do leque do pacote: carta de 8,3 x 12,2 cm.
		var abre := 16.0 if quantas <= 4 else 64.0 / quantas
		var a := -deg_to_rad((i - (quantas - 1) / 2.0) * abre)
		c.scale = Vector3.ONE * 0.57
		c.rotation = Vector3(0, PI, -a)
		c.position = Vector3(-sin(a) * 0.086, cos(a) * 0.086, i * 0.0045)
		_leque.add_child(c)


## Leva a mão de um lado ("D" ou "E") até um ponto da cena. Com `estica`, o ombro vai junto se o braço for curto.
func alcancar(lado: String, ponto: Vector3, forca: float, estica := false) -> void:
	if _giro:
		_giro.alvos[lado] = [_ossos.global_transform.affine_inverse() * ponto, forca, estica]


func soltar(lado: String) -> void:
	if _giro and _esticado <= 0.0 or lado == "E" and _giro:
		_giro.alvos.erase(lado)


func sem_cabeca(sim: bool) -> void:
	if _giro:
		_giro.sem_cabeca = sim


func esconder_leque(sim: bool) -> void:
	_leque.visible = _ossos != null and not sim


## De 0 a 1, o quanto a mão que bate na mesa está erguida. Negativo é a pancada.
func pancada() -> float:
	return _giro.braco if _giro else 0.0


## Estica o braço direito para um ponto da cena, com o indicador para fora. Com null, recolhe.
## `mao` é o lugar da mão, para quem se vê em primeira pessoa.
func apontar(ponto: Variant, mao: Variant = null) -> void:
	_mirando = ponto != null
	_mao_da_mira = mao if ponto != null else _mao_da_mira
	if ponto != null:
		_mira = ponto if _esticado <= 0.0 else _mira.lerp(ponto, 0.5)


func apontando() -> bool:
	return _mirando or _esticado > 0.0


func _esticar(delta: float) -> void:
	_esticado = move_toward(_esticado, 1.0 if _mirando else 0.0, delta / 0.2)
	if _esticado <= 0.0:
		if _dedo and _dedo.visible:
			_dedo.visible = false
			_giro.alvos.erase("D")
		return
	if not _dedo:
		_por_dedo()
	_dedo.visible = true
	_dedo.scale = Vector3(1, 1, maxf(0.05, _esticado))
	var ombro := _ossos.global_transform * _ossos.get_bone_global_pose(_ossos.find_bone("braco_D")).origin
	var onde: Vector3 = ombro + (_mira - ombro).normalized() * 0.72 if _mao_da_mira == null else _mao_da_mira
	alcancar("D", onde, smoothstep(0.0, 1.0, _esticado), _mao_da_mira != null)


## O indicador é uma peça à parte, do kit do pacote, na cor da pele de cada um.
func _por_dedo() -> void:
	var osso := BoneAttachment3D.new()
	_ossos.add_child(osso)
	osso.bone_name = "antebraco_D"
	_dedo = DEDO.instantiate()
	osso.add_child(_dedo)
	var punho := _giro.punho("D")
	var frente := punho.normalized()
	_dedo.transform = Transform3D(Basis.looking_at(-frente, Vector3.UP if absf(frente.y) < 0.9 else Vector3.RIGHT), punho + frente * 0.062)
	for m: MeshInstance3D in _dedo.find_children("*", "MeshInstance3D", true, false):
		var mat: BaseMaterial3D = m.mesh.surface_get_material(0).duplicate()
		var pele := Color(Figuras.TODAS[figura].pele)
		var base := Color("d9a27c")
		mat.albedo_color = Color(pele.r / base.r, pele.g / base.g, pele.b / base.b)
		m.material_override = mat


func lugar_da_mao() -> Vector3:
	return _leque.global_position


## Quem caiu da conexão fica na penumbra.
func apagar(sim: bool) -> void:
	if sim == _apagado:
		return
	_apagado = sim
	_escurecer()


func _escurecer() -> void:
	if not _modelo:
		return
	var sombra: StandardMaterial3D = null
	if _apagado:
		sombra = StandardMaterial3D.new()
		sombra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sombra.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sombra.albedo_color = Color(Teatro.FUNDO, 0.65)
	for m: MeshInstance3D in _modelo.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = sombra


## Um ponto logo acima do chapéu.
func topo() -> Vector3:
	return global_position + Vector3(0, (ASSENTO + Figuras.TODAS[figura].alto) * ESCALA + 0.02, 0)


func _process(delta: float) -> void:
	if not _ossos:
		return
	_esticar(delta)
	_leque.position = _mao() + _folga
	_giro.alvo = _giro.alvo.lerp(olhar, 1.0 - exp(-4.0 * delta))
