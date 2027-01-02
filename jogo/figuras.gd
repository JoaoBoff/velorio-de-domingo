class_name Figuras
## O elenco da mesa, do pacote Mamulengo. A ordem é a mesma do servidor, que guarda só o número.
## `alto` é a altura do modelo acima do banco. `pele` é a tinta da pele em elenco.py.
## Os modelos ficam em `bonecos/` e não se mexe na forma deles: veja arte/mamulengo/ESTILO.md.

const TODAS := [
	{"arquivo": "coveiro", "nome": "Tião Coveiro", "alto": 1.1, "pele": "c9a98c"},
	{"arquivo": "viuva", "nome": "Dona Perpétua", "alto": 0.99, "pele": "dcaa86"},
	{"arquivo": "padre", "nome": "Padre Onofre", "alto": 0.88, "pele": "dd9b74"},
	{"arquivo": "executivo", "nome": "Doutor Astolfo", "alto": 0.87, "pele": "e0a37c"},
	{"arquivo": "atendente", "nome": "Keila do SAC", "alto": 0.99, "pele": "c88761"},
	{"arquivo": "estagiario", "nome": "Estagiário Enzo", "alto": 0.98, "pele": "e9b796"},
	{"arquivo": "tio", "nome": "Tio Valdir", "alto": 0.89, "pele": "b8774e"},
	{"arquivo": "peao", "nome": "Compadre Tonho", "alto": 0.95, "pele": "c98a60"},
	{"arquivo": "perua", "nome": "Dona Shirley", "alto": 0.95, "pele": "e8ae87"},
	{"arquivo": "zumbi", "nome": "Finado Jurandir", "alto": 0.91, "pele": "95ad63"},
	{"arquivo": "soldado", "nome": "Cabo Nogueira", "alto": 0.94, "pele": "c99069"},
	{"arquivo": "profeta", "nome": "Profeta Severino", "alto": 1.1, "pele": "c48c67"},
	{"arquivo": "sindico", "nome": "Seu Adalberto", "alto": 0.86, "pele": "cd8f6a"},
]

static var _cenas := {}


## A cena do boneco. No navegador cada um é baixado só quando senta à mesa (uns 2 MB), por isso é
## preciso esperar. Devolve null se o download falhar.
static func buscar(qual: int, quem: Node) -> PackedScene:
	return await peca(TODAS[qual % TODAS.size()].arquivo, quem)


## O mesmo, para qualquer modelo de `bonecos/`, como a roleta e o pódio.
static func peca(nome: String, quem: Node) -> PackedScene:
	# Quem pediu pode sair da mesa no meio do download, então só a árvore é guardada.
	var arvore := quem.get_tree()
	while _cenas.get(nome, 0) is String:
		await arvore.process_frame
	if _cenas.has(nome):
		return _cenas[nome]
	_cenas[nome] = "baixando"
	var cena: PackedScene = null
	if ResourceLoader.exists("res://bonecos/%s.glb" % nome):
		cena = load("res://bonecos/%s.glb" % nome)
	elif OS.has_feature("web"):
		var caminho := "user://%s.scn" % nome
		var pedido := HTTPRequest.new()
		await arvore.process_frame
		arvore.root.add_child(pedido)
		pedido.download_file = caminho
		# Cada quadro lê um pedaço. Com o tamanho padrão, aparelho lento levaria muitos segundos.
		pedido.download_chunk_size = 1 << 20
		for vez in 3:
			if pedido.request("%s/bonecos/%s.scn" % [JavaScriptBridge.eval("location.origin"), nome]) != OK:
				break
			var r: Array = await pedido.request_completed
			if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
				cena = ResourceLoader.load(caminho, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE)
				break
		pedido.queue_free()
	if cena:
		_cenas[nome] = cena
	else:
		_cenas.erase(nome)
	return cena
