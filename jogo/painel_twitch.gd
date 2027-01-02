class_name PainelTwitch
extends Janela
## Liga a sala a um canal da Twitch. A plateia é o chat: vota, reage e pede para jogar, sem instalar nada.

const COMANDOS := [
	["A, B ou C", "vota na próxima regra"], ["1, 2, 3...", "escolhe a melhor resposta"],
	["!tomate  !flor  !vaia", "joga na mesa"], ["!palmas  !riso", "reage"], ["!jogar", "entra na fila para jogar"],
]

var _canal := ""
## O código que a Twitch pede no login, ou {} quando não há login em andamento.
var _login := {}


func _init(principal: Control) -> void:
	super(principal, "Plateia da Twitch", 540.0)
	_canal = principal.minhas.twitch.get("canal", "")


func chegou(m: Dictionary) -> void:
	_login = m if m.has("codigo") else {}
	if m.has("erro"):
		jogo._avisar(m.erro)
	remontar()


func montar() -> void:
	var p: Dictionary = jogo.plateia
	var dono: bool = jogo.estado.get("eu") == jogo.estado.get("dono")
	if p.get("canal") == null or p.canal == "":
		if dono:
			_ligar()
		else:
			v.add_child(jogo._texto("Quem criou a sala pode ligar um canal da Twitch. Aí o chat da live vira a plateia.", 17))
		return
	var n := int(p.total)
	v.add_child(jogo._texto("Ligado em twitch.tv/%s. %s" % [p.nome, "Ninguém apareceu ainda." if n == 0 else ("1 pessoa na plateia." if n == 1 else "%d pessoas na plateia." % n)], 18))
	if dono:
		_fila(p.get("fila", []))
		if p.conta:
			titulinho("Enquete da Twitch")
			escolha([[true, "Ligada"], [false, "Desligada"]], p.enquete, func(x: bool) -> void: jogo.rede.enviar({"t": "twitch", "enquete": x}))
			nota("A votação da próxima regra também abre como enquete oficial, por cima do vídeo. A Twitch só deixa em canal afiliado ou parceiro.")
	titulinho("O que o chat pode escrever")
	for c: Array in COMANDOS:
		var l: HBoxContainer = jogo._linha(10)
		var a: Label = jogo._texto(c[0], 17, PAPEL, true)
		a.size_flags_stretch_ratio = 0.9
		a.size_flags_horizontal = SIZE_EXPAND_FILL
		var b: Label = jogo._texto(c[1], 17, CLARO)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		l.add_child(a)
		l.add_child(b)
		v.add_child(l)
	_palco()
	if dono:
		v.add_child(jogo._botao("Desligar a Twitch", func() -> void: jogo.rede.enviar({"t": "twitch", "sair": true}), false))
		if p.conta:
			v.add_child(jogo._botao("Sair da minha conta", func() -> void:
				jogo.rede.enviar({"t": "twitch", "sair": true, "chave": jogo.minhas.twitch.get("chave", "")})
				jogo.minhas.twitch.erase("chave")
				jogo._salvar(), false))


func _ligar() -> void:
	v.add_child(jogo._texto("Quem assiste à tua live vira a plateia e joga pelo chat: vota na próxima regra, escolhe a favorita, joga tomate e pede para subir ao palco. De graça e sem instalar nada.", 17))
	if not _login.is_empty():
		titulinho("Autoriza na Twitch")
		v.add_child(jogo._texto("Abre a página, confere este código e autoriza:", 17))
		var c: Label = jogo._texto(_login.codigo, 44, PAPEL, true)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c)
		v.add_child(jogo._botao("Abrir a Twitch", func() -> void: OS.shell_open(_login.url)))
		nota("Depois de autorizar, volta para cá. O jogo percebe sozinho.")
		return
	titulinho("Só com o nome do canal")
	var l: HBoxContainer = jogo._linha()
	var campo: LineEdit = jogo._campo(_canal, "Nome do canal", 60, func(t: String) -> void: _canal = t)
	campo.size_flags_horizontal = SIZE_EXPAND_FILL
	campo.text_submitted.connect(func(_t: String) -> void: _mandar())
	l.add_child(campo)
	l.add_child(jogo._botao("Ligar", _mandar))
	v.add_child(l)
	nota("O jogo lê o chat e mais nada. Não precisa de senha.")
	if jogo.tem_conta:
		titulinho("Com a tua conta")
		v.add_child(jogo._texto("O jogo também avisa no chat quando é hora de votar e pode abrir a enquete oficial da Twitch.", 17))
		if jogo.minhas.twitch.get("chave", "") != "":
			v.add_child(jogo._botao("Ligar com a minha conta", func() -> void: jogo.rede.enviar({"t": "twitch", "chave": jogo.minhas.twitch.chave}), false))
		else:
			v.add_child(jogo._botao("Entrar com a Twitch", func() -> void: jogo.rede.enviar({"t": "twitch", "entrar": true}), false))


func _mandar() -> void:
	if _canal.strip_edges() == "":
		jogo._avisar("Escreve o nome do canal.")
		return
	jogo.minhas.twitch.canal = _canal.strip_edges()
	jogo._salvar()
	jogo.rede.enviar({"t": "twitch", "canal": _canal})
	jogo._avisar("Procurando o canal na Twitch...")


## Quem pediu para jogar. Com a mesa cheia, entra no lugar de um robô.
func _fila(fila: Array) -> void:
	titulinho("Querem jogar")
	if fila.is_empty():
		nota("Ninguém na fila. Quem quiser abre o jogo, toca em \"Entrar pela live\" e escreve a senha no chat.")
	for x: Array in fila.slice(0, 20):
		var l: HBoxContainer = jogo._linha(10)
		var nome: Label = jogo._texto(x[1], 20, PAPEL, true)
		nome.size_flags_horizontal = SIZE_EXPAND_FILL
		nome.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(nome)
		l.add_child(jogo._botao("Chamar", func() -> void: jogo.rede.enviar({"t": "chamar", "id": x[0]})))
		v.add_child(l)


func _palco() -> void:
	titulinho("O que mostrar na live")
	v.add_child(jogo._texto("A tela de palco mostra a mesa, a votação e os comandos, e nunca a mão de ninguém. No OBS, usa o endereço dela como navegador.", 17))
	var endereco := "%s/?palco=%s" % [jogo.rede.url_http(), jogo.estado.codigo]
	var l: HBoxContainer = jogo._linha()
	for b: Button in [jogo._botao("Copiar endereço", func() -> void:
			DisplayServer.clipboard_set(endereco)
			jogo._avisar("Endereço da tela de palco copiado."), false), jogo._botao("Abrir", func() -> void: OS.shell_open(endereco), false)]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		l.add_child(b)
	v.add_child(l)
