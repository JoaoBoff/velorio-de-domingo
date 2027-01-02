class_name PainelOficina
extends Janela
## Publicar as próprias cartas na oficina da Steam e escolher, entre os baralhos assinados, o da partida.

var publicando := false
var _titulo := ""
var _texto := ""
var _pesado := true
var _visivel := 0
var _barra: ProgressBar


## Com `publicar`, abre para mandar as cartas; sem, para escolher o baralho da sala.
func _init(principal: Control, publicar: bool) -> void:
	super(principal, "Oficina da Steam", 540.0)
	publicando = publicar
	var o: Dictionary = principal.minhas.oficina
	_titulo = o.get("titulo", "")
	_texto = o.get("texto", "")
	_pesado = o.get("pesado", true)
	_visivel = int(o.get("visivel", 0))


func _ready() -> void:
	super()
	Oficina.no.mudou.connect(remontar)


func _process(d: float) -> void:
	super(d)
	if is_instance_valid(_barra) and Oficina.no.subindo:
		_barra.value = Oficina.no.ponte.progresso()


func montar() -> void:
	var of := Oficina.no
	if not of.ligada:
		v.add_child(jogo._texto(of.motivo, 18))
		if of.ponte and Oficina.app() != 0:
			v.add_child(jogo._botao("Tentar de novo", of.tentar))
		return
	if publicando:
		_publicar()
	else:
		_escolher()


func _publicar() -> void:
	var of := Oficina.no
	var m: Dictionary = jogo.minhas
	var n: int = jogo._total_minhas()
	if of.subindo:
		v.add_child(jogo._texto("Mandando o baralho para a Steam...", 18))
		_barra = ProgressBar.new()
		_barra.max_value = 1.0
		_barra.show_percentage = false
		_barra.custom_minimum_size.y = 20
		for e: Array in [["background", Color(0.07, 0.03, 0.05, 0.75)], ["fill", CERVEJA]]:
			var s := StyleBoxFlat.new()
			s.bg_color = e[1]
			s.set_corner_radius_all(8)
			_barra.add_theme_stylebox_override(e[0], s)
		v.add_child(_barra)
		nota("Não fecha o jogo até terminar.")
		return
	if n == 0:
		v.add_child(jogo._texto("Escreve algumas cartas primeiro. Depois, tu publica todas aqui como um baralho.", 18))
		return
	var ja: bool = m.oficina.get("id", "") != ""
	v.add_child(jogo._texto("Manda as tuas %d cartas, com as fotos, como um baralho que qualquer um pode assinar." % n if not ja else "Teu baralho já está na oficina. Aqui tu manda as mudanças.", 17))
	v.add_child(jogo._campo(_titulo, "Nome do baralho", 40, func(t: String) -> void: _titulo = t))
	v.add_child(jogo._campo(_texto, "Uma frase sobre ele", 140, func(t: String) -> void: _texto = t))
	titulinho("O tom das cartas")
	escolha([[false, "Leves"], [true, "Pesadas"]], _pesado, func(x: bool) -> void:
		_pesado = x
		remontar())
	titulinho("Quem pode ver")
	escolha([[0, "Todo mundo"], [1, "Amigos"], [2, "Só eu"]], _visivel, func(x: int) -> void:
		_visivel = x
		remontar())
	v.add_child(jogo._botao("Atualizar na oficina" if ja else "Publicar na oficina", _mandar))
	if ja:
		v.add_child(jogo._botao("Ver a página do baralho", func() -> void: of.abrir(m.oficina.id), false))
	if ja and m.oficina.get("aceitar", false):
		v.add_child(jogo._texto("Falta aceitar o acordo da oficina na página do baralho. Até lá, só tu vê ele.", 17, Color("ffb39a")))
	var l := nota("Ao publicar, tu concorda com os termos da oficina da Steam.")
	l.mouse_filter = MOUSE_FILTER_STOP
	l.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	l.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			OS.shell_open("https://steamcommunity.com/sharedfiles/workshoplegalagreement"))


func _mandar() -> void:
	if _titulo.strip_edges().length() < 3:
		jogo._avisar("Dá um nome ao baralho.")
		return
	jogo.minhas.oficina.merge({"titulo": _titulo.strip_edges(), "texto": _texto.strip_edges(), "pesado": _pesado, "visivel": _visivel}, true)
	jogo._salvar()
	Oficina.no.publicar(_titulo.strip_edges(), _texto.strip_edges(), _pesado, _visivel)


func _escolher() -> void:
	var lista := Oficina.no.assinados()
	v.add_child(jogo._texto("Os baralhos que tu assinou. Só tu precisa assinar: os outros da mesa recebem as cartas pelo jogo." if not lista.is_empty() else "Tu ainda não assinou nenhum baralho. Abre a oficina, escolhe um e clica em Inscrever-se.", 17))
	for b: Dictionary in lista:
		var botao: Button = jogo._botao("Usar", func() -> void:
			Oficina.no.usar(b)
			queue_free(), true, b.pronto)
		v.add_child(jogo._linha_de_papel(b.nome if b.get("nome", "") != "" else "Baralho %s" % b.id, "A Steam ainda está baixando." if b.baixando else (jogo._quantas({"perguntas": b.perguntas.size(), "respostas": b.respostas.size()}) if b.pronto else "Este não abre: o arquivo está com defeito."), [botao]))
	v.add_child(jogo._botao("Abrir a oficina", Oficina.no.abrir_oficina, lista.is_empty()))
	v.add_child(jogo._botao("Procurar de novo", remontar, false))
