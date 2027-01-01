class_name Figuras
## O elenco da mesa: três sátiras de cada baralho, todas no mesmo boneco de massinha.
## A ordem é a mesma do servidor, que guarda só o número de cada uma.
##
## peças: [modelo, cor] ou [modelo, cor, lugar, tamanho]. As da cabeça acompanham o olhar; as do tronco ficam no corpo.
## estilo da roupa: 0 lisa, 1 listrada, 2 paletó com camisa e gravata, 3 xadrez, 4 batina, 5 rasgada, 6 regata.

const CORPO := preload("res://modelos/corpo.obj")
const CORPO_FESTA := preload("res://modelos/corpo_festa.obj")
const CABECA := preload("res://modelos/cabeca.obj")
const BARRO := preload("res://sombreadores/barro.gdshader")
const PELE := "f4f2ee"

const TODAS := [
	{"nome": "Coveiro", "roupa": "4a4238", "calca": "39332e", "detalhe": "8d8371", "estilo": 2, "gravata": "2b2624", "olhos": 1,
		"cabeca": [["cartola", "2c2730"], ["bigode", "5a5048"]], "tronco": [["pa_cabo", "8a5a34"], ["pa_folha", "9aa0a6"]]},
	{"nome": "Viúva", "roupa": "40344f", "calca": "40344f", "estilo": 0,
		"cabeca": [["veu", "2f263c"], ["flor", "d23a34", Vector3(0.055, 0.345, -0.085), 1.5]], "tronco": [["colar", "fbf3e2"]]},
	{"nome": "Padre", "roupa": "2a2530", "calca": "2a2530", "detalhe": "fbfaf6", "estilo": 4, "bochecha": 1.0,
		"cabeca": [["coroinha", "a9a29a"], ["lentes", "17141b"]], "tronco": [["colar", "e5ab2d"]]},
	{"nome": "Chefe", "roupa": "2f4464", "calca": "283a56", "detalhe": "fbfaf6", "gravata": "c2402a", "estilo": 2, "olhos": 2,
		"cabeca": [["topete", "3a2a22"], ["charuto", "7a4a2a"]], "tronco": [["panca", "2f4464"]]},
	{"nome": "Coach", "roupa": "f08a24", "calca": "2e2b33", "detalhe": "fbfaf6", "estilo": 0, "boca": 1.0,
		"cabeca": [["topete", "d9a441"], ["fone", "232028"]], "tronco": []},
	{"nome": "Estagiário", "roupa": "a8c6dc", "calca": "4b5364", "detalhe": "c2402a", "estilo": 7, "olhos": 3,
		"cabeca": [["franja", "6b3f27"], ["oculos", "2a262e"]], "tronco": []},
	{"nome": "Tiozão", "roupa": "2f8a5f", "calca": "4d6b8a", "estilo": 6, "bochecha": 1.0,
		"cabeca": [["bone", "c2402a"], ["bigode", "4a3326"]], "tronco": [["panca", "f4f2ee"], ["toalha", "ffc233"]]},
	{"nome": "Sertanejo", "roupa": "b5372a", "calca": "35517a", "detalhe": "efe3cb", "estilo": 3,
		"cabeca": [["chapeu", "d8b274"], ["lentes", "2c2118"]], "tronco": []},
	{"nome": "Diva do karaokê", "roupa": "c03a86", "calca": "c03a86", "detalhe": "f6a8d0", "estilo": 1, "bochecha": 1.0, "boca": 2.0,
		"cabeca": [["cabelao", "b0472a"]], "tronco": [["colar", "ffd25a"]]},
	{"nome": "Zumbi", "pele": "9dbb7c", "roupa": "6c6470", "calca": "4a4550", "detalhe": "a33327", "estilo": 5, "descalco": true, "olhos": 4,
		"cabeca": [["cerebro", "e58a96"], ["casca", "8caa6c"]], "tronco": []},
	{"nome": "Sobrevivente", "roupa": "69703f", "calca": "4f4a38", "detalhe": "3b3a2a", "estilo": 5, "olhos": 5,
		"cabeca": [["capacete", "7c8452"], ["mascara", "33322e"], ["filtros", "b9752c"]], "tronco": []},
	{"nome": "Profeta do fim", "roupa": "8a6d4b", "calca": "8a6d4b", "detalhe": "6d5337", "estilo": 5, "descalco": true, "olhos": 2,
		"cabeca": [["aluminio", "c9d0d6"], ["barba", "dcd6ca"]], "tronco": []},
]


static func material(cor: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BARRO
	m.set_shader_parameter("cor", Color(cor))
	m.set_shader_parameter("contraluz", 1.0)
	return m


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
	materiais.append(mc)
	for x in f.tronco:
		var m := material(x[1])
		# A barriga usa a estampa do corpo.
		if x[0] == "panca":
			m = mc
		_peca(load("res://modelos/%s.obj" % x[0]), m, corpo)
		materiais.append(m)
	var cabeca := Node3D.new()
	cabeca.position = Vector3(0, 1.09, -0.01)
	molde.add_child(cabeca)
	var mr := material(f.get("pele", PELE))
	mr.set_shader_parameter("parte", 2)
	mr.set_shader_parameter("olhos", f.get("olhos", 0))
	mr.set_shader_parameter("bochecha", f.get("bochecha", 0.0))
	mr.set_shader_parameter("boca", f.get("boca", 0.0))
	mr.set_shader_parameter("fase", fase)
	_peca(CABECA, mr, cabeca)
	materiais.append(mr)
	for x in f.cabeca:
		var m := material(x[1])
		var p := _peca(load("res://modelos/%s.obj" % x[0]), m, cabeca)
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
