class_name PainelGestos
extends Janela
## Os gestos do boneco, para quem está sem teclado ou esqueceu os números.


func _init(principal: Control) -> void:
	super(principal, "Gestos", 440.0)


func montar() -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.size_flags_horizontal = SIZE_EXPAND_FILL
	var toque := DisplayServer.is_touchscreen_available()
	for i in Gestos.TODOS.size():
		var b: Button = jogo._botao(Gestos.TODOS[i].nome if toque else "%d  %s" % [i + 1, Gestos.TODOS[i].nome], func() -> void:
			jogo._fazer_gesto(i)
			queue_free(), false)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 17)
		g.add_child(b)
	v.add_child(g)
	nota("Todo mundo da mesa vê. Para apontar, toca em quem tu quiser. Arrasta a cena para olhar em volta." if toque else "Durante a partida, é só apertar o número. Segura o 4 e mexe o mouse para apontar. C troca a câmera, e o botão direito olha em volta.")
