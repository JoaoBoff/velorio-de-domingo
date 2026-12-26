class_name Mesa
extends Node3D
## O quintal em 3D: a mesa, os bonecos com as cartas na mão e as cartas jogadas.
## Só mostra o estado; quem decide qualquer coisa é o main.gd e o servidor.

const CORPO := preload("res://modelos/corpo.obj")
const CABECA := preload("res://modelos/cabeca.obj")
const FOLHAS := preload("res://texturas/folhas.png")
const BARRO := preload("res://sombreadores/barro.gdshader")
const PISO := preload("res://sombreadores/piso.gdshader")
const TOALHA := preload("res://sombreadores/toalha.gdshader")
const CARTA := preload("res://sombreadores/carta.gdshader")

const TAMPO := 0.74
const CARTA_L := 0.15
const CARTA_A := 0.21
const MAO := 7
const DEITADA := Vector3(-PI / 2, 0, 0)
const VIRADA := Vector3(PI / 2, 0, 0)
## Tamanho de cada carta desenhada para virar textura.
const FACE := Vector2(200, 280)

## Cria o Control de uma carta (dados, é_pergunta) para ela aparecer escrita na mesa.
var fazer_face := Callable()
var fonte_letreiro: Font
## Enquadramentos: [posição, alvo, abertura, deslocamento].
var _vistas := {}
var _vista := ""
var _retrato := false
var _raio := Vector2(1.35, 0.95)

var camera: Camera3D
var _de := []
var _para := []
var _passo := 1.0
var _descida := 0.0
var _toalha: MeshInstance3D
var _petalas: CPUParticles3D
var _letreiro: Node3D
var _malha_carta: ArrayMesh
var _verso: ShaderMaterial
var _papel: ShaderMaterial
var _atlas: SubViewport
var _tempo := 0.0

## id do jogador -> {no, corpo, cabeca, mao, cartas, angulo, jogadas, olhar}
var _pessoas := {}
var _minhas_jogadas: Array[Node3D] = []
var _reveladas: Array = []
var _pergunta: Node3D
var _monte: Node3D
## Tudo que fica em cima da toalha. Some no editor, que usa só o pano de fundo.
var _objetos: Node3D
var _rodada := -1
var _texto_pergunta := ""
var _mostrou := ""
var _fase := ""


func _ready() -> void:
	_malha_carta = _fazer_carta()
	_verso = _material(CARTA)
	_papel = _material(CARTA, {"tipo": 2})
	_atlas = SubViewport.new()
	_atlas.size = Vector2i(int(FACE.x) * 6, int(FACE.y) * 5)
	_atlas.disable_3d = true
	_atlas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_atlas)
	_montar_luz()
	_montar_quintal()
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 30.0
	add_child(camera)
	ajustar(false)


# --- Cenário --------------------------------------------------------------

func _material(sombreador: Shader, valores := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sombreador
	m.set_shader_parameter("folhas", FOLHAS)
	for k in valores:
		m.set_shader_parameter(k, valores[k])
	return m


func _barro(cor: String) -> ShaderMaterial:
	return _material(BARRO, {"cor": Color(cor)})


func _peca(malha: Mesh, material: Material, onde := Vector3.ZERO, pai: Node = self) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = malha
	p.material_override = material
	p.position = onde
	pai.add_child(p)
	return p


func _montar_luz() -> void:
	var a := Environment.new()
	a.background_mode = Environment.BG_COLOR
	a.background_color = Color("cfe3e6")
	a.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	a.ambient_light_color = Color("a9b4d6")
	a.ambient_light_energy = 0.5
	a.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var w := WorldEnvironment.new()
	w.environment = a
	add_child(w)
	var s := DirectionalLight3D.new()
	add_child(s)
	s.look_at_from_position(Vector3(-0.46, 0.80, 0.38), Vector3.ZERO)
	s.light_color = Color("ffe9c4")
	s.light_energy = 0.72
	s.shadow_enabled = true
	s.shadow_blur = 1.6
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.2
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	s.directional_shadow_max_distance = 9.0


func _montar_quintal() -> void:
	var chao := PlaneMesh.new()
	chao.size = Vector2(16, 12)
	_peca(chao, _material(PISO), Vector3(0, 0, 1))
	_caixa(Vector3(16, 5.0, 0.2), "7fa892", Vector3(0, 2.5, -2.75))
	_caixa(Vector3(16, 0.42, 0.24), "e9e3d3", Vector3(0, 0.21, -2.73))
	for v in [[-2.55, -2.25, 1.0, "d8a32e"], [2.6, -2.2, 1.15, "c9452e"], [-3.3, -2.15, 0.7, "e9e3d3"], [3.45, -2.1, 0.8, "3f6f96"]]:
		_vaso(Vector3(v[0], 0, v[1]), v[2], v[3])
	_letreiro = Node3D.new()
	_letreiro.position = Vector3(0, 2.2, -2.64)
	add_child(_letreiro)

	_toalha = _peca(null, _material(TOALHA))
	var pe := CylinderMesh.new()
	pe.top_radius = 0.09
	pe.bottom_radius = 0.09
	pe.height = 0.7
	_peca(pe, _barro("5b4334"), Vector3(0, 0.35, 0))

	_objetos = Node3D.new()
	add_child(_objetos)
	_monte = Node3D.new()
	_objetos.add_child(_monte)
	for i in 9:
		var c := _nova_carta()
		_monte.add_child(c)
		c.position.y = i * 0.006
		c.rotation = VIRADA + Vector3(0, sin(i * 7.0) * 0.05, 0)
	_vela()

	_petalas = CPUParticles3D.new()
	_petalas.mesh = _petala()
	_petalas.material_override = _material(BARRO, {"cor": Color("ffbe2e")})
	_petalas.emitting = false
	_petalas.one_shot = true
	_petalas.amount = 90
	_petalas.lifetime = 4.5
	_petalas.explosiveness = 0.55
	_petalas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_petalas.emission_sphere_radius = 0.55
	_petalas.gravity = Vector3(0, -0.55, 0)
	_petalas.initial_velocity_min = 0.1
	_petalas.initial_velocity_max = 0.5
	_petalas.angle_max = 360.0
	_petalas.angular_velocity_min = -160.0
	_petalas.angular_velocity_max = 160.0
	_petalas.scale_amount_min = 0.7
	_petalas.scale_amount_max = 1.4
	_objetos.add_child(_petalas)


func _caixa(tamanho: Vector3, cor: String, onde: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = tamanho
	_peca(b, _barro(cor), onde)


## Gira um perfil [raio, altura] em volta do eixo Y.
func _torno(perfil: Array, lados := 20) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in perfil:
		for i in lados:
			var a := TAU * i / lados
			s.add_vertex(Vector3(cos(a) * p[0], p[1], sin(a) * p[0]))
	for j in perfil.size() - 1:
		for i in lados:
			var a := j * lados + i
			var b := j * lados + (i + 1) % lados
			for k in [a, a + lados, b, b, a + lados, b + lados]:
				s.add_index(k)
	s.generate_normals()
	return s.commit()


## Espada-de-são-jorge numa lata.
func _vaso(onde: Vector3, escala: float, cor: String) -> void:
	var v := Node3D.new()
	v.position = onde
	v.scale = Vector3.ONE * escala
	add_child(v)
	_peca(_torno([[0.0, 0.0], [0.17, 0.0], [0.18, 0.02], [0.21, 0.36], [0.225, 0.38], [0.2, 0.39], [0.19, 0.33], [0.0, 0.33]]), _barro(cor), Vector3.ZERO, v)
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash(onde)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in 13:
		var giro := Basis(Vector3.UP, sorte.randf() * TAU)
		var alto := sorte.randf_range(0.55, 1.15)
		var abre := sorte.randf_range(0.03, 0.26)
		var larg := sorte.randf_range(0.035, 0.05)
		var pe := giro * Vector3(0, 0.3, sorte.randf_range(0.02, 0.11))
		var antes := []
		for i in 8:
			var t := i / 7.0
			var meio := pe + giro * Vector3(sin(t * 5.0 + f) * 0.02, t * alto, t * t * abre)
			var l := larg * (0.7 + 0.6 * t) * sqrt(1.0 - pow(t, 4.0))
			var agora := [meio - giro.x * l + giro.z * 0.012, meio, meio + giro.x * l + giro.z * 0.012]
			if i > 0:
				for k in 2:
					for p in [antes[k], agora[k], antes[k + 1], antes[k + 1], agora[k], agora[k + 1]]:
						s.add_vertex(p)
			antes = agora
	s.generate_normals()
	_peca(s.commit(), _barro("4d7a45"), Vector3.ZERO, v)


func _vela() -> void:
	var v := Node3D.new()
	v.name = "Vela"
	_objetos.add_child(v)
	_peca(_torno([[0.0, 0.0], [0.075, 0.0], [0.085, 0.012], [0.07, 0.014], [0.0, 0.012]]), _barro("e9e3d3"), Vector3.ZERO, v)
	_peca(_torno([[0.032, 0.01], [0.031, 0.13], [0.026, 0.142], [0.02, 0.134], [0.0, 0.133]], 14), _barro("f6ecd2"), Vector3.ZERO, v)
	var fogo := StandardMaterial3D.new()
	fogo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fogo.albedo_color = Color("ffd873")
	var f := _peca(_torno([[0.0, 0.0], [0.009, 0.01], [0.012, 0.022], [0.007, 0.042], [0.0, 0.062]], 10), fogo, Vector3(0, 0.145, 0), v)
	f.name = "Fogo"
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _petala() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var antes := []
	for i in 6:
		var t := i / 5.0
		var l := 0.016 * sin(PI * pow(t, 0.7) * 0.97 + 0.05)
		var agora := [Vector3(-l, t * 0.055, t * t * 0.02), Vector3(l, t * 0.055, t * t * 0.02)]
		if i > 0:
			for p in [antes[0], agora[0], antes[1], antes[1], agora[0], agora[1]]:
				s.add_vertex(p)
		antes = agora
	s.generate_normals()
	return s.commit()


## Tampo e saia numa malha só. As dobras nascem na borda e abrem até a barra.
func _malha_toalha() -> ArrayMesh:
	const VOLTA := 144
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var aneis := [[0.0, 0.0, 0.0], [0.5, 0.0, 0.0], [0.97, 0.0, 0.0], [0.992, 0.006, 0.0], [1.0, 0.02, 0.02], [1.0, 0.09, 0.2], [1.0, 0.18, 0.45], [1.0, 0.27, 0.72], [1.0, 0.36, 1.0]]
	for a in aneis:
		for i in VOLTA + 1:
			var g := TAU * i / VOLTA
			var dobra := 0.5 * sin(g * 17.0 + 0.8 * sin(g * 3.0)) + 0.5 * sin(g * 10.0 + 1.7)
			var fora: float = a[2] * (0.045 + 0.042 * dobra)
			var raio: Vector2 = _raio * a[0] + Vector2.ONE * fora
			var p := Vector3(sin(g) * raio.x, TAMPO - a[1], cos(g) * raio.y)
			s.set_uv(Vector2(float(i) / VOLTA, a[2]))
			s.set_uv2(Vector2(p.x, p.z) if a[2] == 0.0 else Vector2(sin(g) * _raio.x, cos(g) * _raio.y) * (1.0 + a[1]))
			s.set_smooth_group(0)
			s.add_vertex(p)
	for j in aneis.size() - 1:
		for i in VOLTA:
			var a := j * (VOLTA + 1) + i
			var b := a + VOLTA + 1
			for k in [a, a + 1, b, a + 1, b + 1, b]:
				s.add_index(k)
	s.generate_normals()
	return s.commit()


func _fazer_carta() -> ArrayMesh:
	var m := ArrayMesh.new()
	for lado in 2:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var borda: Array[Vector2] = []
		for c in 4:
			var centro := Vector2(CARTA_L / 2 - 0.013, CARTA_A / 2 - 0.013) * Vector2([1, -1, -1, 1][c], [1, 1, -1, -1][c])
			for i in 5:
				borda.append(centro + Vector2.from_angle(PI / 2 * (c + i / 4.0)) * 0.013)
		var z := 0.0012 if lado == 0 else -0.0012
		for i in borda.size():
			var tres := [Vector2.ZERO, borda[(i + 1) % borda.size()], borda[i]]
			if lado == 1:
				tres = [tres[0], tres[2], tres[1]]
			for p in tres:
				var u: float = p.x / CARTA_L + 0.5
				s.set_uv(Vector2(u if lado == 0 else 1.0 - u, 0.5 - p.y / CARTA_A))
				s.set_normal(Vector3(0, 0, 1 if lado == 0 else -1))
				s.add_vertex(Vector3(p.x, p.y, z))
		s.commit(m)
	return m


## Carta em pé, com a frente para +Z.
func _nova_carta(frente: Material = null) -> MeshInstance3D:
	var c := MeshInstance3D.new()
	c.mesh = _malha_carta
	c.set_surface_override_material(0, frente if frente else _papel)
	c.set_surface_override_material(1, _verso)
	return c


## O nome do jogo pintado no muro.
func _pintar_letreiro(tamanho: float, onde: Vector3) -> void:
	var linhas := ["Velório", "de Domingo"]
	for f in _letreiro.get_children():
		f.queue_free()
	_letreiro.position = onde
	for i in linhas.size():
		var t := TextMesh.new()
		t.text = linhas[i]
		t.font = fonte_letreiro
		t.font_size = 96
		t.pixel_size = tamanho / 96.0
		t.depth = 0.004
		t.curve_step = 1.5
		var p := _peca(t, _barro("fbf8ef"), Vector3(0, -i * tamanho * 0.92, 0), _letreiro)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Câmera ---------------------------------------------------------------

func ajustar(retrato: bool) -> void:
	_retrato = retrato
	_raio = Vector2(0.92, 1.02) if retrato else Vector2(1.35, 0.92)
	_toalha.mesh = _malha_toalha()
	_pintar_letreiro(0.56 if retrato else 0.66, Vector3(0, 2.6 if retrato else 2.55, -2.64))
	camera.keep_aspect = Camera3D.KEEP_WIDTH if retrato else Camera3D.KEEP_HEIGHT
	if retrato:
		_vistas = {
			"inicio": [Vector3(0, 1.75, 4.1), Vector3(0, 1.1, 0), 38.0, Vector2(0, -0.62)],
			"sala": [Vector3(0, 2.5, 3.6), Vector3(0, 0.8, 0), 39.0, Vector2(0, -0.75)],
			"jogo": [Vector3(0, 2.75, 3.1), Vector3(0, 0.8, 0), 41.0, Vector2(0, -0.32)],
			"editor": [Vector3(0, 2.3, 0.5), Vector3(0, 0.74, 0.1), 38.0, Vector2.ZERO],
		}
	else:
		_vistas = {
			"inicio": [Vector3(0.0, 1.85, 5.2), Vector3(0, 1.22, 0), 37.0, Vector2(0.98, 0)],
			"sala": [Vector3(0, 3.0, 6.7), Vector3(0, 1.0, 0), 38.0, Vector2(0.09, 0.05)],
			"jogo": [Vector3(0, 2.95, 4.15), Vector3(0, 0.8, 0), 40.0, Vector2(-0.82, -0.44)],
			"editor": [Vector3(0, 2.1, 0.35), Vector3(0, 0.74, 0.0), 40.0, Vector2.ZERO],
		}
	_letreiro.visible = _vista == "inicio" or _vista == "sala" and not _retrato
	for id in _pessoas:
		var p: Dictionary = _pessoas[id]
		p.no.transform = _assento(p.angulo)
	_por_objetos()
	if _vista != "":
		_para = _vistas[_vista]
		_passo = 1.0


func _por_objetos() -> void:
	var y := TAMPO + 0.003
	if _retrato:
		_monte.position = Vector3(0.33, y, -0.3)
		_objetos.get_node("Vela").position = Vector3(-0.36, y, -0.36)
	else:
		_monte.position = Vector3(0.42, y, -0.33)
		_objetos.get_node("Vela").position = Vector3(-0.46, y, -0.36)


func olhar(vista: String) -> void:
	if vista == _vista:
		return
	_de = _agora() if _vista != "" else _vistas[vista]
	_vista = vista
	_objetos.visible = vista != "editor"
	_letreiro.visible = vista == "inicio" or vista == "sala" and not _retrato
	_para = _vistas[vista]
	_passo = 0.0


func _agora() -> Array:
	var t := ease(_passo, -2.2)
	var r := []
	for i in 4:
		r.append(lerp(_de[i], _para[i], t) if not _de.is_empty() else _para[i])
	return r


func _process(delta: float) -> void:
	_tempo += delta
	if _vista == "":
		return
	_passo = minf(1.0, _passo + delta / 1.3)
	var v := _agora()
	var balanco := Vector3(sin(_tempo * 0.21) * 0.035, sin(_tempo * 0.17) * 0.02, 0) * (0.0 if _vista == "editor" else 1.0)
	camera.look_at_from_position(v[0] + balanco, v[1])
	camera.fov = v[2]
	camera.h_offset = v[3].x
	# No celular com a mesa cheia, a cena desce para as plaquinhas caberem.
	var cheia := _retrato and _vista == "jogo" and _pessoas.size() > 6
	_descida = lerpf(_descida, 0.34 if cheia else 0.0, 1.0 - exp(-3.0 * delta))
	camera.v_offset = v[3].y + _descida
	_objetos.get_node("Vela/Fogo").scale = Vector3(1.0, 1.0 + 0.12 * sin(_tempo * 9.0) + 0.08 * sin(_tempo * 13.7), 1.0)
	for id in _pessoas:
		_animar(_pessoas[id], float(hash(id) % 97), delta)


func _animar(p: Dictionary, fase: float, delta: float) -> void:
	var t := _tempo + fase
	p.corpo.scale.y = 1.0 + 0.006 * sin(t * 1.7)
	p.no.rotation.z = 0.014 * sin(t * 0.6)
	p.mao.position.y = 1.02 + 0.006 * sin(t * 1.7) + 0.004 * sin(t * 0.9)
	# De vez em quando a pessoa tira os olhos das cartas e espia a mesa.
	var alvo: Vector2 = p.olhar
	if alvo == Vector2.ZERO:
		var espia := smoothstep(0.55, 0.75, sin(t * 0.43) * sin(t * 0.27 + fase))
		alvo = Vector2(sin(floorf(t * 0.4) * 12.9) * 0.55 * espia, lerpf(-0.42, -0.05, espia))
	var peso := 1.0 - exp(-4.0 * delta)
	p.cabeca.rotation.y = lerp_angle(p.cabeca.rotation.y, alvo.x, peso)
	p.cabeca.rotation.x = lerp_angle(p.cabeca.rotation.x, alvo.y, peso)


# --- Pessoas --------------------------------------------------------------

## Ângulo 0 é o lugar de quem joga, junto da câmera. Cresce para a esquerda.
func _borda(angulo: float, distancia: float) -> Vector3:
	return Vector3(-sin(angulo) * (_raio.x + distancia), 0, cos(angulo) * (_raio.y + distancia))


func _assento(angulo: float) -> Transform3D:
	var onde := _borda(angulo, 0.2)
	return Transform3D(Basis.looking_at(Vector3(-onde.x * 0.8, 0, -onde.z).normalized()), onde)


func _nova_pessoa(id: Variant, angulo: float) -> Dictionary:
	var no := Node3D.new()
	no.transform = _assento(angulo)
	add_child(no)
	var branco := _barro("f4f2ee")
	# Todos saem do mesmo molde, com alturas e larguras um pouco diferentes.
	var h := hash(str(id) + "boneco")
	var medida := Vector3(0.93 + 0.17 * ((h % 100) / 100.0), 0.95 + 0.09 * ((h / 100 % 100) / 100.0), 1.0)
	var molde := Node3D.new()
	molde.scale = medida
	no.add_child(molde)
	var corpo := _peca(CORPO, branco, Vector3.ZERO, molde)
	var cabeca := _peca(CABECA, branco, Vector3(0, 1.09, -0.01), molde)
	_peca(_torno([[0.0, 0.0], [0.15, 0.0], [0.15, 0.03], [0.12, 0.05], [0.13, 0.40], [0.18, 0.42], [0.18, 0.46], [0.0, 0.46]]), _barro("8a5a3a"), Vector3.ZERO, no)
	var mao := Node3D.new()
	mao.position = Vector3(0, 1.02, -0.395)
	mao.rotation.x = -0.28
	molde.add_child(mao)
	var p := {"no": no, "corpo": corpo, "cabeca": cabeca, "mao": mao, "cartas": -1, "angulo": angulo, "jogadas": [], "olhar": Vector2.ZERO, "material": branco}
	molde.scale = medida * 0.01
	create_tween().tween_property(molde, "scale", medida, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return p


func _dar_cartas(p: Dictionary, quantas: int) -> void:
	if p.cartas == quantas:
		return
	p.cartas = quantas
	for c in p.mao.get_children():
		c.queue_free()
	for i in quantas:
		var c := _nova_carta()
		var a := (i - (quantas - 1) / 2.0) * -0.17
		c.rotation.z = a
		c.position = Vector3(-sin(a) * 0.2, cos(a) * 0.2 - 0.14, i * 0.0035)
		c.scale = Vector3.ONE * 0.9
		p.mao.add_child(c)


func _sentar(lista: Array) -> void:
	for id in _pessoas.keys():
		if not lista.has(id):
			for c in _pessoas[id].jogadas:
				c.queue_free()
			_pessoas[id].no.queue_free()
			_pessoas.erase(id)
	for i in lista.size():
		var a := deg_to_rad(lerpf(48.0, 312.0, (i + 0.5) / lista.size()))
		if not _pessoas.has(lista[i]):
			_pessoas[lista[i]] = _nova_pessoa(lista[i], a)
		elif not is_equal_approx(_pessoas[lista[i]].angulo, a):
			_pessoas[lista[i]].angulo = a
			create_tween().tween_property(_pessoas[lista[i]].no, "transform", _assento(a), 0.6).set_trans(Tween.TRANS_SINE)


## Ponto na tela logo acima da cabeça de alguém.
func acima_de(id: Variant) -> Vector2:
	var p: Dictionary = _pessoas.get(id, {})
	return camera.unproject_position(p.no.global_position + Vector3(0, 1.5, 0)) if not p.is_empty() else Vector2(-999, -999)


# --- Partida --------------------------------------------------------------

## Mesa de enfeite para a tela inicial.
func enfeitar() -> void:
	_limpar_rodada()
	_rodada = -1
	_sentar(["a", "b", "c", "d", "e"])
	for id in _pessoas:
		_pessoas[id].olhar = Vector2.ZERO
		_dar_cartas(_pessoas[id], MAO)


func mostrar(e: Dictionary) -> void:
	var ids: Array = e.jogadores.map(func(j: Dictionary) -> int: return int(j.id))
	var eu := ids.find(int(e.eu))
	_sentar(ids.slice(eu + 1) + ids.slice(0, eu))
	if e.fase == "lobby":
		_limpar_rodada()
		_rodada = -1
		for id in _pessoas:
			_pessoas[id].olhar = Vector2(0, -0.08)
			_dar_cartas(_pessoas[id], 0)
		return
	if _rodada != int(e.rodada) or _texto_pergunta != e.pergunta:
		_rodada = int(e.rodada)
		_texto_pergunta = e.pergunta
		_limpar_rodada()
		_virar_pergunta(e.pergunta)
		if e.regra == "maos":
			_passar(5)
	if _fase == "passando" and e.fase == "jogando":
		_passar(1)
	_fase = e.fase
	var aberto: bool = not e.jogadas.is_empty()
	for j in e.jogadores:
		var id := int(j.id)
		var n := int(e.lacunas) if j.jogou else 0
		if id == int(e.eu):
			if n > 0 and not aberto and _minhas_jogadas.is_empty():
				_minhas_jogadas.assign(_jogar(n, 0.0, camera.global_position + Vector3(0, -1.0, -1.0)))
			continue
		var p: Dictionary = _pessoas[id]
		p.material.set_shader_parameter("apagado", 0.0 if j.online else 1.0)
		if n > 0 and not aberto and p.jogadas.is_empty():
			p.jogadas = _jogar(n, p.angulo, p.mao.global_position)
		# O juiz não joga: as cartas dele ficam fora da mão.
		_dar_cartas(p, 0 if e.juiz != null and id == int(e.juiz) else MAO - n)
	if aberto:
		_revelar(e.jogadas)
	_olhares(e)


## Cartas indo de cada mão para a mão de quem está à esquerda.
func _passar(quantas: int) -> void:
	var minha := camera.global_position + Vector3(0, -1.0, -1.0)
	var maos := [minha]
	var ids := _pessoas.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool: return _pessoas[a].angulo < _pessoas[b].angulo)
	for id in ids:
		maos.append(_pessoas[id].mao.global_position)
	for i in maos.size():
		for k in quantas:
			var c := _nova_carta()
			_objetos.add_child(c)
			c.position = maos[i]
			c.rotation = VIRADA
			_voar(c, maos[(i + 1) % maos.size()], VIRADA + Vector3(0, 0.6, 0), k * 0.09, 0.9)
			create_tween().tween_callback(c.queue_free).set_delay(0.95 + k * 0.09)


func _limpar_rodada() -> void:
	for id in _pessoas:
		_recolher(_pessoas[id].jogadas)
		_pessoas[id].jogadas = []
	_recolher(_minhas_jogadas)
	_minhas_jogadas.clear()
	for g in _reveladas:
		_recolher(g)
	_reveladas = []
	_mostrou = ""
	if _pergunta:
		_recolher([_pergunta])
		_pergunta = null


func _recolher(cartas: Array) -> void:
	for c in cartas:
		var t := create_tween()
		t.tween_property(c, "position", _monte.position + Vector3(0, 0.06, 0), 0.35).set_trans(Tween.TRANS_SINE)
		t.parallel().tween_property(c, "rotation", VIRADA, 0.35)
		t.tween_callback(c.queue_free)


func _virar_pergunta(texto: String) -> void:
	_por_face(0, texto, true)
	_pergunta = _nova_carta(_frente(0))
	_pergunta.scale = Vector3.ONE * 1.35
	_objetos.add_child(_pergunta)
	_pergunta.position = _monte.position + Vector3(0, 0.07, 0)
	_pergunta.rotation = VIRADA
	_voar(_pergunta, Vector3(0, TAMPO + 0.006, -0.16 if not _retrato else -0.22), DEITADA + Vector3(0, 0.05, 0), 0.35, 0.75)


func _voar(c: Node3D, onde: Vector3, giro: Vector3, espera: float, tempo: float) -> void:
	var de := c.position
	var girava := c.rotation
	var t := create_tween()
	t.tween_interval(espera)
	t.tween_method(func(x: float) -> void:
		c.position = de.lerp(onde, x) + Vector3(0, sin(x * PI) * 0.16, 0)
		c.rotation = girava.lerp(giro, x), 0.0, 1.0, tempo).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _jogar(n: int, angulo: float, de: Vector3) -> Array:
	var cartas := []
	for i in n:
		var c := _nova_carta()
		_objetos.add_child(c)
		c.position = de
		c.rotation = VIRADA + Vector3(-0.8, -angulo, 0)
		var onde := _borda(angulo, 0.0) * (0.78 if not _retrato else 0.72) + Vector3((i - (n - 1) / 2.0) * 0.07, TAMPO + 0.004 + i * 0.003, 0)
		_voar(c, onde, VIRADA + Vector3(0, sin(angulo * 9.0 + i) * 0.3, 0), i * 0.12, 0.6)
		cartas.append(c)
	return cartas


func _revelar(jogadas: Array) -> void:
	if _reveladas.is_empty():
		for id in _pessoas:
			_recolher(_pessoas[id].jogadas)
			_pessoas[id].jogadas = []
		_recolher(_minhas_jogadas)
		_minhas_jogadas.clear()
		var por_linha := 5 if not _retrato else 4
		var linhas := ceili(jogadas.size() / float(por_linha))
		var vaga := 1
		for i in jogadas.size():
			var grupo := []
			var l := i / por_linha
			var na_linha := mini(por_linha, jogadas.size() - l * por_linha)
			var passo := (0.36 if not _retrato else 0.27) if jogadas[i].cartas.size() > 1 else (0.25 if not _retrato else 0.2)
			var centro := Vector3((i % por_linha - (na_linha - 1) / 2.0) * passo, TAMPO + 0.005, 0.19 + l * 0.27 - (0.0 if linhas < 3 else 0.06))
			for k in jogadas[i].cartas.size():
				if vaga < 30:
					_por_face(vaga, jogadas[i].cartas[k], false)
				var c := _nova_carta(_frente(mini(vaga, 29)))
				vaga += 1
				_objetos.add_child(c)
				c.position = _monte.position + Vector3(0, 0.06, 0)
				c.rotation = VIRADA
				c.scale = Vector3.ONE * 1.2
				var n: int = jogadas[i].cartas.size()
				_voar(c, centro + Vector3((k - (n - 1) / 2.0) * 0.06, k * 0.003, k * 0.012), DEITADA + Vector3(0, sin(i * 5.0 + k * 2.0) * 0.07, 0), 0.4 + i * 0.12, 0.6)
				grupo.append(c)
			_reveladas.append(grupo)
	var ha_vencedora := jogadas.any(func(g: Dictionary) -> bool: return g.get("venceu", false))
	for i in mini(jogadas.size(), _reveladas.size()):
		var venceu: bool = jogadas[i].get("venceu", false)
		for c in _reveladas[i]:
			var m: ShaderMaterial = c.get_surface_override_material(0)
			m.set_shader_parameter("brilho", 0.28 if venceu else 0.0)
			m.set_shader_parameter("apagado", 1.0 if ha_vencedora and not venceu else 0.0)


func _olhares(e: Dictionary) -> void:
	var vencedores: Array = e.vencedores.map(func(v: Variant) -> int: return int(v))
	var acabou: bool = e.fase in ["resultado", "fim"]
	for id in _pessoas:
		var p: Dictionary = _pessoas[id]
		var alvo := Vector3(0, 0.8, 0.15)
		if acabou and not vencedores.is_empty():
			var v: int = vencedores[0]
			alvo = _borda(_pessoas[v].angulo if _pessoas.has(v) else 0.0, 0.2) + Vector3(0, 1.25, 0)
		elif e.jogadas.is_empty():
			p.olhar = Vector2.ZERO
			continue
		if acabou and vencedores.has(id):
			p.olhar = Vector2(0, 0.12)
			continue
		var d: Vector3 = p.no.global_transform.affine_inverse() * alvo - Vector3(0, 1.25, 0)
		p.olhar = Vector2(clampf(atan2(-d.x, -d.z), -1.1, 1.1), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.3))
	var marca := "%s%d" % [e.fase, int(e.rodada)]
	if not acabou or _mostrou == marca:
		return
	_mostrou = marca
	for v in vencedores:
		var onde := Vector3(0, 1.5, _raio.y * 0.5)
		if _pessoas.has(v):
			var p: Dictionary = _pessoas[v]
			onde = p.no.position + Vector3(0, 1.9, 0)
			var t := create_tween().set_loops(3 if e.fase == "resultado" else 8)
			t.tween_property(p.no, "position:y", 0.13, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t.tween_property(p.no, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_petalas.position = onde
		_petalas.restart()


# --- Cartas escritas --------------------------------------------------------

func _frente(vaga: int) -> ShaderMaterial:
	return _material(CARTA, {"tipo": 1, "face": _atlas.get_texture(), "recorte": Vector4(vaga % 6 / 6.0, vaga / 6 / 5.0, 1 / 6.0, 1 / 5.0)})


func _por_face(vaga: int, dados: Variant, pergunta: bool) -> void:
	var nome := "v%d" % vaga
	var velha := _atlas.get_node_or_null(nome)
	if velha:
		_atlas.remove_child(velha)
		velha.queue_free()
	var c: Control = fazer_face.call(dados, pergunta)
	c.name = nome
	c.position = Vector2(vaga % 6, vaga / 6) * FACE
	c.size = FACE
	_atlas.add_child(c)
	atualizar_faces()


## Redesenha as cartas da mesa, por exemplo quando uma imagem termina de chegar.
func atualizar_faces() -> void:
	for i in 3:
		await get_tree().process_frame
	_atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
