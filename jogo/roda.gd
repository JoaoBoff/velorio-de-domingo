class_name RodaDaSorte
extends Node3D
## A roleta de madeira, que desce da lona pendurada em cordas. A armação e a roda vêm do código do pacote
## (arte/mamulengo/modelos/jogo/cenario.py); as fatias mudam com as regras da sala e são pintadas aqui.
## O eixo fica na origem e a frente é +Z.

const TINTAS := preload("res://modelos/roleta_cor.jpg")
const RELEVO := preload("res://modelos/roleta_normal.jpg")
const LADO := 1536
## Raio das fatias no modelo, antes da escala.
const RAIO := 1.91 * 0.36
const TINTA := Color("231a1c")
const CREME := Color("f1dfb4")

var pronta := false
var _roda: Node3D
var _fatias: ShaderMaterial
var _tela: SubViewport
var _regras := []


func _ready() -> void:
	visible = false
	scale = Vector3.ONE * Boneco.ESCALA
	var armacao: PackedScene = await Figuras.peca("roleta", self)
	if not armacao or not is_inside_tree():
		return
	var roda: PackedScene = await Figuras.peca("roda", self)
	if not roda or not is_inside_tree():
		return
	add_child(armacao.instantiate())
	_roda = roda.instantiate()
	add_child(_roda)
	_fatias = ShaderMaterial.new()
	_fatias.shader = preload("res://sombreadores/fatias.gdshader")
	_fatias.set_shader_parameter("tintas", TINTAS)
	_fatias.set_shader_parameter("relevo", RELEVO)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * RAIO * 2.0
	var disco := MeshInstance3D.new()
	disco.mesh = q
	disco.material_override = _fatias
	disco.position.z = 0.004
	_roda.add_child(disco)
	pronta = true
	if not _regras.is_empty():
		pintar(_regras)


## Ângulo da roda, no sentido em que ela gira na tela. Com 0, a emenda da primeira fatia fica na seta.
func girar(angulo: float) -> void:
	if pronta:
		_roda.rotation.z = -angulo


func parar(qual: int, forca: float) -> void:
	if pronta:
		_fatias.set_shader_parameter("sorteada", qual)
		_fatias.set_shader_parameter("parada", forca)


func pintar(regras: Array) -> void:
	var mesma := _regras == regras and _tela != null
	_regras = regras
	if not pronta or mesma:
		return
	_fatias.set_shader_parameter("fatias", regras.size())
	if _tela:
		_tela.queue_free()
	_tela = SubViewport.new()
	_tela.size = Vector2i(LADO, LADO)
	_tela.transparent_bg = true
	_tela.disable_3d = true
	_tela.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Control.new()
	c.draw.connect(_escrever.bind(c))
	_tela.add_child(c)
	add_child(_tela)
	var minha := _tela
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if minha != _tela:
		return
	# Com versões menores da imagem, a letra não cintila de longe.
	var img := _tela.get_texture().get_image()
	img.generate_mipmaps()
	_fatias.set_shader_parameter("nomes", ImageTexture.create_from_image(img))


func _escrever(c: Control) -> void:
	var n := _regras.size()
	var meio := Vector2.ONE * LADO / 2.0
	const DE := 0.335 * LADO / 2.0
	const ATE := 0.93 * LADO / 2.0
	for i in n:
		var nome: String = _regras[i].nome
		var q := 2 if i == n - 1 and i % 4 == 0 and i > 0 else i % 4
		var tam := clampi(900 / n, 78, 130)
		while tam > 20 and (Carta.FONTE.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > ATE - DE or tam * 1.05 > DE * 1.45 * TAU / n):
			tam -= 2
		var w := Carta.FONTE.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		# Um pouco torto, como letreiro pintado à mão.
		c.draw_set_transform(meio, -PI / 2 + (i + 0.5) * TAU / n + sin(i * 5.0) * 0.012)
		c.draw_string(Carta.FONTE, Vector2(ATE - w, tam * 0.33), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, CREME if q % 2 == 0 else TINTA)
