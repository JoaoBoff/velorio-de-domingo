class_name Figuras
## O elenco da mesa: três sátiras de cada baralho, todas no mesmo boneco de massinha.
## A ordem é a mesma do servidor, que guarda só o número de cada uma.
##
## peças: [modelo, cor] ou [modelo, cor, lugar, tamanho]. As da cabeça acompanham o olhar; as do tronco ficam no corpo.
## estilo da roupa: 0 lisa, 1 listrada, 2 aberta no peito com camisa, 3 xadrez, 5 rasgada, 6 regata.
## olhos: veja OLHOS. sobra: altura, inclinação e cor das sobrancelhas. forma: medidas da cabeça. porte: medidas do corpo.

const CORPO := preload("res://modelos/corpo.obj")
const CORPO_FESTA := preload("res://modelos/corpo_festa.obj")
const CABECA := preload("res://modelos/cabeca.obj")
const BARRO := preload("res://sombreadores/barro.gdshader")
const PELE := "f4f2ee"

## Quanto cada material brilha. O que não está aqui é fosco.
const VERNIZ := {"lentes": 1.0, "vidros": 1.0, "aluminio": 0.9, "pa_folha": 0.7, "aureola": 0.9, "brincos": 0.9, "colar": 0.75, "oculos": 0.6, "capacete": 0.25, "filtros": 0.4,
	"mascara": 0.35, "cerebro": 0.7, "botoes": 0.5, "cracha": 0.5, "fone": 0.5, "violao_caixa": 0.6, "violao_braco": 0.3, "cartola": 0.25, "gravata": 0.3, "fita": 0.4, "topete": 0.3, "lenco": 0.3}
## raio, branco, pálpebra de cima, pálpebra de baixo e o quanto cada olho foge para fora.
const OLHOS := {0: [0.0170, 0.0, 1.0, -1.0, 0.0], 1: [0.030, 1.0, 0.12, -0.85, 0.0], 2: [0.034, 1.0, 0.86, -1.0, -0.06], 3: [0.029, 1.0, 0.25, -0.45, 0.0],
	4: [0.032, 1.0, 0.70, -0.80, 0.30], 8: [0.030, 1.0, 0.35, -1.0, 0.0], 9: [0.031, 1.0, 0.62, -0.72, 0.0]}

const TODAS := [
	{"nome": "Coveiro", "roupa": "4c4437", "calca": "39332e", "detalhe": "a59a84", "estilo": 2, "olhos": 1,
		"sobra": [0.010, -0.35, "5a5048"], "forma": Vector3(0.94, 1.08, 0.97), "porte": Vector3(0.95, 1.04, 0.97),
		"cabeca": [["cartola", "2c2730"], ["fita", "7d2a2a"], ["bigode", "6a5f55"]],
		"tronco": [["pa_cabo", "8a5a34"], ["pa_folha", "9aa0a6"], ["lapela", "3a332a"], ["gravata", "26211f"], ["colarinho", "b5aa94"]]},
	{"nome": "Viúva", "roupa": "40344f", "calca": "40344f", "estilo": 0, "olhos": 8, "boca": 2.0,
		"sobra": [0.012, -0.45, "2a2233"], "forma": Vector3(0.95, 1.0, 0.97), "porte": Vector3(0.92, 1.0, 0.94),
		"cabeca": [["veu", "2f263c"], ["flor", "d23a34", Vector3(0.060, 0.330, -0.098), 1.6]], "tronco": [["colar", "fbf3e2"]]},
	{"nome": "Padre", "roupa": "2a2530", "calca": "2a2530", "detalhe": "fbfaf6", "estilo": 4, "bochecha": 1.0, "olhos": -1,
		"sobra": [0.016, 0.10, "8f8880"], "forma": Vector3(1.10, 0.95, 1.05), "porte": Vector3(1.08, 0.97, 1.06),
		"cabeca": [["coroinha", "a9a29a"], ["lentes", "17141b"], ["aureola", "f0b52c"]], "tronco": [["botoes", "d8d2c6"], ["colar", "c98f22"]]},
	{"nome": "Chefe", "roupa": "2f4464", "calca": "283a56", "detalhe": "fbfaf6", "estilo": 2, "olhos": 9,
		"sobra": [0.0, 0.42, "3a2a22"], "forma": Vector3(1.08, 1.0, 1.04), "porte": Vector3(1.08, 1.0, 1.04),
		"cabeca": [["topete", "3a2a22"], ["charuto", "7a4a2a"]],
		"tronco": [["panca", "2f4464"], ["lapela", "243650"], ["gravata", "c2402a"], ["colarinho", "fbfaf6"], ["lenco", "fbfaf6"]]},
	{"nome": "Coach", "roupa": "f08a24", "calca": "2e2b33", "detalhe": "fbfaf6", "estilo": 0, "boca": 1.0, "olhos": 2,
		"sobra": [0.022, -0.12, "b07f2c"], "forma": Vector3(0.98, 1.04, 0.98),
		"cabeca": [["topete", "d9a441"], ["fone", "232028"]], "tronco": [["colarinho", "d06f12"], ["bolso", "d9761a"]]},
	{"nome": "Estagiário", "roupa": "a8c6dc", "calca": "4b5364", "detalhe": "c2402a", "estilo": 0, "olhos": 3,
		"sobra": [0.020, -0.40, "5a3420"], "forma": Vector3(0.90, 1.02, 0.95), "porte": Vector3(0.88, 0.96, 0.92),
		"cabeca": [["franja", "6b3f27"], ["oculos", "2a262e"]],
		"tronco": [["colarinho", "c4dbea"], ["cordao", "c2402a"], ["cracha", "f6f3ea"], ["foto", "4a6a92"], ["bolso", "93b3cb"], ["lenco", "2c4fa0"]]},
	{"nome": "Tiozão", "roupa": "2f8a5f", "calca": "4d6b8a", "estilo": 6, "bochecha": 1.0, "olhos": 1,
		"sobra": [0.008, 0.15, "4a3326"], "forma": Vector3(1.08, 0.98, 1.03), "porte": Vector3(1.10, 0.98, 1.06),
		"cabeca": [["bone", "c2402a"], ["bigode", "4a3326"], ["palito", "e3c48c"]], "tronco": [["panca", "f4f2ee"], ["toalha", "ffc233"]]},
	{"nome": "Sertanejo", "roupa": "b5372a", "calca": "35517a", "detalhe": "efe3cb", "estilo": 3, "olhos": -1,
		"sobra": [0.012, 0.20, "3a271b"], "forma": Vector3(1.0, 1.02, 1.0),
		"cabeca": [["chapeu", "d8b274"], ["fita_chapeu", "5a3320"], ["lentes", "2c2118"]],
		"tronco": [["violao_caixa", "c47a34"], ["violao_braco", "4a2c1c"], ["colarinho", "8f2a20"]]},
	{"nome": "Diva do karaokê", "roupa": "c03a86", "calca": "c03a86", "detalhe": "f6a8d0", "estilo": 1, "bochecha": 1.0, "boca": 2.0, "olhos": 9,
		"sobra": [0.024, -0.10, "7a2c18"], "forma": Vector3(1.0, 1.0, 1.0), "porte": Vector3(1.04, 0.97, 1.02),
		"cabeca": [["cabelao", "b0472a"], ["brincos", "ffc93c"]], "tronco": [["boa", "ff9fd0"]]},
	{"nome": "Zumbi", "pele": "9dbb7c", "roupa": "6c6470", "calca": "4a4550", "detalhe": "a33327", "estilo": 5, "descalco": true, "olhos": 4,
		"forma": Vector3(0.97, 1.05, 0.98), "porte": Vector3(0.94, 1.0, 0.92),
		"cabeca": [["cerebro", "e58a96"], ["casca", "8caa6c"]], "tronco": [["lapela", "57505c"]]},
	{"nome": "Sobrevivente", "roupa": "69703f", "calca": "4f4a38", "detalhe": "3b3a2a", "estilo": 5, "olhos": -1,
		"cabeca": [["capacete", "7c8452"], ["mascara", "33322e"], ["vidros", "3f6d62"], ["filtros", "b9752c"]], "tronco": [["mochila", "7a5a34"], ["rolo", "fbfaf6"]]},
	{"nome": "Profeta do fim", "roupa": "8a6d4b", "calca": "8a6d4b", "detalhe": "6d5337", "estilo": 5, "descalco": true, "olhos": 2,
		"sobra": [0.014, -0.25, "cfc8ba"], "forma": Vector3(0.90, 1.08, 0.94), "porte": Vector3(0.90, 1.0, 0.90), "placa": "O FIM\nÉ HOJE",
		"cabeca": [["aluminio", "c9d0d6"], ["barba", "dcd6ca"]], "tronco": []},
]


static func material(cor: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BARRO
	m.set_shader_parameter("cor", Color(cor))
	m.set_shader_parameter("contraluz", 1.0)
	return m


static func _vestir(peca: String, cor: String) -> ShaderMaterial:
	var m := material(cor)
	m.set_shader_parameter("brilho", VERNIZ.get(peca, 0.0))
	m.set_shader_parameter("trama", 0.0 if VERNIZ.has(peca) else 1.0)
	return m


static func _olhos(f: Dictionary, cabeca: Node3D, fase: float) -> Array[ShaderMaterial]:
	var feitos: Array[ShaderMaterial] = []
	var o: Array = OLHOS.get(f.get("olhos", 0), [])
	if o.is_empty():
		return feitos
	var bola := SphereMesh.new()
	bola.radial_segments = 24
	bola.rings = 14
	for lado in [-1.0, 1.0]:
		var m := material(f.get("pele", PELE))
		m.set_shader_parameter("parte", 3)
		m.set_shader_parameter("branco", o[1])
		m.set_shader_parameter("palpebra", o[2])
		m.set_shader_parameter("palpebra_baixo", o[3])
		m.set_shader_parameter("mirada", Vector2(lado * o[4], -0.35 * absf(o[4])))
		m.set_shader_parameter("brilho", 0.8)
		m.set_shader_parameter("fase", fase)
		var p := _peca(bola, m, cabeca)
		var raio: float = o[0] * (1.18 if f.olhos == 4 and lado > 0 else 1.0)
		p.position = Vector3(lado * 0.050, 0.168, -0.126 + raio * 0.62)
		p.scale = Vector3.ONE * raio * 2.0
		feitos.append(m)
	return feitos


static func _sobrancelhas(f: Dictionary, cabeca: Node3D) -> ShaderMaterial:
	var s: Array = f.sobra
	var m := _vestir("sobrancelha", s[2])
	for lado in [-1.0, 1.0]:
		var p := _peca(load("res://modelos/sobrancelha.obj"), m, cabeca)
		p.position = Vector3(lado * 0.052, 0.208 + s[0], -0.124 + s[0] * 0.5)
		p.rotation = Vector3(-0.3, -lado * 0.38, lado * s[1])
		p.scale = Vector3(lado, 1, 1) * 1.15
	return m


## O cartaz do profeta, escrito à mão num pedaço de papelão.
static func _placa(texto: String, corpo: Node3D) -> Array[ShaderMaterial]:
	var no := Node3D.new()
	no.position = Vector3(0.235, 0.5, 0.17)
	no.rotation.z = -0.10
	corpo.add_child(no)
	var cabo := BoxMesh.new()
	cabo.size = Vector3(0.026, 1.0, 0.018)
	var papelao := BoxMesh.new()
	papelao.size = Vector3(0.34, 0.24, 0.012)
	var m := _vestir("cabo", "8a6238")
	var n := _vestir("papelao", "c69a62")
	_peca(cabo, m, no).position.y = 0.45
	_peca(papelao, n, no).position = Vector3(0, 0.93, -0.016)
	var t := Label3D.new()
	t.text = texto
	t.font = load("res://fontes/alegreya-sans.woff2")
	t.font_size = 74
	t.line_spacing = -14
	t.outline_size = 8
	t.outline_modulate = Color("8c1f1a")
	t.modulate = Color("8c1f1a")
	t.pixel_size = 0.00112
	t.position = Vector3(0, 0.935, -0.024)
	t.rotation.y = PI
	t.double_sided = false
	no.add_child(t)
	return [m, n]


static func _peca(malha: Mesh, m: Material, pai: Node3D) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = malha
	p.material_override = m
	pai.add_child(p)
	return p


## Põe o boneco dentro de `molde` e devolve {corpo, cabeca, materiais}.
static func montar(qual: int, molde: Node3D, fase := 0.0) -> Dictionary:
	var f: Dictionary = TODAS[qual % TODAS.size()]
	var materiais: Array[ShaderMaterial] = []
	var corpo := Node3D.new()
	molde.add_child(corpo)
	var mc := material(f.get("pele", PELE))
	mc.set_shader_parameter("parte", 1)
	mc.set_shader_parameter("estilo", f.estilo)
	mc.set_shader_parameter("descalco", f.get("descalco", false))
	for k in ["roupa", "calca", "detalhe", "gravata"]:
		mc.set_shader_parameter(k, Color(f.get(k, "2a2530")))
	var tronco := _peca(CORPO, mc, corpo)
	mc.set_shader_parameter("trama", 0.8)
	materiais.append(mc)
	if f.has("placa"):
		materiais.append_array(_placa(f.placa, corpo))
	for x in f.tronco:
		var m := _vestir(x[0], x[1])
		# A barriga usa a estampa do corpo.
		if x[0] == "panca":
			m = mc
		_peca(load("res://modelos/%s.obj" % x[0]), m, corpo)
		materiais.append(m)
	var cabeca := Node3D.new()
	cabeca.position = Vector3(0, 1.09, -0.01)
	cabeca.scale = f.get("forma", Vector3.ONE)
	molde.add_child(cabeca)
	var mr := material(f.get("pele", PELE))
	mr.set_shader_parameter("parte", 2)
	mr.set_shader_parameter("olhos", f.get("olhos", 0))
	mr.set_shader_parameter("bochecha", f.get("bochecha", 0.0))
	mr.set_shader_parameter("boca", f.get("boca", 0.0))
	mr.set_shader_parameter("trama", 0.35)
	_peca(CABECA, mr, cabeca)
	materiais.append(mr)
	materiais.append_array(_olhos(f, cabeca, fase))
	if f.has("sobra"):
		materiais.append(_sobrancelhas(f, cabeca))
	for x in f.cabeca:
		var m := _vestir(x[0], x[1])
		var p := _peca(load("res://modelos/%s.obj" % x[0]), m, cabeca)
		# A sombra fininha do aro parece uma costura na careca.
		if x[0] == "aureola":
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if x.size() > 2:
			p.position = x[2]
			p.rotation.x = -1.0
			p.scale = Vector3.ONE * x[3]
		materiais.append(m)
	return {"corpo": corpo, "tronco": tronco, "cabeca": cabeca, "materiais": materiais}


## Braços para cima ou de volta às cartas.
static func festejar(tronco: MeshInstance3D, sim: bool) -> void:
	tronco.mesh = CORPO_FESTA if sim else CORPO
	tronco.material_override.set_shader_parameter("festa", 1.0 if sim else 0.0)
