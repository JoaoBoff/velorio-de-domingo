class_name Relogio
extends Control
## Segundos que faltam para a jogada, com um disco que vai se esvaziando.

const LADO := 46.0
const PRESSA := 5
const TINTA := Color("231a1c")
const PAPEL := Color("f6ecd6")
const CERVEJA := Color("efb62c")
const BRASA := Color("c1362c")
const FONTE := preload("res://fontes/zilla-slab.woff2")

var prazo: int
## O tempo inteiro da jogada, em ms.
var total: float


func _init(ate: int, inteiro: float) -> void:
	prazo = ate
	total = maxf(1.0, inteiro)
	custom_minimum_size = Vector2(LADO, LADO)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var resta := maxi(0, prazo - Time.get_ticks_msec())
	var segundos := ceili(resta / 1000.0)
	var pressa := segundos <= PRESSA
	var c := size / 2
	var r := LADO / 2
	# Nos últimos segundos ele dá um pulinho a cada batida.
	if pressa and resta > 0:
		r *= 1.0 + 0.14 * pow(fmod(resta / 1000.0, 1.0), 3.0)
	draw_circle(c + Vector2(1, 3), r, Color(0.05, 0.03, 0.06, 0.4), true, -1, true)
	draw_circle(c, r, TINTA, true, -1, true)
	var parte := clampf(resta / total, 0.0, 1.0)
	if parte > 0.0:
		draw_arc(c, r - 5, -PI / 2, -PI / 2 + TAU * parte, 48, BRASA if pressa else CERVEJA, 5.0, true)
	var t := str(segundos)
	var tam := 21
	var w := FONTE.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	draw_string(FONTE, c + Vector2(-w / 2, tam * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, PAPEL)
