class_name BotaoIcone
extends Button
## Os botões redondos de som, microfone e gestos. Ficam na tela inteira, por cima do que muda.

const TINTA := Color("231a1c")
const PAPEL := Color("f6ecd6")

var tipo := "som"
## A tecla que faz o mesmo, no PC.
var tecla := ""


func _init(qual: String, letra := "") -> void:
	tipo = qual
	tecla = letra
	custom_minimum_size = Vector2(50, 50)
	size_flags_vertical = SIZE_SHRINK_CENTER
	focus_mode = FOCUS_NONE
	tooltip_text = {"som": "Som e voz", "microfone": "Microfone", "gestos": "Gestos", "camera": "Trocar a câmera"}[qual]
	vestir("creme")


func vestir(peca: String) -> void:
	if get_meta("peca", "") == peca:
		return
	set_meta("peca", peca)
	for e in ["normal", "hover", "pressed"]:
		var s := Placa.nova(peca, 10)
		if e == "pressed":
			s.desce = 2.0
			s.sombra = 0.0
		add_theme_stylebox_override(e, s)


func _process(_d: float) -> void:
	if tipo == "microfone" and Voz.no and is_visible_in_tree():
		var agora := [Voz.no.no_ar(), _mudo(), snappedf(Voz.no.nivel, 0.01)]
		if get_meta("antes", []) != agora:
			set_meta("antes", agora)
			vestir("vermelho" if agora[0] else "creme")
			queue_redraw()


func _mudo() -> bool:
	return Voz.no.modo == "desligado" or Voz.no.mudo


func _draw() -> void:
	var c := size / 2 - (Vector2(4, 2) if _letra() else Vector2.ZERO)
	var cor := PAPEL if get_meta("peca") == "vermelho" else TINTA
	match tipo:
		"som":
			c -= Vector2(4, 0)
			draw_colored_polygon([c + Vector2(-10, -5), c + Vector2(-4, -5), c + Vector2(4, -12), c + Vector2(4, 12), c + Vector2(-4, 5), c + Vector2(-10, 5)], cor)
			if Som.calado:
				_risco(c + Vector2(14, 0), 6, cor)
			else:
				for i in 2:
					draw_arc(c + Vector2(4, 0), 8.0 + i * 6.0, -0.85, 0.85, 14, cor, 3.0, true)
		"microfone":
			c -= Vector2(0, 3)
			var forca := clampf(Voz.no.nivel * 5.0, 0, 1) if Voz.no and Voz.no.no_ar() else 0.0
			for lado in [-1, 1]:
				draw_arc(c, 15.0 + forca * 4.0, -0.5 if lado > 0 else PI - 0.5, 0.5 if lado > 0 else PI + 0.5, 10, Color(cor, forca), 3.0, true)
			_capsula(c + Vector2(0, -7), c + Vector2(0, 1), 5.5, cor)
			draw_arc(c + Vector2(0, 1), 10.0, 0.0, PI, 18, cor, 3.0, true)
			draw_line(c + Vector2(0, 11), c + Vector2(0, 16), cor, 3.0, true)
			if Voz.no and _mudo():
				draw_line(c + Vector2(-12, -11), c + Vector2(13, 14), PAPEL, 6.0, true)
				draw_line(c + Vector2(-12, -11), c + Vector2(13, 14), Color("c1362c"), 3.5, true)
		"camera":
			# Um olho.
			c += Vector2(0, 1)
			var p := PackedVector2Array()
			for i in 25:
				var a := PI * i / 12.0
				p.append(c + Vector2(-cos(a) * 15.0, -signf(sin(a)) * pow(absf(sin(a)), 1.2) * 9.5))
			draw_polyline(p, cor, 3.0, true)
			draw_circle(c, 5.0, cor, true, -1.0, true)
		"gestos":
			# Uma mão aberta.
			c += Vector2(1, 3)
			_capsula(c + Vector2(-1, 2), c + Vector2(1, 5), 7.5, cor)
			for d: Array in [[Vector2(-6, 0), Vector2(-9, -11)], [Vector2(-2, -3), Vector2(-3, -16)], [Vector2(2.5, -3), Vector2(3.5, -15)], [Vector2(6, 0), Vector2(9.5, -10)], [Vector2(-5, 6), Vector2(-14, 0)]]:
				_capsula(c + d[0], c + d[1], 2.3, cor)
	if _letra():
		draw_string(get_theme_font("font"), Vector2(size.x - 17, size.y - 9), tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, cor)


func _capsula(a: Vector2, b: Vector2, r: float, cor: Color) -> void:
	draw_line(a, b, cor, r * 2, true)
	draw_circle(a, r, cor, true, -1.0, true)
	draw_circle(b, r, cor, true, -1.0, true)


func _risco(c: Vector2, r: float, cor: Color) -> void:
	draw_line(c + Vector2(-r, -r), c + Vector2(r, r), cor, 3.0, true)
	draw_line(c + Vector2(r, -r), c + Vector2(-r, r), cor, 3.0, true)


func _letra() -> bool:
	return tecla != "" and not DisplayServer.is_touchscreen_available()
