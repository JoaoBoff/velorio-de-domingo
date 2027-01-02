class_name Mesa
extends Node3D
## O picadeiro em 3D: a plateia, a mesa, os bonecos com as cartas na mão e as cartas jogadas.
## Só mostra o estado; quem decide qualquer coisa é o main.gd e o servidor.

## Quem assiste, na ordem do servidor: veja arte/mamulengo/modelos/jogo/plateia.py.
const POVO := [preload("res://bonecos/povo_lenco.glb"), preload("res://bonecos/povo_palha.glb"), preload("res://bonecos/povo_careca.glb"), preload("res://bonecos/povo_coque.glb"),
	preload("res://bonecos/povo_bone.glb"), preload("res://bonecos/povo_cheia.glb"), preload("res://bonecos/povo_boina.glb"), preload("res://bonecos/povo_palhaco.glb")]
const GENTE := preload("res://sombreadores/gente.gdshader")
## O que enche cada cenário em volta da plateia (arte/.../entorno.py): uma peça em cada ponta e os painéis da parede.
const ENTORNO := [["pipoca", "canhao", "mural_circo"], ["vitrola", "geladeira", "mural_boteco"], ["confessionario", "orgao", "mural_capela"]]
const BARRO := preload("res://sombreadores/barro.gdshader")
const PAREDE := preload("res://sombreadores/parede.gdshader")
const PALCO := preload("res://sombreadores/palco.gdshader")
const MADEIRA := preload("res://sombreadores/madeira.gdshader")
const PLATEIA := preload("res://sombreadores/plateia.gdshader")
const LAMPADA := preload("res://sombreadores/lampada.gdshader")
const CARTA := preload("res://sombreadores/carta.gdshader")
const FACHO := preload("res://sombreadores/facho.gdshader")

## Altura da toalha no modelo da mesa do pacote, já na escala do jogo.
const SINO := preload("res://bonecos/sino.glb")
const TAM_SINO := 1.3
const TAMPO := (Boneco.ASSENTO + 0.1296) * Boneco.ESCALA
const CARTA_L := 0.15
const CARTA_A := 0.21
const MAO := 7
const DEITADA := Vector3(-PI / 2, 0, 0)
const VIRADA := Vector3(PI / 2, 0, 0)
## Tamanho de cada carta desenhada para virar textura.
const FACE := Vector2(200, 280)
## A imagem do pacote passa do corpo da carta 10% para cada lado.
const PASSA := Carta.IMAGEM / Carta.CORPO.size

## Altura e lado de cada degrau do modelo, já na escala do jogo.
const DEGRAUS := [Vector3(0, 0.6525, 0), Vector3(-0.927, 0.441, 0), Vector3(0.927, 0.279, 0)]

## O que muda de um cenário para o outro. A arquibancada, a mesa e o caixão são os mesmos.
## A ordem é a do piso e da parede nos sombreadores.
const CENARIOS := ["circo", "boteco", "capela"]
const PECAS := ["tenda", "bar", "altar"]
## Os degraus da plateia: veludo no circo, madeira pintada de verde no boteco e bancos de igreja na capela.
const DEGRAUS_DA_PLATEIA := [Color("6b2438"), Color("24513a"), Color("6a3f22")]
## A cerca em volta do palco: 24 módulos iguais, feitos em cenario.py.
const MODULOS := 24
const RAIO_CERCA := 2.95
const FUNDO_CERCA := -0.30
const CORTES := ["", "passando", "jogando"]
const LONA := {"cor": Color("8f2430"), "cor_listra": Color("e6d2a8"), "listras": 26.0}
const LETREIRO := preload("res://bonecos/letreiro.glb")

## Cria o Control de uma carta (dados, é_pergunta) para ela aparecer escrita na mesa.
var fazer_face := Callable()
var fonte_letreiro: Font
## Enquadramentos: [posição, alvo, abertura, deslocamento].
var _vistas := {}
var _sino: Node3D
var _vista := ""
var _retrato := false
## Até onde vai a toalha.
var _raio := Vector2.ONE * 1.169 * Boneco.ESCALA

var camera: Camera3D
var _de := []
var _para := []
var _passo := 1.0
var _descida := 0.0
## Quanto falta para a tela de palco trocar de câmera, e de que lado da plateia foi a última vez.
var _corte := 9.0
var _lado := 0
var _palco: ShaderMaterial
var _gente: Array[ShaderMaterial] = []
var _festa := 0.0
var _funeral: Node3D
## Holofote de quem ganhou: 0 apagado, 1 aceso.
var _facho: MeshInstance3D
var _canhao: SpotLight3D
var _holofote := 0.0
var _foco := Vector3.ZERO
var _vencedor: Variant = null
var _sol: DirectionalLight3D
var _plateia: Array[MultiMesh] = []
var _moldes: Array[Mesh] = []
## A gente que senta onde fica a câmera. Só aparece quando o palco é visto de dentro da arquibancada.
var _gente_da_frente: Node3D
var _petalas: CPUParticles3D
var arquibancada: Arquibancada
var _letreiro: Node3D
var _malha_carta: ArrayMesh
var _verso: ShaderMaterial
var _verso_pergunta: ShaderMaterial
var _papel: ShaderMaterial
var _atlas: SubViewport
var _tempo := 0.0

## id do jogador -> {no: Boneco, angulo, jogadas, olhar, encara, fora}
var _falam := {}
var _pessoas := {}
var _minhas_jogadas: Array[Node3D] = []
var _reveladas: Array = []
var _pergunta: Node3D
var _monte: Node3D
var _monte_perguntas: Node3D
## Tudo que fica em cima da mesa. Some no editor, que usa só o feltro de fundo.
var _objetos: Node3D
var _rodada := -1
var _texto_pergunta := ""
var _mostrou := ""
var _fase := ""
var roleta: RodaDaSorte
var _cenario := -1
var _lona: MeshInstance3D
var _degraus: ShaderMaterial
var _terreiro: ShaderMaterial
var _coroas: Node3D
## Enfeites pendurados e a peça do fundo de cada cenário, feitos na primeira vez que aparecem.
var _enfeites := [null, null, null]
var _pecas := [null, null, null]
var _chaos := [null, null, null]
var _cercas := [null, null, null]
var _entornos := [null, null, null]
var _rodando := false
## Os três primeiros estão no pódio, no lugar da mesa.
var _no_podio := false
var _ordem_do_podio := []
var _podio: Node3D
var _mesa: Node3D
## Quem ainda não jogou, e o tempo que a mesa tem para perder a paciência (em ms, no relógio do aparelho).
var _lentos := []
var _prazo := 0
var _duracao := 1
var _proxima_pancada := 0.0
var _proxima_graca := 0.0


func _ready() -> void:
	_malha_carta = _fazer_carta()
	_verso = _material(CARTA, {"arte": Carta.VERSOS.resposta})
	_verso_pergunta = _material(CARTA, {"arte": Carta.VERSOS.pergunta})
	_papel = _material(CARTA, {"arte": Carta.ARTES.comum})
	_atlas = SubViewport.new()
	_atlas.size = Vector2i(FACE * PASSA) * Vector2i(6, 5)
	_atlas.disable_3d = true
	_atlas.transparent_bg = true
	_atlas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_atlas)
	_sol = Teatro.montar(self)
	_montar_circo()
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 30.0
	add_child(camera)
	eu = PrimeiraPessoa.new()
	eu.mesa = self
	add_child(eu)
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


## Menos detalhe para aparelho lento: some a sombra e metade da plateia.
func aliviar() -> void:
	_sol.shadow_enabled = false
	for mm in _plateia:
		mm.visible_instance_count = mm.instance_count / 2


func _montar_circo() -> void:
	# Tablado, com a mureta pintada em volta.
	_palco = _material(PALCO)
	var tablado := CylinderMesh.new()
	tablado.top_radius = 2.88
	tablado.bottom_radius = 2.88
	tablado.height = 0.3
	tablado.radial_segments = 96
	_peca(tablado, _palco, Vector3(0, -0.15, 0))
	_terreiro = _material(PLATEIA)
	_fora(_torno([[2.8, -0.3], [9.5, -0.3]], 48), {}).material_override = _terreiro
	# Lona: parede e teto listrados.
	_lona = _fora(_torno([[9.2, -0.3], [9.0, 2.7], [8.8, 3.1], [5.2, 4.6], [2.2, 6.3], [0.3, 8.0]], 96), LONA)
	_arquibancada()

	_letreiro = Node3D.new()
	_letreiro.position = Vector3(0, 2.2, -2.64)
	add_child(_letreiro)

	# Boneco, banco e mesa dividem a mesma altura, como pede o pacote.
	_mesa = preload("res://bonecos/mesa.glb").instantiate()
	_mesa.scale = Vector3.ONE * Boneco.ESCALA
	_mesa.position.y = Boneco.ASSENTO * Boneco.ESCALA
	add_child(_mesa)

	_velorio()
	por_cenario("circo")

	_facho = _peca(_torno([[0.05, 4.2], [0.62, 0.0]], 40), _material(FACHO))
	_facho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_facho.visible = false
	_canhao = SpotLight3D.new()
	_canhao.light_color = Color("fff0dc")
	_canhao.light_energy = 0.0
	_canhao.spot_range = 7.0
	_canhao.spot_angle = 15.0
	_canhao.spot_angle_attenuation = 0.6
	add_child(_canhao)

	_objetos = Node3D.new()
	add_child(_objetos)
	_monte = _empilhar(_verso)
	_monte_perguntas = _empilhar(_verso_pergunta)
	_vela()
	_sino = SINO.instantiate()
	_sino.scale = Vector3.ONE * TAM_SINO
	_sino.visible = false
	_objetos.add_child(_sino)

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


## O motivo da festa: caixão fechado em cavaletes, velas altas e coroas de flores com faixa.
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
	_peca(_prisma(planta, 0.83, 0.90, 0.99), madeira, Vector3.ZERO, caixao)
	_peca(_prisma(planta, 0.90, 0.94, 0.80), madeira, Vector3.ZERO, caixao)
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
	_flores(caixao, Vector3(0, 0.95, -0.12), 0.0, 0.24, 30, [Color("fbfaf6"), Color("ffc233")], Basis.IDENTITY, 1.2)
	_coroas = Node3D.new()
	_funeral.add_child(_coroas)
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
	_coroas.add_child(c)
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
func _fora(malha: Mesh, valores: Dictionary, pai: Node = self) -> MeshInstance3D:
	var p := _peca(malha, _material(PLATEIA, valores), Vector3.ZERO, pai)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Degraus em arco e gente sentada neles. São só vultos, de quatro moldes.
func _arquibancada() -> void:
	const ARCO := deg_to_rad(236.0)
	_degraus = _material(PLATEIA)
	var moldes: Array[Mesh] = []
	for cena: PackedScene in POVO:
		var modelo := cena.instantiate()
		var malha: Mesh = modelo.find_children("*", "MeshInstance3D", true, false)[0].mesh
		modelo.free()
		moldes.append(malha)
		_gente.append(_material(GENTE, {"pintura": malha.surface_get_material(0).albedo_texture}))
	_moldes = moldes
	var melhores := _encher(self, ARCO, -PI / 2, 6, 7)
	arquibancada = Arquibancada.new()
	arquibancada.fonte = fonte_letreiro
	add_child(arquibancada)
	arquibancada.montar(moldes, _gente, melhores)


## Senta gente de enfeite num pedaço da arquibancada. Devolve os lugares, com a nota de cada um.
func _encher(onde_por: Node3D, arco: float, meio: float, filas: int, semente: int) -> Array:
	var lugares := _moldes.map(func(_m: Mesh) -> Array: return [])
	var melhores := []
	var sorte := RandomNumberGenerator.new()
	sorte.seed = semente
	var antes := -1
	for f in filas:
		var r := 3.65 + f * 0.62
		var y := -0.02 + f * 0.30
		var degrau := _fora(_torno([[r - 0.30, y - 0.34], [r - 0.30, y - 0.01], [r - 0.28, y], [r + 0.34, y]], 64, arco), {}, onde_por)
		degrau.material_override = _degraus
		degrau.rotation.y = -PI / 2 - meio
		var n := int(r * arco / 0.58)
		for i in n:
			if sorte.randf() < 0.05:
				continue
			var a := meio + arco * ((i + 0.5 + sorte.randf_range(-0.10, 0.10) + 0.5 * (f % 2)) / (n + 0.5) - 0.5)
			var onde := Vector3(cos(a) * r, y + 0.015, sin(a) * r)
			var base := Basis.looking_at(Vector3(-onde.x, 0, -onde.z), Vector3.UP, true).rotated(Vector3.UP, sorte.randf_range(-0.16, 0.16))
			# Dois iguais nunca sentam lado a lado, e o palhaço é raro.
			var molde := sorte.randi() % 8
			while molde == antes or molde == 7 and sorte.randf() < 0.75:
				molde = sorte.randi() % 8
			antes = molde
			lugares[molde].append(Transform3D(base.scaled(Vector3.ONE * sorte.randf_range(0.94, 1.06)), onde))
			# Nota baixa é lugar bom: perto do meio e numa fila que as cabeças da mesa não tapam.
			melhores.append({"molde": molde, "i": lugares[molde].size() - 1, "t": lugares[molde][-1], "nota": absf(a - meio) + [0.6, 0.0, 0.0, 0.2, 0.5, 0.8][f]})
	var malhas: Array[MultiMesh] = []
	for v in _moldes.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		# Sem cor por pessoa, o renderizador de compatibilidade zera também a cor dos vértices.
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _moldes[v]
		mm.instance_count = lugares[v].size()
		for i in lugares[v].size():
			mm.set_instance_transform(i, lugares[v][i])
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(sorte.randf(), sorte.randf(), sorte.randf(), 0))
		malhas.append(mm)
		_plateia.append(mm)
		_multidao(mm, _gente[v], onde_por)
	for l in melhores:
		l.malha = malhas[l.molde]
	return melhores


func _multidao(mm: MultiMesh, material: Material, pai: Node = self) -> void:
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(m)


## Varais que descem do mastro até a parede, com lâmpadas e, no boteco, bandeirinhas.
func _lampadas(bandeirinhas := false) -> Node3D:
	var tudo := Node3D.new()
	add_child(tudo)
	var pontos := []
	var panos := [[], [], [], []]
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
			if i % (4 if bandeirinhas else 2) == 1:
				pontos.append(p - Vector3(0, 0.05, 0))
			elif bandeirinhas:
				# Duas bandeirinhas por trecho, de frente para o meio da sala.
				for k in 2:
					var q := p - Vector3(0, 0.01, 0) + (baixo - alto).normalized() * (k * 0.15 - 0.07)
					panos[(i + k + v) % 4].append(Transform3D(Basis(Vector3.UP, -a + sin(i * 3.0 + k) * 0.25), q))
		_fora(fio.commit(), {"cor": Color("231425")}, tudo)
	_acender(pontos, 0.42, tudo)
	if bandeirinhas:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var q := [Vector3(-0.07, 0, 0), Vector3(0.07, 0, 0), Vector3(0.07, -0.19, 0), Vector3(0, -0.13, 0), Vector3(-0.07, -0.19, 0)]
		for k in [0, 1, 3, 1, 2, 3, 0, 3, 4]:
			s.set_normal(Vector3.BACK)
			s.add_vertex(q[k])
		var malha := s.commit()
		for c in 4:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = malha
			mm.instance_count = panos[c].size()
			for i in panos[c].size():
				mm.set_instance_transform(i, panos[c][i])
			_multidao(mm, _material(PLATEIA, {"cor": Color(["c1362c", "efb62c", "f3ead6", "2d8ca8"][c])}), tudo)
	return tudo


## Lustres da capela: aros de madeira dourada com velas, pendurados do teto.
func _lustres() -> Node3D:
	var tudo := Node3D.new()
	add_child(tudo)
	var pontos := []
	for l in [[Vector3(-2.9, 3.35, -1.9), 0.62], [Vector3(2.9, 3.35, -1.9), 0.62], [Vector3(-5.0, 3.5, 0.9), 0.7], [Vector3(5.0, 3.5, 0.9), 0.7], [Vector3(0, 4.1, -4.6), 0.8]]:
		var aro := TorusMesh.new()
		aro.inner_radius = l[1] - 0.035
		aro.outer_radius = l[1] + 0.035
		aro.rings = 40
		aro.ring_segments = 10
		_fora(aro, {"cor": Color("e0ac3c")}, tudo).position = l[0]
		var fio := SurfaceTool.new()
		fio.begin(Mesh.PRIMITIVE_LINES)
		for k in 3:
			var a := k * TAU / 3
			fio.add_vertex(l[0] + Vector3(cos(a), 0, sin(a)) * l[1])
			fio.add_vertex(l[0] + Vector3(0, 0.9, 0))
		fio.add_vertex(l[0] + Vector3(0, 0.9, 0))
		fio.add_vertex(l[0] + Vector3(0, 4.0, 0))
		_fora(fio.commit(), {"cor": Color("231425")}, tudo)
		for k in 8:
			var a := k * TAU / 8 + 0.2
			var p: Vector3 = l[0] + Vector3(cos(a), 0, sin(a)) * l[1]
			_fora(_torno([[0.028, 0.0], [0.026, 0.15], [0.0, 0.16]], 8), {"cor": Color("f3ead6")}, tudo).position = p
			pontos.append(p + Vector3(0, 0.20, 0))
	_acender(pontos, 0.34, tudo)
	return tudo


## Troca o lugar da festa: circo, boteco ou capela.
func por_cenario(nome: String) -> void:
	var qual := maxi(0, CENARIOS.find(nome))
	if qual == _cenario:
		return
	_cenario = qual
	_palco.set_shader_parameter("piso", qual)
	_degraus.set_shader_parameter("cor", DEGRAUS_DA_PLATEIA[qual])
	_terreiro.set_shader_parameter("cor", DEGRAUS_DA_PLATEIA[qual].darkened(0.3))
	_lona.material_override = _material(PLATEIA, LONA) if qual == 0 else _material(PAREDE, {"tipo": qual})
	_coroas.visible = qual != 1
	if not _pecas[qual]:
		_enfeites[qual] = [_lampadas, _lampadas.bind(true), _lustres][qual].call()
		_pecas[qual] = Node3D.new()
		_pecas[qual].scale = Vector3.ONE * Boneco.ESCALA
		_pecas[qual].position = Vector3(0, 0, -0.38)
		_funeral.add_child(_pecas[qual])
		_trazer(_pecas[qual], PECAS[qual])
		_chaos[qual] = Node3D.new()
		_chaos[qual].scale = Vector3.ONE * Boneco.ESCALA
		add_child(_chaos[qual])
		_trazer(_chaos[qual], "chao_" + CENARIOS[qual])
		if qual == 2:
			_acender(_chamas(), 0.5, _chaos[qual])
		_cercas[qual] = MultiMeshInstance3D.new()
		add_child(_cercas[qual])
		_cercar(_cercas[qual], "cerca_" + CENARIOS[qual])
		_entornos[qual] = Node3D.new()
		add_child(_entornos[qual])
		_rodear(_entornos[qual], ENTORNO[qual])
	for i in 3:
		for x in [_enfeites[i], _pecas[i], _chaos[i], _cercas[i], _entornos[i]]:
			if x:
				x.visible = i == qual


## Onde queimam as velas dos tocheiros da capela. As contas são as de chao_capela, em cenario.py.
func _chamas() -> Array:
	var pontos := []
	for s in [-1, 1]:
		for k in 3:
			var a: float = TAU * k / 3 + 0.5 * s
			pontos.append(Vector3(s * 3.95 + cos(a) * 0.17, 1.93 + 0.16 * posmod(k + s, 3), 3.30 - sin(a) * 0.17) * 0.36)
	return pontos


func _trazer(onde: Node3D, peca: String) -> void:
	var cena: PackedScene = await Figuras.peca(peca, self)
	if cena:
		onde.add_child(cena.instantiate())


## As duas peças das pontas da arquibancada, viradas para o palco, e os painéis da parede.
func _rodear(onde: Node3D, pecas: Array) -> void:
	for i in 3:
		var p := Node3D.new()
		p.scale = Vector3.ONE * Boneco.ESCALA
		onde.add_child(p)
		if i < 2:
			p.position = Vector3([-3.75, 3.75][i], FUNDO_CERCA, 2.75)
			p.rotation.y = [0.95, -0.95][i]
		else:
			p.position.y = 2.95
		_trazer(p, pecas[i])


## Repete o módulo da cerca em volta do palco.
func _cercar(onde: MultiMeshInstance3D, peca: String) -> void:
	var cena: PackedScene = await Figuras.peca(peca, self)
	if not cena:
		return
	var modelo := cena.instantiate()
	var malha: MeshInstance3D = modelo.find_children("*", "MeshInstance3D", true, false)[0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malha.mesh
	mm.instance_count = MODULOS
	for i in MODULOS:
		var giro := Basis(Vector3.UP, TAU * i / MODULOS)
		mm.set_instance_transform(i, Transform3D(giro.scaled(Vector3.ONE * Boneco.ESCALA), giro * Vector3(0, 0, RAIO_CERCA) + Vector3(0, FUNDO_CERCA, 0)))
	onde.multimesh = mm
	onde.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	modelo.free()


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


## Um monte de cartas viradas para baixo.
func _empilhar(verso: Material) -> Node3D:
	var monte := Node3D.new()
	monte.scale = Vector3.ONE * 1.6
	_objetos.add_child(monte)
	for i in 15:
		var c := _nova_carta(null, verso)
		monte.add_child(c)
		c.position.y = i * 0.0032
		c.rotation = VIRADA + Vector3(0, sin(i * 7.0) * 0.05, 0)
	return monte


## Dois retângulos do tamanho da imagem: a silhueta da carta vem da transparência dela.
func _fazer_carta() -> ArrayMesh:
	var m := ArrayMesh.new()
	var meia := Vector2(CARTA_L, CARTA_A) * PASSA / 2
	for lado in [1, -1]:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for uv in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			s.set_uv(uv)
			s.set_normal(Vector3(0, 0, lado))
			s.add_vertex(Vector3((uv.x * 2.0 - 1.0) * meia.x * lado, (1.0 - uv.y * 2.0) * meia.y, 0.0012 * lado))
		s.commit(m)
	return m


## Carta em pé, com a frente para +Z.
func _nova_carta(frente: Material = null, verso: Material = null) -> MeshInstance3D:
	var c := MeshInstance3D.new()
	c.mesh = _malha_carta
	c.set_surface_override_material(0, frente if frente else _papel)
	c.set_surface_override_material(1, verso if verso else _verso)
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
	var placa := LETREIRO.instantiate()
	placa.scale = Vector3.ONE * tamanho / 0.58 * Boneco.ESCALA
	placa.position.z = -0.08
	_letreiro.add_child(placa)
	for lado in [-1, 1]:
		var corda := CylinderMesh.new()
		corda.top_radius = 0.012
		corda.bottom_radius = 0.012
		corda.height = 3.0
		_peca(corda, _barro("c9a878"), Vector3(lado * meia.x * 0.62, meia.y + 1.55, -0.02), _letreiro)
	var luzes := []
	for i in range(0, 72, 2):
		luzes.append(Vector3(borda[i].x * 0.978, borda[i].y * 0.955, 0.05))
	_acender(luzes, 0.30 * tamanho, _letreiro)
	# As lâmpadas clareiam a própria placa, que está longe do facho.
	var brilho := OmniLight3D.new()
	brilho.light_color = Color("ffe2b8")
	brilho.light_energy = 1.3
	brilho.light_specular = 0.2
	brilho.omni_range = 3.0
	brilho.position = Vector3(0, 0.1, 1.4)
	_letreiro.add_child(brilho)


# --- Câmera ---------------------------------------------------------------

func ajustar(retrato: bool) -> void:
	_retrato = retrato
	_palco.set_shader_parameter("mesa", _raio)
	_pendurar_letreiro(0.50 if retrato else 0.58, Vector3(0, 2.45 if retrato else 2.56, -2.5))
	camera.keep_aspect = Camera3D.KEEP_WIDTH if retrato else Camera3D.KEEP_HEIGHT
	if retrato:
		_vistas = {
			"inicio": [Vector3(0, 1.75, 6.2), Vector3(0, 0.95, 0), 32.0, Vector2(0, -0.72)],
			"sala": [Vector3(0, 2.9, 6.0), Vector3(0, 0.6, 0), 38.0, Vector2(0, -1.05)],
			"jogo": [Vector3(0, 3.3, 4.7), Vector3(0, 0.6, 0), 36.0, Vector2(0, -0.20)],
			"telao": [Vector3(0, 3.3, 4.7), Vector3(0, 0.6, 0), 36.0, Vector2(0, -0.20)],
			"publico_0": [Vector3(-6.3, 3.2, -1.2), Vector3(0.2, 0.7, 0.1), 34.0, Vector2.ZERO],
			"publico_1": [Vector3(6.2, 3.3, -2.3), Vector3(-0.2, 0.7, 0.2), 34.0, Vector2.ZERO],
			"editor": [Vector3(0, 2.3, 0.5), Vector3(0, 0.55, 0.1), 38.0, Vector2.ZERO],
			"roleta": [Vector3(0, 2.5, 3.1), Vector3(0, 2.75, -1.5), 32.0, Vector2(0, -0.25)],
			"podio": [Vector3(0, 1.9, 7.4), Vector3(0, 0.95, -0.4), 27.0, Vector2(0, -0.55)],
		}
	else:
		_vistas = {
			"inicio": [Vector3(0.0, 1.9, 6.9), Vector3(0, 1.22, 0), 33.0, Vector2(1.15, 0)],
			"sala": [Vector3(0, 3.0, 8.4), Vector3(0, 0.95, 0), 36.0, Vector2(0.32, 0.12)],
			"jogo": [Vector3(0, 3.1, 5.9), Vector3(0, 0.6, 0), 33.0, Vector2(-0.80, -0.40)],
			# Com o QR code no canto e todo mundo sentado, a câmera recua.
			"telao": [Vector3(0, 3.5, 7.0), Vector3(0, 0.6, 0), 33.0, Vector2(0.06, -0.52)],
			# De dentro da arquibancada, por cima das cabeças: é assim que a plateia vê o palco.
			"publico_0": [Vector3(-6.3, 2.95, -1.2), Vector3(0.6, 0.62, 0.15), 40.0, Vector2(0.0, -0.10)],
			"publico_1": [Vector3(6.2, 3.1, -2.3), Vector3(-0.8, 0.72, 0.4), 42.0, Vector2(0.0, -0.10)],
			"editor": [Vector3(0, 2.1, 0.35), Vector3(0, 0.55, 0.0), 40.0, Vector2.ZERO],
			"roleta": [Vector3(0, 2.4, 3.9), Vector3(0, 2.75, -1.5), 32.0, Vector2(0, -0.05)],
			"podio": [Vector3(0, 1.9, 7.4), Vector3(0, 0.95, -0.4), 32.0, Vector2(1.02, 0.50)],
		}
	_letreiro.visible = _vista == "inicio" or _vista == "sala" and not _retrato
	for id in _pessoas:
		var p: Dictionary = _pessoas[id]
		p.no.transform = _assento(p.angulo)
	if _no_podio:
		_por_no_podio(_ordem_do_podio)
	_funeral.position = Vector3(0, 0, -2.3)
	_funeral.scale = Vector3.ONE * (1.0 if not retrato else 0.82)
	_por_objetos()
	if _vista != "":
		_para = _vistas[_vista]
		_passo = 1.0


func _por_objetos() -> void:
	var y := TAMPO + 0.003
	if _retrato:
		_monte.position = Vector3(0.52, y, -0.42)
		_monte_perguntas.position = Vector3(-0.37, y, -0.42)
		_objetos.get_node("Vela").position = Vector3(-0.64, y, -0.5)
	else:
		_monte.position = Vector3(0.64, y, -0.45)
		_monte_perguntas.position = Vector3(-0.44, y, -0.45)
		_objetos.get_node("Vela").position = Vector3(-0.76, y, -0.5)


func olhar(vista: String) -> void:
	# Um corte para a plateia não é desfeito só porque o estado chegou de novo.
	if _vista.begins_with("publico") and _so_olha and _corte > 0.0 and vista in ["sala", "jogo"] and _fase in CORTES and not _rodando and not _no_podio:
		return
	if vista == "jogo" and _so_olha:
		vista = "telao"
	if vista in ["jogo", "telao"] and (_rodando or _no_podio):
		vista = "roleta" if _rodando else "podio"
	if vista == _vista:
		return
	_de = _agora() if _vista != "" else _vistas[vista]
	_vista = vista
	_objetos.visible = vista != "editor" and not _no_podio
	for id in _pessoas:
		_pessoas[id].no.visible = vista != "editor" and not _pessoas[id].fora
	eu.visible = vista != "editor"
	_letreiro.visible = vista == "inicio" or vista == "sala" and not _retrato
	_para = _vistas[vista]
	_passo = 0.0
	# Para dentro da plateia a câmera corta, em vez de atravessar as cabeças.
	var publico := vista.begins_with("publico")
	if publico or _gente_da_frente and _gente_da_frente.visible:
		_passo = 1.0
	if publico and not _gente_da_frente:
		_gente_da_frente = Node3D.new()
		add_child(_gente_da_frente)
		_encher(_gente_da_frente, deg_to_rad(84.0), PI / 2, 6, 11)
	if _gente_da_frente:
		_gente_da_frente.visible = publico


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
	eu.antes_da_camera(delta)
	var minha := _vista == "jogo" and eu.boneco != null
	if minha:
		_para = eu.vista()
	var olhos := minha and eu.ligada
	var v := _agora()
	var balanco := Vector3(sin(_tempo * 0.21) * 0.035, sin(_tempo * 0.17) * 0.02, 0) * (0.0 if _vista == "editor" or olhos else 1.0)
	# Quem ganha puxa o olhar: a câmera chega perto e o resto do circo escurece.
	_holofote = move_toward(_holofote, 1.0 if _rodando or _vencedor != null and _pessoas.has(_vencedor) else 0.0, delta / 0.7)
	var foco := smoothstep(0.0, 1.0, _holofote)
	camera.look_at_from_position(v[0].lerp(_foco, 0.0 if olhos else 0.08 * foco) + balanco, v[1].lerp(_foco, 0.17 * foco))
	camera.fov = v[2]
	_sol.light_energy = lerpf(1.0, 0.45, foco) * 2.4 / PI
	_canhao.light_energy = 3.2 * foco
	_facho.visible = foco > 0.01 and _vencedor != null
	_facho.material_override.set_shader_parameter("forca", foco)
	camera.h_offset = v[3].x
	# No celular com a mesa cheia, a cena desce para as plaquinhas caberem.
	var cheia := _retrato and _vista == "jogo" and _pessoas.size() > 6
	_descida = lerpf(_descida, 0.19 if cheia else 0.0, 1.0 - exp(-3.0 * delta))
	camera.v_offset = v[3].y + (_descida if not minha else 0.0)
	eu.depois_da_camera(delta)
	_objetos.get_node("Vela/Fogo").scale = Vector3(1.0, 1.0 + 0.12 * sin(_tempo * 9.0) + 0.08 * sin(_tempo * 13.7), 1.0)
	_festa = maxf(0.0, _festa - delta / 3.0)
	for m in _gente:
		m.set_shader_parameter("festa", smoothstep(0.0, 0.5, _festa))
	_apressar()
	_cortar(delta)
	if _no_podio:
		_festejar()
	_espiar()


## Na tela de palco, enquanto não há o que ler, a câmera mostra o palco de dentro da plateia.
func _cortar(delta: float) -> void:
	if not _so_olha or _rodando or _no_podio:
		return
	_corte -= delta
	if _vista.begins_with("publico"):
		if _corte <= 0.0 or _fase not in CORTES:
			_corte = 16.0
			olhar("jogo" if _fase != "" else "sala")
	elif _fase not in CORTES:
		_corte = 5.0
	elif _corte <= 0.0:
		_corte = 8.0
		_lado = 1 - _lado
		olhar("publico_%d" % _lado)


## De vez em quando alguém tira os olhos das cartas e espia a mesa.
func _espiar() -> void:
	for id in _pessoas:
		var p: Dictionary = _pessoas[id]
		if p.mira != null:
			# Quem aponta olha para onde aponta. Se a conexão cair no meio, o braço desce sozinho.
			if Time.get_ticks_msec() > p.ate:
				apontar(id, {"fim": true})
			else:
				p.no.olhar = _direcao(p.no, p.mira)
				continue
		if p.encara != Vector2.ZERO:
			p.no.olhar = p.encara
			continue
		if p.olhar != Vector2.ZERO:
			p.no.olhar = p.olhar
			continue
		var fase := float(hash(id) % 97)
		var t := _tempo + fase
		var espia := smoothstep(0.55, 0.75, sin(t * 0.43) * sin(t * 0.27 + fase))
		p.no.olhar = Vector2(sin(floorf(t * 0.4) * 12.9) * 0.55 * espia, lerpf(-0.14, 0.0, espia))


## O gesto que alguém da mesa pediu.
func gesticular(id: int, qual: int) -> void:
	if _pessoas.has(id):
		_pessoas[id].no.gesticular(qual, _tremer)
	elif eu.boneco and id == _meu_id:
		eu.gesticular(qual, _tremer)


## Alguém da mesa apontou. m: {"para": id}, {"x", "y", "z"} a partir do banco dele, ou {"fim"}.
func apontar(id: int, m: Dictionary) -> void:
	if not _pessoas.has(id):
		return
	var p: Dictionary = _pessoas[id]
	if m.get("fim", false):
		p.no.apontar(null)
		p.mira = null
		return
	var onde := Vector3(float(m.get("x", 0)), float(m.get("y", 0)), float(m.get("z", 0)))
	if m.has("para"):
		var quem := int(m.para)
		if _pessoas.has(quem):
			onde = _pessoas[quem].no.position + Vector3(0, 1.1, 0)
		else:
			onde = camera.global_position if eu.dentro() or not eu.boneco else eu.boneco.position + Vector3(0, 1.1, 0)
	else:
		onde = p.no.transform * onde
	p.mira = onde
	p.ate = Time.get_ticks_msec() + 1600
	p.no.apontar(onde)


## Quem está demorando vira assunto: primeiro a mesa encara, depois começa a bater.
func _apressar() -> void:
	var gasto := 1.0 - float(_prazo - Time.get_ticks_msec()) / _duracao
	var encarar := not _lentos.is_empty() and not _rodando and gasto > 0.40
	var impacientes := []
	for id in _pessoas:
		var p: Dictionary = _pessoas[id]
		p.encara = Vector2.ZERO
		if encarar and not _lentos.has(id):
			impacientes.append(id)
			# Cada um escolhe um atrasado e demora um pouco diferente para perder a paciência.
			if gasto > 0.40 + (hash(id) % 10) * 0.02:
				var v: Variant = _lentos[hash(id) % _lentos.size()]
				p.encara = _direcao(p.no, _pessoas[v].no.position + Vector3(0, 1.1, 0) if _pessoas.has(v) else camera.global_position, 1.0)
	if gasto < 0.62 or impacientes.is_empty() or gasto > 1.0:
		_proxima_pancada = _tempo + 0.3
	elif _tempo > _proxima_pancada:
		_proxima_pancada = _tempo + lerpf(2.6, 1.1, smoothstep(0.62, 0.95, gasto))
		_pessoas[impacientes.pick_random()].no.bater(_tremer)


## Para onde virar a cabeça de um boneco para ele olhar um ponto.
func _direcao(b: Boneco, alvo: Vector3, maximo := 0.8) -> Vector2:
	var d := b.transform.affine_inverse() * alvo - Vector3(0, 1.1, 0)
	return Vector2(clampf(atan2(-d.x, -d.z), -maximo, maximo), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.25, 0.2))


## As cartas pulam com a pancada.
func _tremer() -> void:
	var t := create_tween()
	t.tween_property(_objetos, "position:y", 0.022, 0.05).set_ease(Tween.EASE_OUT)
	Som.tocar("pancada", 0.45, 0.08)
	t.tween_property(_objetos, "position:y", 0.0, 0.10).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


# --- Plateia ----------------------------------------------------------------

## lista: [[lugar, tipo, id de quem leva o tomate ou a flor], ...]
func reagir(lista: Array) -> void:
	# Pouca gente soa como pouca gente; muita, como a lona inteira.
	for tipo in ["vaia", "riso", "aplauso"]:
		var n := lista.filter(func(r: Array) -> bool: return r[1] == tipo).size()
		if n >= 5:
			Som.tocar(tipo + "_geral", 0.9)
		for i in mini(n, 3) if n < 5 else 0:
			Som.tocar(tipo, 0.6, 0.12, i * 0.16)
	for r in lista:
		var tipo: String = r[1]
		# Espalha no tempo o que chegou junto.
		await get_tree().create_timer(randf() * 0.18).timeout
		if tipo in ["tomate", "flor"]:
			_atirar(int(r[0]), tipo, r[2])
		else:
			arquibancada.falar(int(r[0]), tipo)
			if tipo == "aplauso":
				_festa = maxf(_festa, 0.35)


func _atirar(lugar: int, tipo: String, alvo: Variant) -> void:
	var id: int = -1 if alvo == null else int(alvo)
	var solto := Vector3(randf_range(-0.10, 0.10), 0, randf_range(-0.05, 0.05))
	if _pessoas.has(id) and not _pessoas[id].fora and (_no_podio or tipo == "tomate" and randf() < 0.55):
		# Na cara ou no peito, do lado que a câmera vê.
		var b: Boneco = _pessoas[id].no
		var frente := (camera.global_position - b.global_position) * Vector3(1, 0, 1)
		var onde: Vector3 = b.global_position + Vector3(0, randf_range(0.72, 1.02), 0) + solto + frente.normalized() * 0.27
		if tipo == "flor":
			onde = b.global_position + Vector3(0, 0.02, 0) + solto * 3.0 + frente.normalized() * 0.5
		arquibancada.jogar(lugar, tipo, onde, frente.normalized(), b, func() -> void:
			if tipo == "tomate" and _pessoas.has(id):
				_pessoas[id].no.tocar("perdeu"))
	elif not _no_podio:
		# Na toalha, na frente da pessoa. A de quem joga é a beirada perto da câmera.
		var angulo: float = _pessoas[id].angulo if _pessoas.has(id) else 0.0
		var onde := _borda(angulo, -0.30) + solto + Vector3(0, TAMPO + 0.02, 0)
		arquibancada.jogar(lugar, tipo, onde, Vector3.UP, null, _tremer if tipo == "tomate" else Callable())


# --- Roleta -----------------------------------------------------------------

## Baixa a roleta com antecedência, para ela não faltar na primeira rodada.
func preparar_roleta() -> void:
	if not roleta:
		roleta = RodaDaSorte.new()
		roleta.position = Vector3(0, 6.2, -1.5)
		add_child(roleta)


func descer_roleta(regras: Array) -> void:
	preparar_roleta()
	_premiar(null)
	_rodando = true
	roleta.parar(-1, 0.0)
	roleta.pintar(regras)
	roleta.visible = true
	roleta.position.y = 6.2
	create_tween().tween_property(roleta, "position:y", 2.75, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_foco = Vector3(0, 2.75, -1.5)
	_canhao.look_at_from_position(Vector3(0.5, 4.6, 2.6), _foco)


func subir_roleta() -> void:
	_rodando = false
	var t := create_tween()
	t.tween_property(roleta, "position:y", 6.2, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void: roleta.visible = _rodando)
	if _vista == "roleta":
		olhar("jogo")


# --- Pódio ------------------------------------------------------------------



func preparar_podio() -> void:
	if _podio:
		return
	_podio = Node3D.new()
	_podio.scale = Vector3.ONE * Boneco.ESCALA
	_podio.position.z = -0.5
	_podio.visible = false
	add_child(_podio)
	var cena: PackedScene = await Figuras.peca("podio", self)
	if cena:
		_podio.add_child(cena.instantiate())


## Troca a mesa pelo pódio, ou de volta. Quem fica em cada degrau sai do próximo mostrar().
func podio(ligado: bool) -> void:
	if ligado == _no_podio:
		return
	_no_podio = ligado
	_ordem_do_podio = []
	preparar_podio()
	_podio.visible = ligado
	_mesa.visible = not ligado
	_objetos.visible = not ligado
	_premiar(null)
	_holofote = 0.0
	_lentos = []
	_proxima_graca = 0.0
	# Os lugares mudaram: na volta, todo mundo senta de novo.
	for id in _pessoas:
		_pessoas[id].angulo = -9.0
		_pessoas[id].fora = false
		_pessoas[id].no.visible = true


func _por_no_podio(ordem: Array) -> void:
	for i in ordem.size():
		if not _pessoas.has(ordem[i]):
			continue
		var p: Dictionary = _pessoas[ordem[i]]
		p.olhar = Vector2(0, 0.02)
		p.no.segurar(0)
		var onde: Vector3
		if i < 3:
			onde = DEGRAUS[i] + Vector3(0, 0, -0.5)
		else:
			# O resto assiste dos lados, em filas desencontradas.
			var k := (i - 3) / 2
			onde = Vector3((1.0 if i % 2 == 0 else -1.0) * (1.72 if k % 2 == 0 else 2.25), 0, 0.55 - 0.62 * k)
		# No celular só cabem os três primeiros.
		p.fora = _retrato and i >= 3
		p.no.visible = not p.fora
		var para := Vector3(-onde.x * (0.10 if i < 3 else 0.45), 0, 4.0).normalized()
		p.no.transform = Transform3D(Basis.looking_at(para), onde)


## No pódio ninguém para quieto.
func _festejar() -> void:
	if _tempo < _proxima_graca or _ordem_do_podio.is_empty():
		return
	_proxima_graca = _tempo + 3.2
	_festa = maxf(_festa, 1.2)
	for i in _ordem_do_podio.size():
		if _pessoas.has(_ordem_do_podio[i]):
			var b: Boneco = _pessoas[_ordem_do_podio[i]].no
			if i == 0:
				b.tocar("venceu")
				_petalas.position = b.topo() + Vector3(0, 0.3, 0)
			elif randf() < 0.55:
				b.tocar(["rindo", "rindo", "perdeu"].pick_random())
	_petalas.restart()


# --- Pessoas --------------------------------------------------------------

## Ângulo 0 é o lugar de quem joga, junto da câmera. Cresce para a esquerda.
func _borda(angulo: float, distancia: float) -> Vector3:
	return Vector3(-sin(angulo) * (_raio.x + distancia), 0, cos(angulo) * (_raio.y + distancia))


func _assento(angulo: float) -> Transform3D:
	var onde := _borda(angulo, 0.2)
	return Transform3D(Basis.looking_at(Vector3(-onde.x * 0.8, 0, -onde.z).normalized()), onde)


func _nova_pessoa(_id: Variant, angulo: float, figura: int) -> Dictionary:
	var b := Boneco.new(figura)
	b.nova_carta = _nova_carta
	b.transform = _assento(angulo)
	b.visible = _objetos.visible
	add_child(b)
	return {"no": b, "angulo": angulo, "jogadas": [], "olhar": Vector2.ZERO, "encara": Vector2.ZERO, "fora": false, "mira": null, "ate": 0}


## figuras: id -> número do boneco. Quem troca de boneco levanta e senta outro no lugar.
func _sentar(lista: Array, figuras: Dictionary) -> void:
	for id in _pessoas.keys():
		if not lista.has(id) or _pessoas[id].no.figura != figuras[id]:
			for c in _pessoas[id].jogadas:
				c.queue_free()
			_pessoas[id].no.queue_free()
			_pessoas.erase(id)
	# Visto dos olhos de quem joga, os outros ficam mais juntos, para caber na tela.
	var arco := clampf(lista.size() * 31.0, 120.0, 244.0) if eu.boneco else 244.0
	for i in lista.size():
		var a := deg_to_rad(180.0 + arco * ((i + 0.5) / lista.size() - 0.5))
		if not _pessoas.has(lista[i]):
			_pessoas[lista[i]] = _nova_pessoa(lista[i], a, figuras[lista[i]])
		elif not _no_podio and not is_equal_approx(_pessoas[lista[i]].angulo, a):
			_pessoas[lista[i]].angulo = a
			create_tween().tween_property(_pessoas[lista[i]].no, "transform", _assento(a), 0.6).set_trans(Tween.TRANS_SINE)


## Quem não coube no pódio do celular.
func de_fora(id: Variant) -> bool:
	return _pessoas.has(id) and _pessoas[id].fora


## Se a cabeça de alguém está na tela. Em primeira pessoa dá para olhar para outro lado.
func a_vista(id: Variant) -> bool:
	if not eu.boneco or not _pessoas.has(id):
		return true
	var p: Vector3 = _pessoas[id].no.global_position + Vector3(0, 1.1, 0)
	return not camera.is_position_behind(p) and get_viewport().get_visible_rect().grow(70).has_point(camera.unproject_position(p))


## Ponto na tela logo acima da cabeça de alguém.
func acima_de(id: Variant) -> Vector2:
	var p: Dictionary = _pessoas.get(id, {})
	return camera.unproject_position(p.no.topo()) if not p.is_empty() else Vector2(-999, -999)


# --- Partida --------------------------------------------------------------

## Mesa de enfeite para a tela inicial.
func enfeitar() -> void:
	eu.sentar(-1)
	por_cenario("circo")
	_limpar_rodada()
	_rodada = -1
	_sentar(["a", "b", "c", "d", "e"], {"a": 6, "b": 0, "c": 12, "d": 9, "e": 8})
	for id in _pessoas:
		_pessoas[id].olhar = Vector2.ZERO
		_pessoas[id].no.segurar(MAO)


## Quem joga neste aparelho.
var eu: PrimeiraPessoa
## Na tela de palco ninguém joga deste lado da mesa.
var _so_olha := false
var _meu_id := -1


## O juiz bateu no sino: ele pula na mesa e quem falta leva um susto.
func tocar_sino(para: Array) -> void:
	var t := _sino.create_tween()
	for i in 2:
		t.tween_property(_sino, "scale", Vector3(1.12, 0.82, 1.12) * TAM_SINO, 0.05)
		t.tween_property(_sino, "scale", Vector3.ONE * TAM_SINO, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for x in para:
		if _pessoas.has(int(x)):
			var b: Boneco = _pessoas[int(x)].no
			var y := _assento(_pessoas[int(x)].angulo).origin.y
			var s := b.create_tween()
			s.tween_property(b, "position:y", y + 0.13, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			s.tween_property(b, "position:y", y, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## O sino fica na frente de quem julga. Se sou eu, na beirada de cá.
func _por_sino(e: Dictionary) -> void:
	_sino.visible = e.fase in ["passando", "jogando"] and e.juiz != null
	if _sino.visible:
		var juiz := int(e.juiz)
		var a: float = _pessoas[juiz].angulo if _pessoas.has(juiz) else 0.0
		_sino.position = (_borda(a + 0.34, -0.26) if _pessoas.has(juiz) else Vector3(0.42, 0, 0.62)) + Vector3(0, TAMPO + 0.003, 0)


## prazo: quando acaba o tempo da jogada, em ms no relógio deste aparelho.
func mostrar(e: Dictionary, prazo := 0) -> void:
	por_cenario(e.config.get("cenario", "circo"))
	var ids: Array = e.jogadores.map(func(j: Dictionary) -> int: return int(j.id))
	var meu := ids.find(int(e.eu))
	_meu_id = int(e.eu)
	var figuras := {}
	for j in e.jogadores:
		figuras[int(j.id)] = int(j.figura)
	# Na sala e no pódio a pessoa está entre os outros. Na partida, a câmera é dela.
	_so_olha = meu < 0
	var jogando: bool = meu >= 0 and e.fase != "lobby" and not _no_podio
	eu.sentar(figuras[_meu_id] if jogando else -1)
	# A tela de palco vê todo mundo.
	_sentar(ids.slice(meu + 1) + ids.slice(0, meu) if jogando else ids, figuras)
	if _no_podio:
		var ordem := ids.duplicate()
		var pontos := {}
		for j in e.jogadores:
			pontos[int(j.id)] = int(j.pontos)
		ordem.sort_custom(func(a: int, b: int) -> bool: return pontos[a] > pontos[b] or pontos[a] == pontos[b] and ids.find(a) < ids.find(b))
		if ordem != _ordem_do_podio:
			_ordem_do_podio = ordem
			_por_no_podio(ordem)
			_premiar(ordem[0])
		return
	_prazo = prazo
	_duracao = maxi(1, int(e.duracao))
	_lentos = []
	if e.fase in ["passando", "jogando", "votando"]:
		for j in e.jogadores:
			if j.online and not j.pronto and not (e.fase == "jogando" and e.juiz != null and j.id == e.juiz):
				_lentos.append(int(j.id))
	elif e.fase == "julgando" and e.juiz != null:
		_lentos.append(int(e.juiz))
	if e.fase == "resultado":
		preparar_podio()
	if e.fase == "lobby":
		preparar_roleta()
		_limpar_rodada()
		_rodada = -1
		for id in _pessoas:
			_pessoas[id].olhar = Vector2(0, -0.02)
			_pessoas[id].no.tocar("parado")
			_pessoas[id].no.segurar(0)
		return
	if _rodada != int(e.rodada) or _texto_pergunta != e.pergunta:
		_rodada = int(e.rodada)
		_texto_pergunta = e.pergunta
		_limpar_rodada()
		_virar_pergunta({"texto": e.pergunta})
		if e.regra == "maos":
			_passar(5)
	if _fase == "passando" and e.fase == "jogando":
		_passar(1)
	_fase = e.fase
	_por_sino(e)
	var aberto: bool = not e.jogadas.is_empty()
	for j in e.jogadores:
		var id := int(j.id)
		var n := int(e.lacunas) if j.jogou else 0
		if id == _meu_id:
			eu.boneco.segurar(0 if e.juiz != null and id == int(e.juiz) else MAO - n)
			if n > 0 and not aberto and _minhas_jogadas.is_empty():
				_minhas_jogadas.assign(_jogar(n, 0.0, eu.lugar_da_mao()))
			continue
		var p: Dictionary = _pessoas[id]
		p.no.apagar(not j.online)
		if n > 0 and not aberto and p.jogadas.is_empty():
			p.jogadas = _jogar(n, p.angulo, p.no.lugar_da_mao())
		# O juiz não joga: as cartas dele ficam fora da mão.
		p.no.segurar(0 if e.juiz != null and id == int(e.juiz) else MAO - n)
	if aberto:
		_revelar(e.jogadas, maxi(e.jogadas.size(), int(e.get("respostas", 0))))
	_olhares(e)


## Cartas indo de cada mão para a mão de quem está à esquerda.
func _passar(quantas: int) -> void:
	var maos := [] if _so_olha else [eu.lugar_da_mao()]
	var ids := _pessoas.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool: return _pessoas[a].angulo < _pessoas[b].angulo)
	for id in ids:
		maos.append(_pessoas[id].no.lugar_da_mao())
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
		_recolher([_pergunta], _monte_perguntas)
		_pergunta = null


func _recolher(cartas: Array, monte: Node3D = _monte) -> void:
	for c in cartas:
		var t := create_tween()
		t.tween_property(c, "position", monte.position + Vector3(0, 0.06, 0), 0.35).set_trans(Tween.TRANS_SINE)
		t.parallel().tween_property(c, "rotation", VIRADA, 0.35)
		t.tween_callback(c.queue_free)


func _virar_pergunta(dados: Dictionary) -> void:
	_por_face(0, dados, true)
	_pergunta = _nova_carta(_frente(0, "pergunta"), _verso_pergunta)
	_pergunta.scale = Vector3.ONE * 2.1
	_objetos.add_child(_pergunta)
	_pergunta.position = _monte_perguntas.position + Vector3(0, 0.07, 0)
	_pergunta.rotation = VIRADA
	_voar(_pergunta, Vector3(0, TAMPO + 0.006, -0.3 if not _retrato else -0.36), DEITADA + Vector3(0, 0.05, 0), 0.35, 0.75)


func _voar(c: Node3D, onde: Vector3, giro: Vector3, espera: float, tempo: float) -> void:
	var de := c.position
	var girava := c.rotation
	# O voo é da carta: se ela for recolhida no meio, ele acaba junto.
	var t := c.create_tween()
	t.tween_interval(espera)
	t.tween_method(func(x: float) -> void:
		c.position = de.lerp(onde, x) + Vector3(0, sin(x * PI) * 0.16, 0)
		c.rotation = girava.lerp(giro, x), 0.0, 1.0, tempo).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _jogar(n: int, angulo: float, de: Vector3) -> Array:
	Som.tocar("carta_joga", 0.6)
	var cartas := []
	for i in n:
		var c := _nova_carta()
		_objetos.add_child(c)
		c.position = de
		c.scale = Vector3.ONE * 1.5
		c.rotation = VIRADA + Vector3(-0.8, -angulo, 0)
		var onde := _borda(angulo, 0.0) * (0.78 if not _retrato else 0.72) + Vector3((i - (n - 1) / 2.0) * 0.1, TAMPO + 0.004 + i * 0.003, 0)
		_voar(c, onde, VIRADA + Vector3(0, sin(angulo * 9.0 + i) * 0.3, 0), i * 0.12, 0.6)
		cartas.append(c)
	return cartas


func _revelar(jogadas: Array, todas: int) -> void:
	if _reveladas.size() < jogadas.size():
		for id in _pessoas:
			_recolher(_pessoas[id].jogadas)
			_pessoas[id].jogadas = []
		_recolher(_minhas_jogadas)
		_minhas_jogadas.clear()
		var por_linha := 5 if not _retrato else 4
		var linhas := ceili(todas / float(por_linha))
		var vaga := 1
		for g in _reveladas:
			vaga += g.size()
		var ja := _reveladas.size()
		for i in range(ja, jogadas.size()):
			var grupo := []
			var l := i / por_linha
			var na_linha := mini(por_linha, todas - l * por_linha)
			var passo := (0.52 if not _retrato else 0.42) if jogadas[i].cartas.size() > 1 else (0.37 if not _retrato else 0.32)
			var centro := Vector3((i % por_linha - (na_linha - 1) / 2.0) * passo, TAMPO + 0.005, 0.22 + l * 0.42)
			for k in jogadas[i].cartas.size():
				var nivel := int(jogadas[i].cartas[k].get("nivel", 0))
				if vaga < 30:
					_por_face(vaga, jogadas[i].cartas[k], false)
				var c := _nova_carta(_frente(vaga, Carta.nome_de(false, nivel)))
				_por_raios(c, nivel)
				vaga += 1
				_objetos.add_child(c)
				c.position = _monte.position + Vector3(0, 0.06, 0)
				c.rotation = VIRADA
				c.scale = Vector3.ONE * (1.9 if not _retrato else 1.7)
				var n: int = jogadas[i].cartas.size()
				_voar(c, centro + Vector3((k - (n - 1) / 2.0) * 0.09, k * 0.003, k * 0.018), DEITADA + Vector3(0, sin(i * 5.0 + k * 2.0) * 0.07, 0), (0.0 if ja > 0 else 0.4) + (i - ja) * 0.12, 0.6)
				c.set_meta("vaga", vaga - 1)
				c.set_meta("nivel", nivel)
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
				_vestir(m, Carta.nome_de(false, nivel))
				_por_raios(c, nivel)
				_por_face(c.get_meta("vaga"), jogadas[i].cartas[k], false)
			m.set_shader_parameter("venceu", 0.28 if venceu else 0.0)
			m.set_shader_parameter("apagado", 1.0 if ha_vencedora and not venceu else 0.0)


## A lendária pousa com o resplendor em volta.
func _por_raios(c: Node3D, nivel: int) -> void:
	var tem := c.get_node_or_null("Raios")
	if nivel != 3:
		if tem:
			tem.queue_free()
		return
	if tem:
		return
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CARTA_L * PASSA.x * 1.7
	var r := _peca(q, _material(preload("res://sombreadores/raios_mesa.gdshader")), Vector3.ZERO, c)
	r.name = "Raios"
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var centro := Carta._ponto(Carta.dados_de("lendaria").centro) / Carta.IMAGEM - Vector2(0.5, 0.5)
	r.position = Vector3(centro.x * CARTA_L * PASSA.x, -centro.y * CARTA_A * PASSA.y, -0.0005)


## Quem está falando no microfone mexe a boca e o corpo.
func ouvir(quem: Dictionary) -> void:
	for id in _pessoas:
		var fala := quem.has(id)
		if fala != _falam.has(id):
			if fala:
				_falam[id] = true
				_pessoas[id].no.tocar("falando")
			else:
				_falam.erase(id)
				_pessoas[id].no.tocar("parado")


func _olhares(e: Dictionary) -> void:
	var vencedores: Array = e.vencedores.map(func(v: Variant) -> int: return int(v))
	var acabou: bool = e.fase in ["resultado", "fim"]
	for id in _pessoas:
		var p: Dictionary = _pessoas[id]
		# Quem julga lê as respostas em voz alta.
		if not acabou:
			p.no.tocar("falando" if e.fase in ["revelando", "julgando"] and e.juiz != null and id == int(e.juiz) or _falam.has(id) else "parado")
		var alvo := Vector3(0, TAMPO, 0.15)
		if acabou and not vencedores.is_empty():
			var v: int = vencedores[0]
			alvo = _borda(_pessoas[v].angulo if _pessoas.has(v) else 0.0, 0.2) + Vector3(0, 1.1, 0)
		elif e.jogadas.is_empty():
			p.olhar = Vector2.ZERO
			continue
		if acabou and vencedores.has(id):
			p.olhar = Vector2(0, 0.12)
			continue
		p.olhar = _direcao(p.no, alvo)
	# Quando as respostas viram, uns não se aguentam.
	var riso := "ri%d-%d" % [int(e.rodada), e.jogadas.size()]
	if e.fase in ["revelando", "julgando", "votando"] and _mostrou != riso:
		_mostrou = riso
		for id in _pessoas:
			var sorte := hash([id, riso]) % 5
			if sorte < 2 and (e.juiz == null or id != int(e.juiz)):
				get_tree().create_timer((1.5 if e.fase == "revelando" else 0.9) + sorte * 0.7).timeout.connect(_rir.bind(id, int(e.rodada)))
	var marca := "%s%d" % [e.fase, int(e.rodada)]
	if not acabou or _mostrou == marca:
		return
	_mostrou = marca
	_premiar(vencedores[0] if not vencedores.is_empty() else null)
	_festa = 1.0 if e.fase == "resultado" else 2.5
	# Quem venceu comemora; dos outros, uns riem e uns não aceitam.
	for id in _pessoas:
		if vencedores.has(id):
			_pessoas[id].no.tocar("venceu")
		elif not vencedores.is_empty():
			match hash([id, int(e.rodada)]) % 3:
				0: _pessoas[id].no.tocar("rindo")
				1: _pessoas[id].no.tocar("perdeu")
				2: _pessoas[id].no.bater(_tremer)
	if eu.boneco:
		eu.boneco.tocar("venceu" if vencedores.has(_meu_id) else "perdeu" if hash([_meu_id, int(e.rodada)]) % 3 == 1 else "rindo")
	for v in vencedores:
		var onde := Vector3(0, 1.5, _raio.y * 0.5)
		if _pessoas.has(v):
			var p: Dictionary = _pessoas[v]
			onde = p.no.topo() + Vector3(0, 0.3, 0)
		_petalas.position = onde
		_petalas.restart()


func _rir(id: Variant, rodada: int) -> void:
	if _pessoas.has(id) and _rodada == rodada and _fase in ["revelando", "julgando", "votando"]:
		_pessoas[id].no.tocar("rindo")
		Som.tocar("riso", 0.35, 0.12)


## Acende o holofote em quem ganhou. Com null, apaga.
func _premiar(id: Variant) -> void:
	_vencedor = id
	if id == null or not _pessoas.has(id):
		return
	var onde: Vector3 = _pessoas[id].no.position
	_foco = onde + Vector3(0, 1.0, 0)
	_facho.position = onde
	_canhao.look_at_from_position(onde * 0.45 + Vector3(0, 4.6, 0.8 if not _no_podio else 2.6), onde + Vector3(0, 0.9, 0))


# --- Cartas escritas --------------------------------------------------------

func _frente(vaga: int, nome: String) -> ShaderMaterial:
	var m := _material(CARTA, {"escrito": _atlas.get_texture()})
	if vaga < 30:
		m.set_shader_parameter("recorte", Vector4(vaga % 6 / 6.0, vaga / 6 / 5.0, 1 / 6.0, 1 / 5.0))
	_vestir(m, nome)
	return m


func _vestir(m: ShaderMaterial, nome: String) -> void:
	m.set_shader_parameter("arte", Carta.ARTES[nome])
	m.set_shader_parameter("reflete", Carta.MASCARAS.has(nome))
	if Carta.MASCARAS.has(nome):
		m.set_shader_parameter("mascara", Carta.MASCARAS[nome])
		m.set_shader_parameter("cor_brilho", Carta.DOURADO if nome == "lendaria" else Color.WHITE)


func _por_face(vaga: int, dados: Variant, pergunta: bool) -> void:
	var nome := "v%d" % vaga
	var velha := _atlas.get_node_or_null(nome)
	if velha:
		_atlas.remove_child(velha)
		velha.queue_free()
	var c: Control = fazer_face.call(dados, pergunta)
	c.name = nome
	c.position = Vector2(vaga % 6, vaga / 6) * FACE * PASSA + FACE * (PASSA - Vector2.ONE) / 2
	_atlas.add_child(c)
	atualizar_faces()


## Redesenha as cartas da mesa, por exemplo quando uma imagem termina de chegar.
func atualizar_faces() -> void:
	for i in 3:
		await get_tree().process_frame
	_atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	eu.atualizar_faces()
