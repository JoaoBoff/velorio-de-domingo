class_name Oficina
extends Node
## Os baralhos na oficina da Steam. Só existe na versão de PC, com a ponte nativa (nativo/src/steam.rs).
## Um baralho é uma pasta: baralho.json, com as cartas, e imagens/, com as fotos em JPEG.

signal mudou

const SAIDA := "user://oficina/"
## Limites do servidor (MAX_OFICINA, em servidor/jogo.js, e MAX_IMAGEM, em servidor/server.js).
const MAX_PERGUNTAS := 300
const MAX_RESPOSTAS := 700
const MAX_IMAGENS := 60
const MAX_IMAGEM := 150 * 1024

static var no: Oficina

var jogo: Control
var ligada := false
## Por que não dá para usar, em palavras de gente.
var motivo := ""
var subindo := false
var ponte: RefCounted
## hash da foto -> arquivo na pasta do baralho assinado
var fotos := {}


func _init(principal: Control) -> void:
	jogo = principal


static func app() -> int:
	var v := OS.get_environment("VELORIO_STEAM_APP")
	return int(v) if v != "" else int(ProjectSettings.get_setting("velorio/steam_app", 0))


func _ready() -> void:
	no = self
	if not ClassDB.class_exists("PonteSteam"):
		motivo = "A oficina funciona na versão da Steam, no computador. Aqui no navegador, usa o código do baralho para passar as tuas cartas." if OS.has_feature("web") else "Esta cópia do jogo veio sem a ligação com a Steam."
		return
	ponte = ClassDB.instantiate("PonteSteam")
	ponte.criado.connect(func(id: int) -> void:
		# Guarda já: se o envio cair no meio, a próxima tentativa continua no mesmo item.
		jogo.minhas.oficina.id = str(id)
		jogo._salvar())
	ponte.publicado.connect(func(id: int, aceitar: bool) -> void:
		subindo = false
		jogo.minhas.oficina.aceitar = aceitar
		jogo._salvar()
		jogo._avisar("Baralho na oficina!")
		if aceitar:
			abrir(str(id))
		mudou.emit())
	ponte.falhou.connect(func(m: String) -> void:
		subindo = false
		if m.begins_with("Esse baralho não existe mais"):
			jogo.minhas.oficina.id = ""
			jogo._salvar()
			m = "O baralho foi apagado da oficina. Publica de novo para criar outro."
		jogo._avisar(m)
		mudou.emit())
	tentar()


func tentar() -> void:
	if ponte == null or ligada:
		return
	if app() == 0:
		motivo = "O jogo ainda não tem registro na Steam, então a oficina está fechada."
	elif ponte.ligar(app()):
		ligada = true
		motivo = ""
	else:
		motivo = "Não achei a Steam. Abre a Steam, entra na tua conta e tenta de novo."
	mudou.emit()


func _process(_d: float) -> void:
	if ligada:
		ponte.rodar()


## As páginas abrem no próprio programa da Steam, onde a pessoa já está na conta dela.
func abrir(id: String) -> void:
	OS.shell_open("steam://url/CommunityFilePage/" + id)


func abrir_oficina() -> void:
	OS.shell_open("steam://url/SteamWorkshopPage/%d" % app())


# --- Publicar -------------------------------------------------------------------

## Escreve o baralho numa pasta limpa e devolve o caminho dela no computador, ou "" se não deu.
func empacotar(titulo: String, perguntas: Array, respostas: Array) -> String:
	var pasta := SAIDA + "baralho/"
	DirAccess.make_dir_recursive_absolute(pasta + "imagens")
	for velha in DirAccess.get_files_at(pasta + "imagens"):
		DirAccess.remove_absolute(pasta + "imagens/" + velha)
	var lista := []
	for c: Dictionary in respostas:
		var carta := {"texto": c.texto}
		if c.imagem != "" and DirAccess.copy_absolute(jogo._arquivo_imagem(c.imagem), pasta + "imagens/%s.jpg" % c.imagem) == OK:
			carta.imagem = c.imagem + ".jpg"
		if carta.texto != "" or carta.has("imagem"):
			lista.append(carta)
	var f := FileAccess.open(pasta + "baralho.json", FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify({"jogo": "Velório de Domingo", "versao": 1, "nome": titulo, "perguntas": perguntas, "respostas": lista}, "\t"))
	f.close()
	return ProjectSettings.globalize_path(pasta).trim_suffix("/")


## A capa: a pergunta e duas respostas do baralho sobre a toalha do velório, em JPEG de menos de 1 MB.
func fazer_capa(titulo: String, perguntas: Array, respostas: Array) -> String:
	var tela := SubViewport.new()
	# Desenha no dobro do tamanho e encolhe no fim, para as bordas saírem lisas.
	tela.size = Vector2i(2048, 2048)
	tela.size_2d_override = Vector2i(1024, 1024)
	tela.size_2d_override_stretch = true
	tela.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(tela)
	var fundo := ColorRect.new()
	fundo.color = Teatro.FUNDO
	fundo.size = Vector2(1024, 1024)
	tela.add_child(fundo)
	# Os raios da lona do circo.
	for i in range(0, 24, 2):
		var raio := Polygon2D.new()
		raio.polygon = PackedVector2Array([Vector2.ZERO, Vector2.from_angle(i * TAU / 24) * 1100, Vector2.from_angle((i + 1) * TAU / 24) * 1100])
		raio.position = Vector2(512, 420)
		raio.color = Color("5c1524")
		tela.add_child(raio)
	var tam := Vector2(350, 490)
	var cartas := []
	for r: Dictionary in respostas.slice(0, 2):
		cartas.append(jogo._face(r, false, tam))
	if not perguntas.is_empty():
		cartas.append(Carta.new("pergunta", tam, jogo._trechos(perguntas[0], [])))
	for i in cartas.size():
		var c: Control = cartas[i]
		var x := i - (cartas.size() - 1) / 2.0
		c.size = tam
		c.pivot_offset = tam / 2
		c.position = Vector2(512 + x * 318, 372 + absf(x) * 34) - tam / 2
		c.rotation = x * 0.10
		tela.add_child(c)
	var placa := PanelContainer.new()
	placa.add_theme_stylebox_override("panel", Placa.nova("vermelho", 34, 1.0))
	placa.position = Vector2(62, 748)
	placa.size = Vector2(900, 214)
	var t: Label = jogo._texto(titulo, 84 if titulo.length() < 18 else 62, Color("f6ecd6"), true)
	t.add_theme_font_override("font", jogo.LETREIRO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.max_lines_visible = 2
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	placa.add_child(t)
	tela.add_child(placa)
	for i in 3:
		await get_tree().process_frame
	tela.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := tela.get_texture().get_image()
	tela.queue_free()
	img.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(SAIDA)
	img.save_jpg(SAIDA + "capa.jpg", 0.88)
	return ProjectSettings.globalize_path(SAIDA + "capa.jpg")


## visivel: 0 todos, 1 só amigos, 2 só eu.
func publicar(titulo: String, texto: String, pesado: bool, visivel: int) -> void:
	if not ligada or subindo:
		return
	subindo = true
	mudou.emit()
	var m: Dictionary = jogo.minhas
	var capa := await fazer_capa(titulo, m.perguntas, m.respostas)
	var pasta := empacotar(titulo, m.perguntas, m.respostas)
	if pasta == "":
		subindo = false
		jogo._avisar("Não consegui gravar o baralho neste computador.")
		mudou.emit()
		return
	var novo: bool = m.oficina.get("id", "") == ""
	ponte.publicar(int(m.oficina.get("id", "0")), pasta, capa, titulo, texto, PackedStringArray(["Pesado" if pesado else "Leve", "Português"]), visivel, "Primeira versão" if novo else "Cartas novas")


# --- Usar -----------------------------------------------------------------------

## Os baralhos que a pessoa assinou: [{id, pasta, nome, perguntas, respostas}]. Sem pasta, a Steam ainda está baixando.
func assinados() -> Array:
	if not ligada:
		return []
	var lista := []
	for x: Dictionary in ponte.assinados():
		var b := ler(x.pasta) if x.pasta != "" else {}
		b.id = str(x.id)
		b.pronto = x.pasta != "" and b.has("perguntas")
		b.baixando = x.pasta == ""
		lista.append(b)
	return lista


## Lê a pasta de um baralho. Ela veio de um desconhecido: nada aqui confia nos nomes nem nos tamanhos.
func ler(pasta: String) -> Dictionary:
	var f := FileAccess.open(pasta.path_join("baralho.json"), FileAccess.READ)
	if f == null or f.get_length() > 2_000_000:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	if not d is Dictionary or not d.get("perguntas") is Array or not d.get("respostas") is Array:
		return {}
	var b := {"nome": str(d.get("nome", "")).left(40), "perguntas": [], "respostas": []}
	for p: Variant in d.perguntas.slice(0, MAX_PERGUNTAS):
		if p is String:
			b.perguntas.append(p)
	var n := 0
	for r: Variant in d.respostas.slice(0, MAX_RESPOSTAS):
		var carta := {"texto": str(r.get("texto", "")) if r is Dictionary else str(r), "imagem": ""}
		var nome: String = str(r.get("imagem", "")).get_file() if r is Dictionary else ""
		if nome != "" and n < MAX_IMAGENS:
			carta.imagem = _foto(pasta.path_join("imagens").path_join(nome))
			n += 1
		if carta.texto != "" or carta.imagem != "":
			b.respostas.append(carta)
	return b


func _foto(arquivo: String) -> String:
	var f := FileAccess.open(arquivo, FileAccess.READ)
	if f == null or f.get_length() > MAX_IMAGEM or f.get_length() < 4:
		return ""
	var bytes := f.get_buffer(f.get_length())
	if bytes[0] != 0xff or bytes[1] != 0xd8:
		return ""
	var c := HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	c.update(bytes)
	var id := c.finish().hex_encode()
	fotos[id] = arquivo
	return id


func usar(b: Dictionary) -> void:
	jogo.rede.enviar({"t": "oficina", "item": b.id, "nome": b.nome, "perguntas": b.perguntas, "respostas": b.respostas})
