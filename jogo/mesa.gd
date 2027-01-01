class_name Mesa
extends Node3D
## O picadeiro em 3D: a plateia, a mesa, os bonecos com as cartas na mão e as cartas jogadas.
## Só mostra o estado; quem decide qualquer coisa é o main.gd e o servidor.

const VULTOS := [preload("res://modelos/vulto_liso.obj"), preload("res://modelos/vulto_coque.obj"), preload("res://modelos/vulto_chapeu.obj"), preload("res://modelos/vulto_cheio.obj")]
const BARRO := preload("res://sombreadores/barro.gdshader")
const PALCO := preload("res://sombreadores/palco.gdshader")
const FELTRO := preload("res://sombreadores/feltro.gdshader")
const MADEIRA := preload("res://sombreadores/madeira.gdshader")
const PLATEIA := preload("res://sombreadores/plateia.gdshader")
const LAMPADA := preload("res://sombreadores/lampada.gdshader")
const CARTA := preload("res://sombreadores/carta.gdshader")
const FACHO := preload("res://sombreadores/facho.gdshader")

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
var _tampo: MeshInstance3D
var _aro: MeshInstance3D
var _palco: ShaderMaterial
var _gente: ShaderMaterial
var _festa := 0.0
var _funeral: Node3D
## Holofote de quem ganhou: 0 apagado, 1 aceso.
var _facho: MeshInstance3D
var _holofote := 0.0
var _foco := Vector3.ZERO
var _vencedor: Variant = null
var _sol: DirectionalLight3D
var _plateia: Array[MultiMesh] = []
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
## Tudo que fica em cima da mesa. Some no editor, que usa só o feltro de fundo.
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
	_montar_circo()
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 30.0
	add_child(camera)
	ajustar(false)


# --- Cenário --------------------------------------------------------------

func _material(sombreador: Shader, valores := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sombreador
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
	a.background_color = Color("1d0f17")
	a.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	a.ambient_light_color = Color("a58fb8")
	a.ambient_light_energy = 0.42
	a.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var w := WorldEnvironment.new()
	w.environment = a
	add_child(w)
	var s := DirectionalLight3D.new()
	_sol = s
	add_child(s)
	s.look_at_from_position(Vector3(-0.42, 1.0, 0.34), Vector3.ZERO)
	s.light_color = Color("ffe3b8")
	s.light_energy = 0.86
	s.shadow_enabled = true
	s.shadow_blur = 1.6
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 2.0
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	s.directional_shadow_max_distance = 9.0


## Menos detalhe para aparelho lento: some a sombra e metade da plateia.
func aliviar() -> void:
	_sol.shadow_enabled = false
	for mm in _plateia:
		mm.visible_instance_count = mm.instance_count / 2


func _montar_circo() -> void:
	# Tablado, com a mureta pintada em volta.
	_palco = _material(PALCO)
	var tablado := CylinderMesh.new()
	tablado.top_radius = 2.75
	tablado.bottom_radius = 2.75
	tablado.height = 0.3
	tablado.radial_segments = 96
	_peca(tablado, _palco, Vector3(0, -0.15, 0))
	var fundo := {"cor": Color("7a2430"), "cor_listra": Color("d9c3a0")}
	_fora(_torno([[2.76, 0.0], [2.76, 0.17], [2.80, 0.20], [2.98, 0.20], [3.02, 0.17], [3.02, -0.3]], 96), fundo.merged({"listras": 40.0}))
	_fora(_torno([[2.9, -0.3], [9.5, -0.3]], 48), {"cor": Color("6b4630")})
	# Lona: parede e teto listrados.
	_fora(_torno([[9.2, -0.3], [9.0, 2.7], [8.8, 3.1], [5.2, 4.6], [2.2, 6.3], [0.3, 8.0]], 96), fundo.merged({"listras": 26.0}))
	_arquibancada()
	_lampadas()

	_letreiro = Node3D.new()
	_letreiro.position = Vector3(0, 2.2, -2.64)
	add_child(_letreiro)

	_tampo = _peca(null, _material(FELTRO))
	_aro = _peca(null, _material(MADEIRA))
	_peca(_torno([[0.0, 0.66], [0.30, 0.66], [0.30, 0.62], [0.12, 0.58], [0.085, 0.52], [0.13, 0.46], [0.175, 0.36], [0.15, 0.26], [0.09, 0.21], [0.13, 0.18], [0.14, 0.15], [0.42, 0.09], [0.46, 0.05], [0.46, 0.0]], 32), _material(MADEIRA))

	_velorio()

	_facho = _peca(_torno([[0.05, 4.2], [0.62, 0.0]], 40), _material(FACHO))
	_facho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_facho.visible = false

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


## O defunto da festa: caixão aberto em cavaletes, velas altas e coroas de flores com faixa.
func _velorio() -> void:
	_funeral = Node3D.new()
	add_child(_funeral)
	var madeira := _material(MADEIRA)
	var caixao := Node3D.new()
	caixao.rotation.y = PI / 2
	_funeral.add_child(caixao)
	# Meia largura em cada ponto do comprimento, da cabeça aos pés.
	var planta := [Vector2(-0.16, -0.78), Vector2(-0.29, -0.42), Vector2(-0.17, 0.80), Vector2(0.17, 0.80), Vector2(0.29, -0.42), Vector2(0.16, -0.78)]
	_peca(_prisma(planta, 0.50, 0.80, 1.0), madeira, Vector3.ZERO, caixao)
	_peca(_prisma(planta, 0.795, 0.83, 1.05), _barro("c99a3c"), Vector3.ZERO, caixao)
	_peca(_prisma(planta, 0.825, 0.845, 0.90), _barro("f3e6ee"), Vector3.ZERO, caixao)
	# A tampa, encostada atrás, com a cruz dourada.
	var tampa := Node3D.new()
	tampa.position = Vector3(0.40, 0.0, 0)
	tampa.rotation = Vector3(0, 0, -1.25)
	caixao.add_child(tampa)
	_peca(_prisma(planta, 0.0, 0.07, 1.0), madeira, Vector3(-0.72, 0.10, 0), tampa)
	for lado in [-1, 1]:
		for z in [-0.45, 0.05, 0.52]:
			var alca := TorusMesh.new()
			alca.inner_radius = 0.035
			alca.outer_radius = 0.055
			alca.rings = 16
			alca.ring_segments = 8
			var a := _peca(alca, _barro("d8a63f"), Vector3(lado * (0.27 if z < 0.0 else 0.215 - 0.03 * z), 0.64, z), caixao)
			a.rotation.z = PI / 2
	for z in [-0.5, 0.5]:
		for x in [-0.16, 0.16]:
			var pe := CylinderMesh.new()
			pe.top_radius = 0.022
			pe.bottom_radius = 0.03
			pe.height = 0.52
			pe.radial_segments = 10
			_peca(pe, madeira, Vector3(x, 0.25, z), caixao)
	# Quem está no caixão: só a cabeça e as mãos cruzadas, com um buquê.
	var morto := Node3D.new()
	# Deitado de costas, com o rosto virado para quem está na mesa.
	var olhar := Vector3(-0.80, 0.60, 0)
	var topo := Vector3(0, 0, -1)
	morto.position = Vector3(0, 0.95, -0.42)
	morto.basis = Basis(topo.cross(-olhar), topo, -olhar)
	caixao.add_child(morto)
	var rosto := Figuras.material("d5dccb")
	rosto.set_shader_parameter("parte", 2)
	rosto.set_shader_parameter("olhos", 6)
	_peca(Figuras.CABECA, rosto, Vector3(0, -0.05, 0), morto)
	_peca(load("res://modelos/topete.obj"), _barro("4b4450"), Vector3(0, -0.05, 0), morto)
	_flores(caixao, Vector3(0, 0.87, 0.02), 0.0, 0.14, 14, [Color("fbfaf6"), Color("ffc233")], Basis.IDENTITY, 1.2)
	for lado in [-1, 1]:
		_coroa(Vector3(lado * 1.28, 0.0, 0.0), -lado * 0.35, ["Já foi tarde", "Saudade do wi-fi"][0 if lado < 0 else 1], [Color("c2402a"), Color("fbfaf6")] if lado < 0 else [Color("ffc233"), Color("a55fd6")])
		var vara := CylinderMesh.new()
		vara.top_radius = 0.018
		vara.bottom_radius = 0.022
		vara.height = 0.9
		_peca(vara, _barro("d8a63f"), Vector3(lado * 0.92, 0.45, 0.22), _funeral)
		_peca(_torno([[0.0, 0.0], [0.10, 0.0], [0.10, 0.02], [0.0, 0.03]]), _barro("d8a63f"), Vector3(lado * 0.92, 0.0, 0.22), _funeral)
		_peca(_torno([[0.032, 0.88], [0.030, 1.06], [0.0, 1.07]], 12), _barro("f6ecd2"), Vector3(lado * 0.92, 0, 0.22), _funeral)
	_acender([Vector3(-0.92, 1.11, 0.22), Vector3(0.92, 1.11, 0.22)], 0.30, _funeral)


## Coroa de flores num cavalete, com uma faixa atravessada.
func _coroa(onde: Vector3, giro: float, frase: String, cores: Array) -> void:
	var c := Node3D.new()
	c.position = onde
	c.rotation = Vector3(-0.12, giro, 0)
	_funeral.add_child(c)
	var aro := TorusMesh.new()
	aro.inner_radius = 0.20
	aro.outer_radius = 0.36
	aro.ring_segments = 12
	aro.rings = 32
	var verde := _peca(aro, _barro("2f5a3a"), Vector3(0, 0.92, 0), c)
	verde.rotation.x = PI / 2
	verde.scale.y = 0.6
	for lado in [-1, 1]:
		var perna := CylinderMesh.new()
		perna.top_radius = 0.014
		perna.bottom_radius = 0.018
		perna.height = 1.2
		_peca(perna, _material(MADEIRA), Vector3(lado * 0.17, 0.58, -0.07), c).rotation.z = lado * 0.16
	_flores(c, Vector3(0, 0.92, 0.035), 0.235, 0.325, 46, cores, Basis(Vector3.RIGHT, PI / 2), 1.5)
	var faixa := BoxMesh.new()
	faixa.size = Vector3(0.92, 0.13, 0.008)
	var f := _peca(faixa, _barro("6e2f86"), Vector3(0, 0.90, 0.10), c)
	f.rotation.z = 0.13
	var t := TextMesh.new()
	t.text = frase
	t.font = fonte_letreiro
	t.font_size = 64
	t.pixel_size = 0.00135
	t.depth = 0.006
	t.curve_step = 2.0
	_peca(t, _barro("ffe2a0"), Vector3(0, 0, 0.008), f)


func _flores(pai: Node3D, centro: Vector3, de: float, ate: float, quantas: int, cores: Array, base: Basis, tamanho: float) -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = quantas
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = preload("res://modelos/flor.obj")
	mm.instance_count = quantas
	for i in quantas:
		# O ângulo áureo espalha sem deixar buraco.
		var a := i * 2.39996
		var r := lerpf(de, ate, sqrt(sorte.randf()) if de == 0.0 else sorte.randf())
		var p := Vector3(cos(a) * r, sorte.randf_range(0.0, 0.035), sin(a) * r)
		var giro := Basis.from_euler(Vector3(sorte.randf_range(-0.4, 0.4), sorte.randf() * TAU, sorte.randf_range(-0.4, 0.4)))
		mm.set_instance_transform(i, Transform3D(base * giro.scaled(Vector3.ONE * tamanho * sorte.randf_range(0.8, 1.15)), centro + base * p))
		mm.set_instance_color(i, cores[i % cores.size()])
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = _barro("ffffff")
	pai.add_child(m)


## Polígono em pé, de y0 a y1, com as quinas marcadas.
func _prisma(planta: Array, y0: float, y1: float, escala: float) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	var n := planta.size()
	for i in n:
		var a: Vector2 = planta[i] * escala
		var b: Vector2 = planta[(i + 1) % n] * escala
		var p := [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]
		for k in [0, 1, 2, 0, 2, 3]:
			s.set_uv(Vector2(p[k].y, p[k].z))
			s.add_vertex(p[k])
		for v in [a, b, Vector2.ZERO]:
			s.set_uv(Vector2(v.x, v.y))
			s.add_vertex(Vector3(v.x, y1, v.y))
	s.generate_normals()
	return s.commit()


## Gira um perfil [raio, altura] em volta do eixo Y. Com menos de uma volta, o vão fica do lado da câmera.
func _torno(perfil: Array, lados := 20, volta := TAU) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ao_longo := 0.0
	for j in perfil.size():
		if j > 0:
			ao_longo += Vector2(perfil[j][0], perfil[j][1]).distance_to(Vector2(perfil[j - 1][0], perfil[j - 1][1]))
		for i in lados + 1:
			var a := -PI / 2 + volta * (float(i % lados if volta == TAU else i) / lados - 0.5)
			s.set_uv(Vector2(absf(float(i) / lados - 0.5) * 1.6, ao_longo))
			s.add_vertex(Vector3(cos(a) * perfil[j][0], perfil[j][1], sin(a) * perfil[j][0]))
	for j in perfil.size() - 1:
		for i in lados:
			var a := j * (lados + 1) + i
			var b := a + lados + 1
			for k in [a, b, a + 1, a + 1, b, b + 1]:
				s.add_index(k)
	s.generate_normals()
	return s.commit()


## Peça que só recebe a luz que vaza do palco.
func _fora(malha: Mesh, valores: Dictionary) -> MeshInstance3D:
	var p := _peca(malha, _material(PLATEIA, valores))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Degraus em arco e gente sentada neles. São só vultos, de quatro moldes.
func _arquibancada() -> void:
	const FILAS := 6
	const ARCO := deg_to_rad(236.0)
	_gente = _material(PLATEIA, {"cor": Color("8d5458"), "gente": 1.0})
	var lugares := [[], [], [], []]
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 7
	for f in FILAS:
		var r := 3.65 + f * 0.62
		var y := -0.02 + f * 0.30
		_fora(_torno([[r - 0.30, y - 0.34], [r - 0.30, y - 0.01], [r - 0.28, y], [r + 0.34, y]], 64, ARCO), {"cor": Color("5a2a30")})
		var n := int(r * ARCO / 0.50)
		for i in n:
			if sorte.randf() < 0.07:
				continue
			var a := -PI / 2 + ARCO * ((i + 0.5 + sorte.randf_range(-0.16, 0.16) + 0.5 * (f % 2)) / (n + 0.5) - 0.5)
			var onde := Vector3(cos(a) * r, y - sorte.randf_range(0.0, 0.07), sin(a) * r)
			var base := Basis.looking_at(Vector3(-onde.x, 0, -onde.z)).rotated(Vector3.UP, sorte.randf_range(-0.3, 0.3))
			lugares[sorte.randi() % 4].append(Transform3D(base.scaled(Vector3.ONE * sorte.randf_range(0.88, 1.08)), onde))
	for v in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = VULTOS[v]
		mm.instance_count = lugares[v].size()
		for i in lugares[v].size():
			mm.set_instance_transform(i, lugares[v][i])
			mm.set_instance_custom_data(i, Color(sorte.randf(), sorte.randf(), sorte.randf(), 0))
		_plateia.append(mm)
		_multidao(mm, _gente)


func _multidao(mm: MultiMesh, material: Material, pai: Node = self) -> void:
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(m)


## Varais de lâmpadas que descem do mastro até a parede da lona.
func _lampadas() -> void:
	var pontos := []
	for v in 9:
		var a := -PI / 2 + deg_to_rad(230.0) * (v / 8.0 - 0.5)
		var alto := Vector3(cos(a) * 0.7, 4.9, sin(a) * 0.7)
		var baixo := Vector3(cos(a) * 7.6, 3.2, sin(a) * 7.6)
		var fio := SurfaceTool.new()
		fio.begin(Mesh.PRIMITIVE_LINE_STRIP)
		for i in 25:
			var t := i / 24.0
			var p := alto.lerp(baixo, t) - Vector3(0, sin(t * PI) * 0.85, 0)
			fio.add_vertex(p)
			if i % 2 == 1:
				pontos.append(p - Vector3(0, 0.05, 0))
		_fora(fio.commit(), {"cor": Color("2a1218")})
	_acender(pontos, 0.42)


func _acender(pontos: Array, tamanho: float, pai: Node = self) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * tamanho
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = pontos.size()
	for i in pontos.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pontos[i]))
	_multidao(mm, _material(LAMPADA), pai)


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


## Anéis em volta da mesa oval. Cada anel é [escala, para fora, altura].
func _oval(aneis: Array, em_metros: bool) -> ArrayMesh:
	const VOLTA := 96
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ao_longo := 0.0
	for j in aneis.size():
		var a: Array = aneis[j]
		if j > 0:
			ao_longo += Vector2(a[1], a[2]).distance_to(Vector2(aneis[j - 1][1], aneis[j - 1][2]))
		for i in VOLTA + 1:
			# O último ponto repete o primeiro exato, senão aparece uma emenda.
			var g := TAU * (i % VOLTA) / VOLTA
			var p := Vector3(sin(g) * (_raio.x * a[0] + a[1]), a[2], cos(g) * (_raio.y * a[0] + a[1]))
			s.set_uv(Vector2(p.x, p.z) if em_metros else Vector2(ao_longo, (PI - absf(TAU * i / VOLTA - PI)) * 1.1))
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


func vestir_cartas(cor: Color) -> void:
	_verso.set_shader_parameter("cor", cor)


## Carta em pé, com a frente para +Z.
func _nova_carta(frente: Material = null) -> MeshInstance3D:
	var c := MeshInstance3D.new()
	c.mesh = _malha_carta
	c.set_surface_override_material(0, frente if frente else _papel)
	c.set_surface_override_material(1, _verso)
	return c


## O nome do jogo numa placa de madeira pendurada, com lâmpadas em volta.
func _pendurar_letreiro(tamanho: float, onde: Vector3) -> void:
	for f in _letreiro.get_children():
		f.queue_free()
	_letreiro.position = onde
	var meia := Vector2(3.36, 1.16) * tamanho
	var borda := []
	for i in 72:
		var a := TAU * i / 72
		var c := Vector2(cos(a), sin(a))
		# Retângulo de cantos bem macios, com o topo mais arqueado.
		var p := Vector2(signf(c.x) * pow(absf(c.x), 0.52), signf(c.y) * pow(absf(c.y), 0.52)) * meia
		p.y += (1.0 - pow(p.x / meia.x, 2.0)) * tamanho * (0.22 if p.y > 0 else -0.08)
		borda.append(p)
	for camada in 2:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var folga := 1.0 if camada == 0 else 0.955
		for i in borda.size():
			for p in [Vector2.ZERO, borda[(i + 1) % borda.size()], borda[i]]:
				s.set_normal(Vector3.BACK)
				s.add_vertex(Vector3(p.x * folga, p.y * folga, 0))
		_peca(s.commit(), _barro("d39a3a" if camada == 0 else "6e1f2b"), Vector3(0, 0, camada * 0.012), _letreiro)
	for lado in [-1, 1]:
		var corda := CylinderMesh.new()
		corda.top_radius = 0.012
		corda.bottom_radius = 0.012
		corda.height = 3.0
		_peca(corda, _barro("c9a878"), Vector3(lado * meia.x * 0.62, meia.y + 1.55, -0.02), _letreiro)
	var linhas := ["Velório", "de Domingo"]
	for i in linhas.size():
		var t := TextMesh.new()
		t.text = linhas[i]
		t.font = fonte_letreiro
		t.font_size = 96
		t.pixel_size = tamanho / 96.0
		t.depth = 0.02
		t.curve_step = 1.5
		_peca(t, _barro("fff3da"), Vector3(0, (0.48 - i * 0.90) * tamanho, 0.03), _letreiro)
	for p in _letreiro.get_children():
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if p.material_override:
			# A placa está longe do facho, mas tem luz própria.
			p.material_override.set_shader_parameter("aceso", 0.62)
	var luzes := []
	for i in range(0, 72, 2):
		luzes.append(Vector3(borda[i].x * 0.978, borda[i].y * 0.978, 0.05))
	_acender(luzes, 0.30 * tamanho, _letreiro)


# --- Câmera ---------------------------------------------------------------

func ajustar(retrato: bool) -> void:
	_retrato = retrato
	_raio = Vector2(0.92, 1.02) if retrato else Vector2(1.35, 0.92)
	_tampo.mesh = _oval([[0.0, 0.0, TAMPO], [0.5, 0.0, TAMPO], [1.0, -0.05, TAMPO]], true)
	# Aro arredondado, um friso embaixo e a saia recuada.
	_aro.mesh = _oval([[1.0, -0.062, TAMPO - 0.01], [1.0, -0.058, TAMPO + 0.012], [1.0, -0.045, TAMPO + 0.020], [1.0, 0.0, TAMPO + 0.022], [1.0, 0.028, TAMPO + 0.014], [1.0, 0.040, TAMPO - 0.006], [1.0, 0.030, TAMPO - 0.028], [1.0, 0.004, TAMPO - 0.038], [1.0, 0.010, TAMPO - 0.052], [1.0, -0.004, TAMPO - 0.066], [1.0, -0.03, TAMPO - 0.07], [1.0, -0.045, TAMPO - 0.13], [0.3, 0.0, TAMPO - 0.13]], false)
	_tampo.material_override.set_shader_parameter("mesa", _raio)
	_palco.set_shader_parameter("mesa", _raio)
	_pendurar_letreiro(0.50 if retrato else 0.58, Vector3(0, 2.5, -2.3))
	camera.keep_aspect = Camera3D.KEEP_WIDTH if retrato else Camera3D.KEEP_HEIGHT
	if retrato:
		_vistas = {
			"inicio": [Vector3(0, 1.75, 4.1), Vector3(0, 1.1, 0), 38.0, Vector2(0, -0.62)],
			"sala": [Vector3(0, 2.5, 3.6), Vector3(0, 0.8, 0), 46.0, Vector2(0, -0.86)],
			"jogo": [Vector3(0, 2.75, 3.1), Vector3(0, 0.8, 0), 41.0, Vector2(0, -0.17)],
			"editor": [Vector3(0, 2.3, 0.5), Vector3(0, 0.74, 0.1), 38.0, Vector2.ZERO],
		}
	else:
		_vistas = {
			"inicio": [Vector3(0.0, 1.85, 5.2), Vector3(0, 1.22, 0), 37.0, Vector2(0.98, 0)],
			"sala": [Vector3(0, 3.0, 7.0), Vector3(0, 0.95, 0), 45.0, Vector2(0.05, 0.12)],
			"jogo": [Vector3(0, 2.95, 4.15), Vector3(0, 0.8, 0), 40.0, Vector2(-0.82, -0.44)],
			"editor": [Vector3(0, 2.1, 0.35), Vector3(0, 0.74, 0.0), 40.0, Vector2.ZERO],
		}
	_letreiro.visible = _vista == "inicio" or _vista == "sala" and not _retrato
	for id in _pessoas:
		var p: Dictionary = _pessoas[id]
		p.no.transform = _assento(p.angulo)
	_funeral.position = Vector3(0, 0, -2.0) if not retrato else Vector3(0, 0, -2.05)
	_funeral.scale = Vector3.ONE * (1.0 if not retrato else 0.82)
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
	for id in _pessoas:
		_pessoas[id].no.visible = _objetos.visible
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
	# Quem ganha puxa o olhar: a câmera chega perto e o resto do circo escurece.
	_holofote = move_toward(_holofote, 1.0 if _vencedor != null and _pessoas.has(_vencedor) else 0.0, delta / 0.7)
	var foco := smoothstep(0.0, 1.0, _holofote)
	camera.look_at_from_position(v[0].lerp(_foco, 0.08 * foco) + balanco, v[1].lerp(_foco, 0.17 * foco))
	camera.fov = v[2]
	_sol.light_energy = lerpf(0.86, 0.48, foco)
	_facho.visible = foco > 0.01
	_facho.material_override.set_shader_parameter("forca", foco)
	camera.h_offset = v[3].x
	# No celular com a mesa cheia, a cena desce para as plaquinhas caberem.
	var cheia := _retrato and _vista == "jogo" and _pessoas.size() > 6
	_descida = lerpf(_descida, 0.19 if cheia else 0.0, 1.0 - exp(-3.0 * delta))
	camera.v_offset = v[3].y + _descida
	_objetos.get_node("Vela/Fogo").scale = Vector3(1.0, 1.0 + 0.12 * sin(_tempo * 9.0) + 0.08 * sin(_tempo * 13.7), 1.0)
	_festa = maxf(0.0, _festa - delta / 3.0)
	_gente.set_shader_parameter("festa", smoothstep(0.0, 0.5, _festa))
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


func _nova_pessoa(id: Variant, angulo: float, figura: int) -> Dictionary:
	var no := Node3D.new()
	no.transform = _assento(angulo)
	no.visible = _objetos.visible
	add_child(no)
	# Todos saem do mesmo molde, com alturas e larguras um pouco diferentes.
	var h := hash(str(id) + "boneco")
	var medida := Vector3(0.93 + 0.17 * ((h % 100) / 100.0), 0.95 + 0.09 * ((h / 100 % 100) / 100.0), 1.0)
	var molde := Node3D.new()
	medida *= Figuras.TODAS[figura].get("porte", Vector3.ONE) as Vector3
	molde.scale = medida
	no.add_child(molde)
	var boneco := Figuras.montar(figura, molde, float(h % 63))
	_peca(_torno([[0.0, 0.0], [0.15, 0.0], [0.15, 0.03], [0.12, 0.05], [0.13, 0.40], [0.18, 0.42], [0.18, 0.46], [0.0, 0.46]]), _material(MADEIRA), Vector3.ZERO, no)
	var mao := Node3D.new()
	mao.position = Vector3(0, 1.02, -0.395)
	mao.rotation.x = -0.28
	molde.add_child(mao)
	var p := {"no": no, "corpo": boneco.corpo, "tronco": boneco.tronco, "cabeca": boneco.cabeca, "mao": mao, "cartas": -1, "angulo": angulo, "jogadas": [], "olhar": Vector2.ZERO, "materiais": boneco.materiais, "figura": figura}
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


## figuras: id -> número do boneco. Quem troca de boneco levanta e senta outro no lugar.
func _sentar(lista: Array, figuras: Dictionary) -> void:
	for id in _pessoas.keys():
		if not lista.has(id) or _pessoas[id].figura != figuras[id]:
			for c in _pessoas[id].jogadas:
				c.queue_free()
			_pessoas[id].no.queue_free()
			_pessoas.erase(id)
	for i in lista.size():
		var a := deg_to_rad(lerpf(48.0, 312.0, (i + 0.5) / lista.size()))
		if not _pessoas.has(lista[i]):
			_pessoas[lista[i]] = _nova_pessoa(lista[i], a, figuras[lista[i]])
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
	_sentar(["a", "b", "c", "d", "e"], {"a": 6, "b": 0, "c": 2, "d": 9, "e": 8})
	for id in _pessoas:
		_pessoas[id].olhar = Vector2.ZERO
		_dar_cartas(_pessoas[id], MAO)


func mostrar(e: Dictionary) -> void:
	var ids: Array = e.jogadores.map(func(j: Dictionary) -> int: return int(j.id))
	var eu := ids.find(int(e.eu))
	var figuras := {}
	for j in e.jogadores:
		figuras[int(j.id)] = int(j.figura)
	# Na sala a pessoa se vê, para escolher o boneco. Na partida, ela é a câmera.
	_sentar(ids.slice(eu + 1) + ids.slice(0, eu) if e.fase != "lobby" else ids, figuras)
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
		_virar_pergunta({"texto": e.pergunta, "nivel": int(e.nivelPergunta)})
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
		for m: ShaderMaterial in p.materiais:
			m.set_shader_parameter("apagado", 0.0 if j.online else 1.0)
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
	_premiar(null)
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


func _virar_pergunta(dados: Dictionary) -> void:
	_por_face(0, dados, true)
	_pergunta = _nova_carta(_frente(0))
	_pergunta.get_surface_override_material(0).set_shader_parameter("nivel", dados.nivel)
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
				var nivel := int(jogadas[i].cartas[k].get("nivel", 0))
				c.get_surface_override_material(0).set_shader_parameter("nivel", nivel)
				c.set_meta("vaga", vaga - 1)
				c.set_meta("nivel", nivel)
				if nivel == 3:
					_anunciar(c, 0.95 + i * 0.12)
				grupo.append(c)
			_reveladas.append(grupo)
	var ha_vencedora := jogadas.any(func(g: Dictionary) -> bool: return g.get("venceu", false))
	for i in mini(jogadas.size(), _reveladas.size()):
		var venceu: bool = jogadas[i].get("venceu", false)
		for k in _reveladas[i].size():
			var c: Node3D = _reveladas[i][k]
			var m: ShaderMaterial = c.get_surface_override_material(0)
			# A carta que acabou de mudar de nível troca de cara ali mesmo.
			var nivel := int(jogadas[i].cartas[k].get("nivel", 0))
			if nivel != c.get_meta("nivel") and c.get_meta("vaga") < 30:
				c.set_meta("nivel", nivel)
				m.set_shader_parameter("nivel", nivel)
				_por_face(c.get_meta("vaga"), jogadas[i].cartas[k], false)
			m.set_shader_parameter("brilho", 0.28 if venceu else 0.0)
			m.set_shader_parameter("apagado", 1.0 if ha_vencedora and not venceu else 0.0)


## A lendária acende quando pousa na mesa.
func _anunciar(c: Node3D, espera: float) -> void:
	var m: ShaderMaterial = c.get_surface_override_material(0)
	var acender := func(f: float) -> void: m.set_shader_parameter("clarao", f)
	var t := c.create_tween()
	t.tween_interval(espera)
	t.tween_method(acender, 0.0, 1.0, 0.15)
	t.tween_method(acender, 1.0, 0.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	_premiar(vencedores[0] if not vencedores.is_empty() else null)
	_festa = 1.0 if e.fase == "resultado" else 2.5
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


## Levanta os braços de quem ganhou e acende o holofote. Com null, todos voltam ao normal.
func _premiar(id: Variant) -> void:
	if _vencedor != null and _pessoas.has(_vencedor):
		var p: Dictionary = _pessoas[_vencedor]
		Figuras.festejar(p.tronco, false)
		p.mao.visible = true
		for m: ShaderMaterial in p.materiais:
			m.set_shader_parameter("aceso", 0.0)
	_vencedor = id
	if id == null or not _pessoas.has(id):
		return
	var p: Dictionary = _pessoas[id]
	Figuras.festejar(p.tronco, true)
	p.mao.visible = false
	for m: ShaderMaterial in p.materiais:
		m.set_shader_parameter("aceso", 0.30)
	_foco = _borda(p.angulo, 0.2) + Vector3(0, 1.1, 0)
	_facho.position = _borda(p.angulo, 0.2)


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
