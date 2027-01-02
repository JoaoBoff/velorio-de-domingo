extends SceneTree
## O retrato de cada boneco, para o painel de escolher personagem. Usa o modelo do pacote, na luz do guia.
## Uso: godot --path jogo --rendering-driver opengl3 --fixed-fps 60 -s ../arte/retratos.gd   (precisa de tela; serve o xvfb-run)

const LADO := 360


func _initialize() -> void:
	_fazer()


func _fazer() -> void:
	await process_frame
	for i in Figuras.TODAS.size():
		var v := SubViewport.new()
		v.own_world_3d = true
		v.transparent_bg = true
		v.size = Vector2i.ONE * LADO * 2
		v.msaa_3d = Viewport.MSAA_4X
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(v)
		var palco := Node3D.new()
		v.add_child(palco)
		Teatro.montar(palco)
		var b := Boneco.new(i)
		b.nova_carta = func() -> Node3D: return Node3D.new()
		b.rotation.y = PI - 0.32
		palco.add_child(b)
		var c := Camera3D.new()
		palco.add_child(c)
		c.fov = 17
		var alto: float = (Boneco.ASSENTO + Figuras.TODAS[i].alto) * Boneco.ESCALA
		# Do peito para cima, com o chapéu inteiro.
		var meio := Vector3(0, (alto + 0.80) / 2, 0)
		c.look_at_from_position(meio + Vector3(0, 0.12, (alto - 0.80) * 0.5 / tan(deg_to_rad(8.5)) * 1.10 + 0.3), meio)
		# Só desenha no fim. Precisa do --fixed-fps.
		RenderingServer.render_loop_enabled = false
		for q in 70:
			await process_frame
		RenderingServer.render_loop_enabled = true
		for q in 3:
			await process_frame
		var foto := v.get_texture().get_image()
		foto.resize(LADO, LADO, Image.INTERPOLATE_LANCZOS)
		foto.save_webp("res://retratos/%s.webp" % Figuras.TODAS[i].arquivo, true, 0.86)
		v.queue_free()
	quit()
