class_name PainelFila
extends Janela
## Para quem assiste à live e quer jogar: diz o canal, ganha uma senha e escreve ela no chat.
## É assim que o jogo sabe que a pessoa é mesmo aquela do chat.

var _canal := ""
var _situacao := {}


func _init(principal: Control) -> void:
	super(principal, "Entrar pela live", 440.0)


func _ready() -> void:
	super()
	tree_exiting.connect(func() -> void:
		if jogo.rede.retomada.get("t") == "fila":
			jogo.rede.retomada = {}
			jogo.rede.enviar({"t": "fila", "sair": true}))


func chegou(m: Dictionary) -> void:
	_situacao = {} if m.has("acabou") else m
	if m.has("acabou"):
		jogo.rede.retomada = {}
		jogo._avisar("A live desligou o jogo.")
	remontar()


func montar() -> void:
	if _situacao.has("posicao"):
		v.add_child(jogo._texto("Teu lugar na fila de %s:" % _situacao.canal, 18))
		_grande(str(int(_situacao.posicao)))
		nota("Deixa esta tela aberta. Quando te chamarem, tu senta na mesa.")
	elif _situacao.has("senha"):
		v.add_child(jogo._texto("Escreve isto no chat de %s:" % _situacao.canal, 18))
		_grande("!jogar %s" % _situacao.senha)
		v.add_child(jogo._botao("Copiar", func() -> void:
			DisplayServer.clipboard_set("!jogar %s" % _situacao.senha)
			jogo._avisar("Copiado. Cola no chat da live.")))
		nota("Assim o jogo sabe que tu é tu. Depois, deixa esta tela aberta.")
	else:
		v.add_child(jogo._texto("Está vendo alguém jogar na Twitch? Diz o canal e entra na fila. Não precisa ter o jogo.", 17))
		var l: HBoxContainer = jogo._linha()
		var campo: LineEdit = jogo._campo(_canal, "Nome do canal", 60, func(t: String) -> void: _canal = t)
		campo.size_flags_horizontal = SIZE_EXPAND_FILL
		campo.text_submitted.connect(func(_t: String) -> void: _pedir())
		l.add_child(campo)
		l.add_child(jogo._botao("Entrar", _pedir))
		v.add_child(l)


func _pedir() -> void:
	if _canal.strip_edges() == "":
		jogo._avisar("Escreve o nome do canal.")
		return
	jogo.rede.retomada = {"t": "fila", "canal": _canal}
	jogo.rede.enviar(jogo.rede.retomada)


func _grande(t: String) -> void:
	var c: Label = jogo._texto(t, 44, PAPEL, true)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
