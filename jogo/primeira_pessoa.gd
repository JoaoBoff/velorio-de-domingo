class_name PrimeiraPessoa
extends Node3D
## Quem joga neste aparelho: o boneco dele na mesa, a câmera nos olhos desse boneco, as cartas na mão esquerda
## e a direita que aponta e gesticula. Uma tecla leva a câmera para trás e mostra o boneco inteiro.
## As medidas que mudam o jeito da câmera estão todas aqui em cima.

## Onde ficam os olhos, a partir do banco: um pouco na frente do pescoço, para o corpo aparecer embaixo.
const OLHO := Vector3(0, 1.27, -0.13)
## Ângulos em graus. `lado` desvia a mesa da carta da pergunta, que fica na esquerda da tela. `segue` é o quanto a câmera acompanha o mouse sozinha; `mira`, enquanto a pessoa aponta.
const PC := {"desce": 17.0, "lado": 4.0, "abre": 58.0, "segue": Vector2(9, 4), "mira": Vector2(20, 8)}
const CELULAR := {"desce": 22.5, "lado": 0.0, "abre": 54.0, "segue": Vector2.ZERO, "mira": Vector2(24, 8)}
## Até onde dá para virar arrastando: lado, cima e baixo.
const VIRA := Vector3(85, 32, 53)
const DE_FORA := {"lado": 34.0, "desce": 25.0, "longe": 4.3, "abre": 36.0, "alvo": Vector3(0, 0.70, 0.35)}
## Distância das cartas até os olhos.
const PERTO := 0.46
## Lugar das mãos na tela quando não têm o que fazer: direita, cima e frente, em metros a partir dos olhos.
const DESCANSO := Vector3(-0.17, -0.27, 0.50)
const FACE := Vector2(400, 560)
const VAGAS := Vector2i(4, 3)

var mesa: Mesa
## Devolve a lista de por_mao(). É chamada depois que a câmera já andou, para as cartas não atrasarem.
var pedir_cartas := Callable()
var boneco: Boneco
## false é a câmera de fora.
var ligada := true
## Para onde a pessoa arrastou a vista: lado e altura, em radianos.
var livre := Vector2.ZERO
var arrastando := false
## Onde está o mouse, de -1 a 1 em cada lado.
var ponteiro := Vector2.ZERO
var mirando := false

var _cabeca := Vector2.ZERO
var _gesto := ""
var _quando := 0.0
var _sacode := Vector3.ZERO
var _forca := {"D": 0.0, "E": 0.0}
var _mao := {"D": Vector3(0.25, -0.35, 0.45), "E": DESCANSO}
var _atlas: SubViewport
var _vagas := []
## chave da carta -> {no, vaga, chega, cara}
var _cartas := {}


func _ready() -> void:
	_atlas = SubViewport.new()
	_atlas.size = Vector2i(FACE * Mesa.PASSA) * VAGAS
	_atlas.disable_3d = true
	_atlas.transparent_bg = true
	_atlas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_atlas)
	for i in VAGAS.x * VAGAS.y:
		_vagas.append(null)


## Senta o boneco da pessoa. Com -1, ela não está jogando.
func sentar(figura: int) -> void:
	if boneco and boneco.figura != figura:
		boneco.queue_free()
		boneco = null
	if figura < 0:
		por_mao([])
		return
	if not boneco:
		boneco = Boneco.new(figura)
		boneco.nova_carta = mesa._nova_carta
		add_child(boneco)
		livre = Vector2.ZERO
		_cabeca = Vector2.ZERO
	boneco.transform = mesa._assento(0.0)


func trocar() -> void:
	mesa._de = mesa._agora()
	mesa._passo = 0.0
	ligada = not ligada
	livre = Vector2.ZERO


## Arrastar a cena vira a cabeça; de fora, dá a volta no boneco.
func girar(pixels: Vector2, tela: Vector2) -> void:
	var g := pixels / tela.y * 2.2
	livre += Vector2(-g.x, g.y) if ligada else Vector2(-g.x, -g.y)
	if ligada:
		livre = livre.clamp(Vector2(-deg_to_rad(VIRA.x), -deg_to_rad(VIRA.z)), Vector2(deg_to_rad(VIRA.x), deg_to_rad(VIRA.y)))
	else:
		livre.y = clampf(livre.y, -deg_to_rad(40), deg_to_rad(22))


func gesticular(qual: int, ao_bater: Callable) -> void:
	if not boneco:
		return
	_gesto = Gestos.TODOS[qual].id
	_quando = 0.0
	boneco.gesticular(qual, ao_bater)


## Posição, alvo, abertura e deslocamento, como as outras vistas da mesa.
func vista() -> Array:
	return _dos_olhos() if ligada else _de_fora()


func _ajuste() -> Dictionary:
	return CELULAR if mesa._retrato else PC


func _dos_olhos() -> Array:
	var a := _ajuste()
	var olho := boneco.transform * OLHO
	var dir := Vector3.FORWARD.rotated(Vector3.RIGHT, -deg_to_rad(a.desce) + _cabeca.y + _sacode.x).rotated(Vector3.UP, deg_to_rad(a.lado) + _cabeca.x + _sacode.y)
	return [olho, olho + dir, a.abre, Vector2.ZERO]


func _de_fora() -> Array:
	var alvo: Vector3 = DE_FORA.alvo
	var dir := Vector3.BACK.rotated(Vector3.RIGHT, -deg_to_rad(DE_FORA.desce) + livre.y).rotated(Vector3.UP, deg_to_rad(DE_FORA.lado) + livre.x)
	var longe: float = DE_FORA.longe * (1.35 if mesa._retrato else 1.0)
	return [alvo + dir * longe, alvo, DE_FORA.abre, Vector2(0, -0.34 if not mesa._retrato else -0.20)]


## De 0 a 1, o quanto a pessoa está olhando para o próprio corpo.
func para_baixo() -> float:
	return smoothstep(deg_to_rad(12), deg_to_rad(40), -_cabeca.y)


## A câmera já está nos olhos, e não a caminho deles.
func dentro() -> bool:
	return boneco != null and ligada and mesa._vista == "jogo" and mesa.camera.global_position.distance_to(boneco.transform * OLHO) < 0.35


func antes_da_camera(delta: float) -> void:
	if not boneco:
		return
	if ligada and not arrastando:
		livre = livre.lerp(Vector2.ZERO, 1.0 - exp(-2.2 * delta))
	var a := _ajuste()
	var anda: Vector2 = a.mira if mirando else a.segue
	var quer := livre + Vector2(-ponteiro.x * deg_to_rad(anda.x), -ponteiro.y * deg_to_rad(anda.y))
	_cabeca = _cabeca.lerp(quer, 1.0 - exp((-14.0 if arrastando else -6.0) * delta))
	_gesticular(delta)


func depois_da_camera(delta: float) -> void:
	if not boneco:
		return
	var aqui := dentro()
	mesa.camera.near = 0.03 if aqui else 0.1
	if aqui:
		mesa.camera.rotate_object_local(Vector3.BACK, _sacode.z)
	boneco.sem_cabeca(aqui)
	if pedir_cartas.is_valid():
		por_mao(pedir_cartas.call())
	boneco.olhar = Vector2.ZERO
	# As mãos vão para o lugar delas na tela. De fora, quem manda é a animação do boneco.
	for lado: String in _forca:
		if lado == "D" and boneco.apontando():
			_forca.D = 0.0
			continue
		var quer := 1.0 if aqui and (lado == "E" or _gesto != "") else 0.0
		_forca[lado] = move_toward(_forca[lado], quer, delta / 0.22)
		if _forca[lado] > 0.0:
			boneco.alcancar(lado, _na_tela(_mao[lado]), smoothstep(0.0, 1.0, _forca[lado]), true)
		else:
			boneco.soltar(lado)


func _na_tela(p: Vector3) -> Vector3:
	return mesa.camera.global_transform * Vector3(p.x, p.y, -p.z)


## O gesto visto por quem faz: a mão direita passa na frente dos olhos e a cabeça vai junto.
func _gesticular(delta: float) -> void:
	var s := Vector3.ZERO
	if _gesto != "":
		_quando += delta
		var tempo := 1.6
		for g: Dictionary in Gestos.TODOS:
			if g.id == _gesto:
				tempo = g.tempo
		var p := Gestos.dos_olhos(_gesto, _quando, boneco.pancada())
		if p.has("D"):
			_mao.D = p.D
		s = p.get("cabeca", Vector3.ZERO) * smoothstep(0.0, 0.2, _quando) * (1.0 - smoothstep(tempo - 0.25, tempo, _quando))
		if _quando >= tempo:
			_gesto = ""
	_sacode = _sacode.lerp(s, 1.0 - exp(-18.0 * delta))


## Aponta com a mão na frente dos olhos, no rumo do que está debaixo do mouse. De fora, estica o braço de verdade.
func apontar(tela: Vector2) -> Dictionary:
	var alvo := mirar(tela)
	var cam := mesa.camera
	boneco.apontar(alvo.onde, cam.global_position + cam.project_ray_normal(tela) * 0.66 + cam.global_basis * Vector3(0.10, -0.13, 0) if dentro() else null)
	return alvo


# --- Apontar ----------------------------------------------------------------

## O que está debaixo do mouse: {"para": id, "onde": ponto} ou só {"onde": ponto}.
func mirar(tela: Vector2) -> Dictionary:
	var de := mesa.camera.project_ray_origin(tela)
	var dir := mesa.camera.project_ray_normal(tela)
	var melhor := {}
	var perto := 99.0
	for id in mesa._pessoas:
		var b: Boneco = mesa._pessoas[id].no
		if not b.visible:
			continue
		# A cabeça e o peito de cada um.
		for bola: Array in [[1.16, 0.36], [0.74, 0.36]]:
			var c := b.global_position + Vector3(0, bola[0], 0)
			var ao_longo := (c - de).dot(dir)
			if ao_longo > 0.3 and ao_longo < perto and (de + dir * ao_longo).distance_to(c) < bola[1]:
				perto = ao_longo
				melhor = {"para": id, "onde": b.global_position + Vector3(0, 1.1, 0)}
	if not melhor.is_empty():
		return melhor
	if dir.y < -0.02:
		var p := de + dir * ((Mesa.TAMPO - de.y) / dir.y)
		if Vector2(p.x, p.z).length() < mesa._raio.x + 0.1:
			return {"onde": p}
	return {"onde": de + dir * 5.0}


# --- Cartas na mão ------------------------------------------------------------

## lista: [{chave, dados, centro, tam, giro, apagada}, ...], com o centro e o tamanho de cada carta na tela.
## Cada carta fica na frente da câmera exatamente em cima do lugar dela, e a mão segura o leque por baixo.
func por_mao(lista: Array) -> void:
	var vistas := {}
	var meio := Vector2.ZERO
	var fundo := -INF
	# Olhando para baixo, as cartas saem da frente do corpo.
	var baixa: float = para_baixo() * lista[0].tam.y * 1.5 if not lista.is_empty() else 0.0
	for i in lista.size():
		var x: Dictionary = lista[i]
		vistas[x.chave] = true
		if not _cartas.has(x.chave) and not _tirar_do_baralho(x):
			continue
		var c: Dictionary = _cartas[x.chave]
		if c.cara != str(x.dados):
			_pintar(c, x.dados)
		c.chega = minf(1.0, c.chega + get_process_delta_time() / 0.45)
		var sobe := 1.0 - pow(1.0 - c.chega, 3.0)
		var longe := PERTO - i * 0.0016
		var onde: Vector2 = x.centro + Vector2(0, (1.0 - sobe) * x.tam.y * 1.4 + baixa)
		var cam := mesa.camera
		var p := cam.project_position(onde, longe)
		var metro := cam.project_position(onde + Vector2(1, 0), longe).distance_to(p)
		c.no.global_transform = Transform3D(cam.global_basis.rotated(cam.global_basis.z, -x.giro).scaled_local(Vector3.ONE * metro * x.tam.x / Mesa.CARTA_L), p)
		c.no.get_surface_override_material(0).set_shader_parameter("apagado", 0.55 if x.apagada else 0.0)
		meio += x.centro / lista.size()
		fundo = maxf(fundo, x.centro.y + x.tam.y / 2)
	for k in _cartas.keys():
		if not vistas.has(k):
			_vagas[_cartas[k].vaga] = null
			_cartas[k].no.queue_free()
			_cartas.erase(k)
	if boneco:
		boneco.esconder_leque(not lista.is_empty())
	if lista.is_empty():
		_mao.E = _mao.E.lerp(DESCANSO, 1.0 - exp(-8.0 * get_process_delta_time()))
		return
	var tela := get_viewport().get_visible_rect().size
	meio.x = clampf(meio.x, tela.x * 0.3, tela.x * 0.6)
	var pega := mesa.camera.global_transform.affine_inverse() * mesa.camera.project_position(Vector2(meio.x, fundo + lista[0].tam.y * 0.20 + baixa * 0.55), PERTO)
	_mao.E = _mao.E.lerp(Vector3(pega.x, pega.y, -pega.z), 1.0 - exp(-10.0 * get_process_delta_time()))


func _tirar_do_baralho(x: Dictionary) -> bool:
	var vaga := _vagas.find(null)
	if vaga < 0:
		return false
	_vagas[vaga] = x.chave
	var m := mesa._material(Mesa.CARTA, {"escrito": _atlas.get_texture(), "na_mao": 1.0})
	m.set_shader_parameter("recorte", Vector4(vaga % VAGAS.x / float(VAGAS.x), vaga / VAGAS.x / float(VAGAS.y), 1.0 / VAGAS.x, 1.0 / VAGAS.y))
	var no := mesa._nova_carta(m)
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)
	_cartas[x.chave] = {"no": no, "vaga": vaga, "chega": -0.12 * _cartas.size(), "cara": ""}
	return true


func _pintar(c: Dictionary, dados: Dictionary) -> void:
	c.cara = str(dados)
	var m: ShaderMaterial = c.no.get_surface_override_material(0)
	var nivel := int(dados.get("nivel", 0))
	mesa._vestir(m, Carta.nome_de(false, nivel))
	mesa._por_raios(c.no, nivel)
	if dados.get("oculta", false):
		m.set_shader_parameter("arte", Carta.VERSOS.resposta)
	var nome := "v%d" % c.vaga
	var velha := _atlas.get_node_or_null(nome)
	if velha:
		_atlas.remove_child(velha)
		velha.queue_free()
	var f: Control = mesa.fazer_face.call(dados, false, FACE)
	f.name = nome
	f.position = Vector2(c.vaga % VAGAS.x, c.vaga / VAGAS.x) * FACE * Mesa.PASSA + FACE * (Mesa.PASSA - Vector2.ONE) / 2
	_atlas.add_child(f)
	atualizar_faces()


func atualizar_faces() -> void:
	for i in 3:
		await get_tree().process_frame
	_atlas.render_target_update_mode = SubViewport.UPDATE_ONCE


## De onde sai a carta que a pessoa joga.
func lugar_da_mao() -> Vector3:
	return boneco.lugar_da_mao() if not dentro() else _na_tela(_mao.E)
