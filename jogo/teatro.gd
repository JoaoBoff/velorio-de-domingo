class_name Teatro
## A luz do guia Mamulengo (arte/mamulengo/ESTILO.md, "Luz na engine"): principal quente, contraluz
## laranja e preenchimento azulado. As forças do guia são de three.js, e aqui entram divididas por pi.

const FUNDO := Color("231425")


static func montar(pai: Node3D) -> DirectionalLight3D:
	var a := Environment.new()
	a.background_mode = Environment.BG_COLOR
	a.background_color = FUNDO
	var ceu := Sky.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://sombreadores/sala.gdshader")
	ceu.sky_material = m
	ceu.radiance_size = Sky.RADIANCE_SIZE_128
	ceu.process_mode = Sky.PROCESS_MODE_QUALITY
	a.sky = ceu
	a.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	a.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	a.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var w := WorldEnvironment.new()
	w.environment = a
	pai.add_child(w)
	var principal := _luz(pai, "ffeedd", 2.4, Vector3(-3, 5, 4))
	_luz(pai, "ffb36b", 1.4, Vector3(3, 2.5, -3))
	_luz(pai, "9db4ff", 0.7, Vector3(4, 1.5, 2))
	principal.shadow_enabled = true
	principal.shadow_blur = 1.6
	principal.shadow_bias = 0.05
	principal.shadow_opacity = 0.85
	principal.shadow_normal_bias = 1.6
	principal.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	principal.directional_shadow_max_distance = 9.0
	return principal


static func _luz(pai: Node3D, cor: String, forca: float, de: Vector3) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	pai.add_child(l)
	l.look_at_from_position(de, Vector3.ZERO)
	l.light_color = Color(cor)
	l.light_energy = forca / PI
	# O brilho direto do Godot sai mais forte que o do guia, e madeira pintada não pode virar plástico.
	l.light_specular = 0.6
	return l
