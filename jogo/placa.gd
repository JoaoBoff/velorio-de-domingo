class_name Placa
extends StyleBox
## As peças dos menus, feitas com o kit do pacote (arte/mamulengo/interface): madeira pintada, papel de cordel
## e a tampa de caixão dos painéis. As quinas ficam como são e o miolo estica.

## Lado da quina em cada imagem, em pixels dela. As imagens têm o dobro do tamanho da tela.
const QUINAS := {"painel": 84, "creme": 40, "vermelho": 40, "azul": 40, "gasto": 40, "campo": 40, "papel": 30, "preto": 44}
const IMAGENS := {
	"painel": preload("res://interface/painel.png"), "creme": preload("res://interface/creme.png"),
	"vermelho": preload("res://interface/vermelho.png"), "azul": preload("res://interface/azul.png"),
	"gasto": preload("res://interface/gasto.png"), "campo": preload("res://interface/campo.png"),
	"papel": preload("res://interface/papel.png"), "preto": preload("res://interface/preto.png"),
}

var peca := "creme"
var escala := 0.5
var tom := Color.WHITE
var sombra := 0.45
## Quanto a peça desce, para o botão afundar.
var desce := 0.0


static func nova(qual: String, margem := 12.0, tamanho := 0.5, forca_sombra := 0.45) -> Placa:
	var s := Placa.new()
	s.peca = qual
	s.escala = tamanho
	s.sombra = forca_sombra
	s.set_content_margin_all(margem)
	return s


func _draw(destino: RID, rect: Rect2) -> void:
	if rect.size.x < 4 or rect.size.y < 4:
		return
	if sombra > 0.0:
		for i in 3:
			_pintar(destino, Rect2(rect.position + Vector2(1.0, 1.5 + i * 1.5), rect.size), Color(0.05, 0.02, 0.05, sombra / 2.0))
	_pintar(destino, Rect2(rect.position + Vector2(0, desce), rect.size), tom)


func _pintar(destino: RID, rect: Rect2, cor: Color) -> void:
	var t: Texture2D = IMAGENS[peca]
	var q := float(QUINAS[peca])
	# Peça mais baixa que as duas quinas: elas encolhem juntas.
	var lado := minf(q * escala, minf(rect.size.x, rect.size.y) / 2.0)
	var dx := [rect.position.x, rect.position.x + lado, rect.end.x - lado, rect.end.x]
	var dy := [rect.position.y, rect.position.y + lado, rect.end.y - lado, rect.end.y]
	var tam := t.get_size()
	var ox := [[0.0, q], _miolo(tam.x, q, dx[2] - dx[1]), [tam.x - q, tam.x]]
	var oy := [[0.0, q], _miolo(tam.y, q, dy[2] - dy[1]), [tam.y - q, tam.y]]
	for j in 3:
		for i in 3:
			var r := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if r.size.x > 0.0 and r.size.y > 0.0:
				RenderingServer.canvas_item_add_texture_rect_region(destino, r, t.get_rid(), Rect2(ox[i][0], oy[j][0], ox[i][1] - ox[i][0], oy[j][1] - oy[j][0]), cor)


## Numa peça menor que a imagem, o miolo é cortado, e não espremido: a pincelada mantém o tamanho.
func _miolo(inteiro: float, q: float, destino: float) -> Array:
	return [q, minf(inteiro - q, q + destino / escala)]
