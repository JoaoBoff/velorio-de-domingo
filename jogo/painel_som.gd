class_name PainelSom
extends Janela
## Som e voz: os volumes do jogo, o microfone e o volume de cada pessoa da mesa. Tudo fica guardado no aparelho.

var _mic: Regua
var _erro: Label
var _vistos := []
var _trocando := false
var _ouvir: Button


func _init(principal: Control) -> void:
	super(principal, "Som e voz", 520.0 if principal.retrato else 900.0)


func _ready() -> void:
	super()
	tree_exiting.connect(func() -> void: Voz.no.testar(false))


func _process(d: float) -> void:
	super(d)
	if _vistos != _situacao():
		remontar()
	if is_instance_valid(_mic):
		_mic.luz = clampf(sqrt(Voz.no.nivel) * 1.6, 0, 1) if Voz.no.ligado else 0.0
	if is_instance_valid(_erro):
		_erro.text = Voz.no.erro
		_erro.visible = Voz.no.erro != ""


## O que muda a montagem do painel. Mexer numa régua não entra, senão ela sairia da mão.
func _situacao() -> Array:
	return [Voz.no.aparelhos(), _gente().map(func(j: Dictionary) -> int: return int(j.id)), jogo.retrato]


func _gente() -> Array:
	return jogo.estado.get("jogadores", []).filter(func(j: Dictionary) -> bool: return not j.robo and j.id != jogo.estado.eu)


func montar() -> void:
	_vistos = _situacao()
	var tudo := v
	var lados: BoxContainer = jogo._coluna(12) if jogo.retrato else jogo._linha(32)
	v.add_child(lados)
	var colunas: Array = [jogo._coluna(12), jogo._coluna(12)]
	for c: Control in colunas:
		lados.add_child(c)
	v = colunas[0]
	v.add_child(jogo._botao("Ligar o som" if Som.calado else "Deixar tudo mudo", func() -> void:
		jogo.minhas.som = 2.0 if Som.calado else 0.0
		jogo._salvar()
		jogo._ajustar_som()
		remontar(), Som.calado))
	for c: Array in [["geral", "Geral"], ["musica", "Música"], ["efeitos", "Efeitos"], ["vozes", "Vozes"]]:
		regua(c[1], Som.volumes[c[0]], 1.0, func(x: float) -> void:
			jogo.minhas.volumes[c[0]] = x
			jogo._salvar_logo()
			jogo._ajustar_som()
			if c[0] in ["geral", "efeitos"]:
				Som.tocar("carta_joga"))
	if Voz.existe():
		_pessoas()
		v = colunas[1]
		_microfone()
	v = tudo


func _microfone() -> void:
	var voz := Voz.no
	titulinho("Teu microfone")
	var toque := DisplayServer.is_touchscreen_available()
	escolha([["tecla", "Segurar para falar" if toque else "Segurar V"], ["aberto", "Sempre aberto"], ["desligado", "Desligado"]], voz.modo, func(m: String) -> void:
		voz.por_modo(m)
		jogo.minhas.voz.modo = m
		jogo._salvar()
		remontar())
	nota({
		"tecla": "Segura o botão do microfone enquanto fala." if toque else "Segura a tecla V, ou o botão do microfone, enquanto fala.",
		"aberto": "A mesa te ouve quando tu fala. Toca no botão do microfone para ficar mudo. Com fone de ouvido fica melhor.",
		"desligado": "Ninguém te ouve, mas tu ouve a mesa.",
	}[voz.modo])
	if voz.modo == "desligado":
		return
	_erro = jogo._texto("", 16, Color("ffb39a"))
	_erro.visible = false
	v.add_child(_erro)
	_mic = regua("Volume", voz.ganho, 2.0, func(x: float) -> void:
		voz.ganho = x
		voz._captar()
		jogo.minhas.voz.ganho = x
		jogo._salvar_logo())
	_ouvir = jogo._botao("Parar o teste" if voz.testando() else "Testar: me ouvir", func() -> void:
		voz.testar(not voz.testando(), true)
		remontar(), false)
	v.add_child(_ouvir)
	if voz.testando():
		nota("Fala alguma coisa. O verde na régua é a tua voz, e a mesa não está ouvindo.")
	var lista := voz.aparelhos()
	var atual: String = lista.filter(func(a: Array) -> bool: return a[0] == voz.aparelho).map(func(a: Array) -> String: return a[1]).front() if lista.any(func(a: Array) -> bool: return a[0] == voz.aparelho) else "O padrão do aparelho"
	var abre: Button = jogo._botao("Trocar microfone" if not _trocando else "Qual microfone?", func() -> void:
		_trocando = not _trocando
		remontar(), false)
	v.add_child(abre)
	if not _trocando:
		nota("Usando: %s" % atual)
		return
	for a: Array in lista:
		var b: Button = jogo._botao(a[1], func() -> void:
			voz.por_aparelho(a[0])
			jogo.minhas.voz.aparelho = a[0]
			jogo._salvar()
			_trocando = false
			remontar(), false)
		jogo._vestir(b, "azul" if a[0] == voz.aparelho else "creme")
		b.add_theme_font_size_override("font_size", 16)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(b)
	if OS.has_feature("web") and not voz.ligado:
		nota("O navegador só mostra os nomes depois que tu libera o microfone. Toca em testar primeiro.")


func _pessoas() -> void:
	titulinho("Volume de cada pessoa")
	var gente := _gente()
	if gente.is_empty():
		nota("Quando alguém entrar na sala, o volume da pessoa aparece aqui.")
	for j: Dictionary in gente:
		regua(j.nome, Voz.no.volumes.get(int(j.id), 1.0), 2.0, func(x: float) -> void:
			Voz.no.regular(int(j.id), x)
			jogo.minhas.pessoas[j.nome] = x
			jogo._salvar_logo())
	if not gente.is_empty():
		nota("Cada régua muda só aquela pessoa, e só para ti. No zero, ela fica muda.")
