@tool
extends EditorScenePostImport
## Os modelos do pacote Mamulengo entram como vieram. Aqui só se escolhe como as texturas são
## guardadas (WebP, para o jogo não pesar no navegador) e quais animações repetem.

func _post_import(cena: Node) -> Object:
	for a: AnimationPlayer in cena.find_children("*", "AnimationPlayer", true, false):
		for nome in ["parado", "falando"]:
			if a.has_animation(nome):
				a.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	for m: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat: BaseMaterial3D = m.mesh.surface_get_material(i)
			mat.albedo_texture = _guardar(mat.albedo_texture, 2048, 0.80)
			mat.normal_texture = _guardar(mat.normal_texture, 1024, 0.85)
			var orm := _guardar(mat.roughness_texture, 1024, 0.80)
			mat.roughness_texture = orm
			mat.metallic_texture = orm
			mat.ao_texture = orm
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return cena


func _guardar(t: Texture2D, lado: int, qualidade: float) -> PortableCompressedTexture2D:
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	if img.get_width() > lado:
		img.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var p := PortableCompressedTexture2D.new()
	p.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, qualidade)
	return p
