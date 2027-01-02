class_name Arquibancada
extends Node3D
## A plateia de verdade: cada pessoa que escreve no chat da live vira alguém com nome, que levanta os braços, ri,
## vaia e joga tomate ou flor. Ocupa os lugares de quem está de enfeite, começando pelos que aparecem melhor.

const TOMATE := preload("res://bonecos/tomate.glb")
const ROSA := preload("res://bonecos/rosa.glb")
const RESPINGO := preload("res://bonecos/respingo.glb")
const FALAS := {"vaia": ["Buuu!", Color("ff8a70")], "aplauso": ["Bravo!", Color("efb62c")], "riso": ["Kkkkk!", Color("f3ead6")]}
const MAX_OBJETOS := 26
const PULO := 1.3
## Quem aparece com o nome o tempo todo. Os outros, só quando reagem.
var com_nome := 0

var fonte: Font
## Onde os gritos são escritos, por cima da cena.
var gritos: Control
## Cada lugar: {t: Transform3D, malha: MultiMesh do enfeite, i: índice nele}.
var lugares := []
var _malhas: Array[MultiMesh] = []
## lugar -> {nome, vulto, i, letreiro, pulo}
var _gente := {}
var _pulando := {}
var _objetos: Array[Node3D] = []


func montar(moldes: Array[Mesh], tintas: Array[ShaderMaterial], candidatos: Array) -> void:
	for v in moldes.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = moldes[v]
		_malhas.append(mm)
		var m := MultiMeshInstance3D.new()
		m.multimesh = mm
		m.material_override = tintas[v]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	# Primeiro os melhores lugares, longe uns dos outros, para os nomes não se atropelarem.
	candidatos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.nota < b.nota)
	for folga in [1.25, 0.85, 0.0]:
		for c in candidatos.duplicate():
			if folga == 0.0 or c.nota < 1.5 and lugares.all(func(l: Dictionary) -> bool: return l.t.origin.distance_to(c.t.origin) > folga):
				lugares.append(c)
				candidatos.erase(c)
		if folga > 0.0:
			com_nome = lugares.size()


## lista: [[lugar, nome, vulto, roupa], ...]
func sentar(lista: Array) -> void:
	var antes := _gente
	_gente = {}
	var por_vulto := _malhas.map(func(_m: MultiMesh) -> Array: return [])
	for p in lista:
		var l := int(p[0])
		if l < lugares.size():
			var v := int(p[2]) % _malhas.size()
			por_vulto[v].append(p)
			_gente[l] = {"nome": str(p[1]), "vulto": v, "roupa": int(p[3]), "i": por_vulto[v].size() - 1}
	for l in antes:
		if not _gente.has(l):
			_enfeite(l, true)
			antes[l].letreiro.queue_free()
			_pulando.erase(l)
	for l in _gente:
		var g: Dictionary = _gente[l]
		if antes.has(l):
			g.letreiro = antes[l].letreiro
		else:
			_enfeite(l, false)
			g.letreiro = _escrever(Color("f1dfb4"), 33)
			g.letreiro.position = lugares[l].t.origin + Vector3(0, 1.14, 0)
			if not antes.is_empty() or lista.size() < 4:
				_pulando[l] = PULO
		g.letreiro.text = g.nome
		g.letreiro.visible = l < com_nome or _pulando.has(l)
	for v in _malhas.size():
		_malhas[v].instance_count = por_vulto[v].size()
		for i in por_vulto[v].size():
			var p: Array = por_vulto[v][i]
			var l := int(p[0])
			_malhas[v].set_instance_transform(i, _pose(l))
			_malhas[v].set_instance_color(i, Color.WHITE)
			_malhas[v].set_instance_custom_data(i, _jeito(l))


## O que o sombreador precisa saber da pessoa: o ritmo, a cor da roupa e quanto os braços estão erguidos.
func _jeito(l: int) -> Color:
	var ergue := sin(clampf(1.0 - _pulando[l] / PULO, 0.0, 1.0) * PI) if _pulando.has(l) else 0.0
	return Color(fposmod(l * 0.618, 1.0), 0.7, (_gente[l].roupa + 0.5) / 6.0, 1.0 + minf(0.99, ergue * 1.3))


func _pose(l: int) -> Transform3D:
	var t: Transform3D = lugares[l].t
	if _pulando.has(l):
		var x: float = 1.0 - _pulando[l] / PULO
		t.origin.y += 0.16 * sin(minf(1.0, x * 1.15) * PI) + 0.05 * absf(sin(x * PI * 4.0))
	return t


## Liga ou desliga o vulto de enfeite daquele lugar.
func _enfeite(l: int, sim: bool) -> void:
	var c: Dictionary = lugares[l]
	c.malha.set_instance_transform(c.i, c.t if sim else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), c.t.origin))


func _escrever(cor: Color, tam: int) -> Label3D:
	var t := Label3D.new()
	t.font = fonte
	t.font_size = tam * 2
	t.pixel_size = 0.0022
	t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	t.modulate = cor
	t.outline_modulate = Color("231425")
	t.outline_size = 22
	t.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# De dentro da arquibancada, o nome de quem está do lado taparia o palco.
	t.visibility_range_begin = 5.0
	add_child(t)
	return t


func _process(delta: float) -> void:
	for l in _pulando.keys():
		_pulando[l] -= delta
		if _pulando[l] <= 0.0:
			_pulando.erase(l)
			if l >= com_nome:
				_gente[l].letreiro.visible = false
		_malhas[_gente[l].vulto].set_instance_transform(_gente[l].i, _pose(l))
		_malhas[_gente[l].vulto].set_instance_custom_data(_gente[l].i, _jeito(l))


## Devolve de onde sai a reação. Quem não tem lugar na arquibancada reage de um canto qualquer.
func _levantar(l: int) -> Vector3:
	if not _gente.has(l):
		return lugares.pick_random().t.origin
	_pulando[l] = PULO
	_gente[l].letreiro.visible = true
	return lugares[l].t.origin


## O grito aparece por cima da cena, senão some atrás das cabeças da mesa.
func falar(l: int, tipo: String) -> void:
	var p := _levantar(l) + Vector3(0, 1.4, 0)
	# Com a plateia inteira gritando, só alguns gritos são escritos.
	if gritos.get_child_count() >= 7:
		return
	var camera := get_viewport().get_camera_3d()
	var t := Label.new()
	t.text = FALAS[tipo][0] if not _gente.has(l) else "%s %s" % [_gente[l].nome + ":", FALAS[tipo][0]]
	t.add_theme_font_override("font", fonte)
	t.add_theme_font_size_override("font_size", 23)
	t.add_theme_color_override("font_color", FALAS[tipo][1])
	t.add_theme_color_override("font_outline_color", Color("231425"))
	t.add_theme_constant_override("outline_size", 9)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gritos.add_child(t)
	t.size = t.get_combined_minimum_size()
	t.pivot_offset = t.size / 2
	# Quem está fora do quadro grita da beirada mais perto. Na tela deitada, a esquerda é da carta de pergunta.
	var tela := gritos.size
	var deitada := tela.x > tela.y
	var onde := Vector2(randf() * tela.x, 0) if camera.is_position_behind(p) else camera.unproject_position(p)
	onde = (onde - t.size / 2 + Vector2(randf_range(-14, 14), randf_range(-8, 8))).clamp(Vector2(222 if deitada else 8, 34 if deitada else 78), Vector2(tela.x - t.size.x - 8, tela.y * 0.45))
	# Dois gritos no mesmo canto não se atropelam: o de depois sai embaixo.
	for vez in 6:
		for g in gritos.get_children():
			if g != t and g.get_rect().grow(3).intersects(Rect2(onde, t.size)):
				onde.y = g.position.y + t.size.y + 4
	t.position = onde
	var w := t.create_tween()
	w.tween_property(t, "scale", Vector2.ONE, 0.18).from(Vector2.ONE * 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	w.parallel().tween_property(t, "rotation", randf_range(-0.10, 0.10), 0.18)
	w.tween_interval(1.2)
	w.tween_property(t, "modulate:a", 0.0, 0.25)
	w.tween_callback(t.queue_free)


## ate: onde cai. normal: para onde a mancha fica virada. quem: nó que carrega a mancha, se bateu em alguém.
func jogar(l: int, tipo: String, ate: Vector3, normal: Vector3, quem: Node3D, ao_bater: Callable) -> void:
	_objetos = _objetos.filter(func(o: Variant) -> bool: return is_instance_valid(o))
	if _objetos.size() >= MAX_OBJETOS:
		_objetos.pop_front().queue_free()
	var de := _levantar(l) + Vector3(0, 0.95, 0)
	var flor := tipo == "flor"
	Som.tocar("voo", 0.35, 0.15)
	var o: Node3D = (ROSA if flor else TOMATE).instantiate()
	o.scale = Vector3.ONE * (1.35 if flor else 1.0)
	add_child(o)
	_objetos.append(o)
	o.position = de
	var giro := Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))
	var alto := 0.55 + de.distance_to(ate) * 0.10
	var t := o.create_tween()
	t.tween_method(func(x: float) -> void:
		o.position = de.lerp(ate, x) + Vector3(0, sin(x * PI) * alto, 0)
		o.rotation = giro * x, 0.0, 1.0, 0.55 + de.distance_to(ate) * 0.07)
	t.tween_callback(func() -> void:
		if ao_bater.is_valid():
			ao_bater.call()
		Som.tocar(tipo, 0.8 if not flor else 0.5, 0.1)
		if not flor:
			_respingar(ate, normal, quem if is_instance_valid(quem) else null)
			o.queue_free()
		else:
			o.rotation = Vector3(-PI / 2 + 0.15, randf() * TAU, 0))
	if flor:
		t.tween_interval(6.0)
		t.tween_property(o, "scale", Vector3.ONE * 0.01, 0.4)
		t.tween_callback(o.queue_free)


func _respingar(onde: Vector3, normal: Vector3, quem: Node3D) -> void:
	var m: Node3D = RESPINGO.instantiate()
	(quem if quem else self).add_child(m)
	_objetos.append(m)
	m.global_position = onde
	var cima := Vector3.UP if absf(normal.y) < 0.9 else Vector3.FORWARD
	m.global_basis = Basis.looking_at(-normal, cima).rotated(normal, randf() * TAU)
	var tam := randf_range(0.85, 1.15) / m.get_parent_node_3d().global_basis.get_scale().x
	m.scale = Vector3.ONE * tam
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3.ONE * tam, 0.16).from(Vector3.ONE * tam * 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(4.5)
	# Escorre antes de sumir.
	t.tween_property(m, "scale", Vector3.ONE * tam * 0.02, 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_callback(m.queue_free)


func limpar() -> void:
	for o in _objetos:
		if is_instance_valid(o):
			o.queue_free()
	_objetos.clear()
