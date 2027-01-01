class_name Cartaz
extends Control
## A imagem da noite para mandar no grupo: o pódio, quem ganhou e as melhores respostas.
## Mostra como ficou e só depois manda, porque o navegador exige um toque para compartilhar.

const TAM := Vector2(1080, 1350)
const CREME := Color("f1dfb4")
const TINTA := Color("231a1c")
const LETREIRO := Color("9e1f1a")

var jogo: Control
var titulo: String
var ordem: Array
var melhores: Array
var _jpg := PackedByteArray()
var _vista: TextureRect
var _mandar: Button


func _init(principal: Control, frase: String, jogadores: Array, piadas: Array) -> void:
	jogo = principal
	titulo = frase
	ordem = jogadores
	melhores = piadas


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var fundo := ColorRect.new()
	fundo.color = Color(Teatro.FUNDO.darkened(0.3), 0.93)
	fundo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fundo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fundo)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 16)
	add_child(m)
	var v: VBoxContainer = jogo._coluna(12)
	m.add_child(v)
	_vista = TextureRect.new()
	_vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vista.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_vista.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_vista.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_vista)
	var l: HBoxContainer = jogo._linha(10)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(l)
	l.add_child(jogo._botao("Voltar", queue_free, false))
	_mandar = jogo._botao("Mandar" if _e_celular() else "Baixar imagem", _enviar, true, false)
	l.add_child(_mandar)
	_revelar()


func _e_celular() -> bool:
	return OS.has_feature("web") and JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches && !!navigator.canShare")


func _revelar() -> void:
	var tela := SubViewport.new()
	tela.size = Vector2i(TAM)
	tela.msaa_3d = Viewport.MSAA_4X
	tela.world_3d = get_viewport().world_3d
	tela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(tela)
	var camera := Camera3D.new()
	tela.add_child(camera)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 28.5
	camera.look_at_from_position(Vector3(0, 1.75, 6.9), Vector3(0, 1.0, -0.4))
	camera.v_offset = -0.50
	var papel := Control.new()
	papel.size = TAM
	tela.add_child(papel)
	_montar(papel, camera)
	# As fotos das cartas podem estar chegando.
	for i in 90:
		await get_tree().process_frame
		if i > 4 and jogo._esperando.is_empty():
			break
	await RenderingServer.frame_post_draw
	var img := tela.get_texture().get_image()
	tela.queue_free()
	img.convert(Image.FORMAT_RGB8)
	_jpg = img.save_jpg_to_buffer(0.92)
	img.generate_mipmaps()
	_vista.texture = ImageTexture.create_from_image(img)
	_mandar.disabled = false


func _montar(papel: Control, camera: Camera3D) -> void:
	# O pé do cartaz escurece para as cartas aparecerem.
	var sombra := Control.new()
	sombra.size = TAM
	sombra.draw.connect(func() -> void:
		var c := Teatro.FUNDO.darkened(0.25)
		var y := 700.0
		sombra.draw_polygon([Vector2(0, y), Vector2(TAM.x, y), Vector2(TAM.x, y + 200), Vector2(0, y + 200)], [Color(c, 0), Color(c, 0), Color(c, 0.94), Color(c, 0.94)])
		sombra.draw_rect(Rect2(0, y + 200, TAM.x, TAM.y), Color(c, 0.94)))
	papel.add_child(sombra)
	_letra(papel, "Velório de Domingo", 50, CREME, Vector2(TAM.x / 2, 56), false)
	_letra(papel, titulo, 62, LETREIRO, Vector2(TAM.x / 2, 138), true)
	for i in mini(3, ordem.size()):
		var p: Dictionary = jogo.mesa._pessoas.get(int(ordem[i].id), {})
		if p.is_empty():
			continue
		var onde := camera.unproject_position(p.no.position + Vector3(0, -0.02, 0.62))
		_letra(papel, "%s  %d" % [ordem[i].nome, int(ordem[i].pontos)], 32, TINTA, onde, true)
	_letra(papel, "As melhores respostas da noite", 38, CREME, Vector2(TAM.x / 2, 885), false)
	var grupos := melhores.map(func(g: Dictionary) -> Array: return [g, g.cartas.size() + 1 if jogo._piada(g, Vector2(9, 12)).size() > 1 else 1])
	var quantas := 0
	for g in grupos:
		quantas += g[1]
	# Cartas do maior tamanho que cabe lado a lado.
	while quantas > 5 and grupos.size() > 1:
		quantas -= grupos.pop_back()[1]
	var larg := minf(262.0, (TAM.x - 90.0) / maxf(quantas, 1) - 28.0)
	var x := (TAM.x - quantas * (larg + 28.0) + 28.0) / 2
	for g in grupos:
		var de := x
		for c: Carta in jogo._piada(g[0], Vector2(larg, larg * 1.4)):
			c.position = Vector2(x, 930 + (367 - larg * 1.4) / 2)
			c.rotation = sin(x) * 0.02
			c.pivot_offset = c.size / 2
			papel.add_child(c)
			x += larg + 28.0
		_letra(papel, g[0].autor, 28, TINTA, Vector2((de + x - 28.0) / 2, 1312), true)


## Letreiro do pacote: Zilla Slab, com ou sem a placa creme.
func _letra(pai: Control, texto: String, tam: int, cor: Color, centro: Vector2, placa: bool) -> void:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", Carta.FONTE)
	while tam > 16 and Carta.FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > TAM.x - 120:
		tam -= 2
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	if placa:
		var s := Recorte.novo(CREME, 10, tam * 0.16, 1.6, 0.4)
		s.contorno = TINTA
		s.grossura = 4.0
		s.content_margin_left = tam * 0.5
		s.content_margin_right = tam * 0.5
		l.add_theme_stylebox_override("normal", s)
	else:
		l.add_theme_color_override("font_outline_color", TINTA)
		l.add_theme_constant_override("outline_size", int(tam * 0.3))
	pai.add_child(l)
	l.size = l.get_minimum_size()
	l.position = centro - l.size / 2


func _enviar() -> void:
	if not OS.has_feature("web"):
		var caminho := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join("velorio-de-domingo.jpg")
		var f := FileAccess.open(caminho, FileAccess.WRITE)
		if f:
			f.store_buffer(_jpg)
		jogo._avisar("Imagem salva em %s" % caminho if f else "Não deu para salvar a imagem.")
		return
	if not _e_celular():
		JavaScriptBridge.download_buffer(_jpg, "velorio-de-domingo.jpg", "image/jpeg")
		return
	# Se o aparelho não aceita compartilhar, a imagem é baixada.
	JavaScriptBridge.eval("""(async (b64) => {
		const f = new File([Uint8Array.from(atob(b64), (c) => c.charCodeAt(0))], 'velorio-de-domingo.jpg', { type: 'image/jpeg' });
		try {
			if (navigator.canShare({ files: [f] })) return await navigator.share({ files: [f] });
		} catch (e) { if (e.name === 'AbortError') return; }
		const a = document.createElement('a');
		a.href = URL.createObjectURL(f); a.download = f.name; a.click();
		setTimeout(() => URL.revokeObjectURL(a.href), 10000);
	})('%s')""" % Marshalls.raw_to_base64(_jpg))
