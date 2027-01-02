class_name OlharDoBoneco
extends SkeletonModifier3D
## Mexe no boneco por cima da animação do pacote, sem trocar os quadros dela: vira a cabeça e bate na mesa.

var alvo := Vector2.ZERO
## De 0 (mão no lugar) a 1 (braço erguido). Negativo é a pancada.
var braco := 0.0
## Quanto o corpo vai junto.
var embalo := 0.0
## Giros a mais, de um gesto: osso -> Vector3. Veja gestos.gd.
var gesto := {}
## Uma mão que vai até um ponto: lado -> [ponto, força de 0 a 1, se estica]. O ponto é nos eixos do esqueleto.
var alvos := {}
var _punhos := {}
## Em primeira pessoa a câmera fica dentro da cabeça, que então some.
var sem_cabeca := false


func _process_modification() -> void:
	_girar("cabeca", Vector3(-alvo.y + 0.10 * embalo, alvo.x, 0))
	if embalo > 0.001:
		_girar("tronco", Vector3(0.10 * embalo - 0.08 * braco, 0, 0))
		_girar("braco_D", Vector3(-0.55 * braco, 0, 0))
		_girar("antebraco_D", Vector3(-0.95 * braco, 0, 0))
	for osso: String in gesto:
		_girar(osso, gesto[osso])
	for lado: String in alvos:
		_alcancar(lado, alvos[lado][0], alvos[lado][1], alvos[lado][2])
	if sem_cabeca:
		get_skeleton().set_bone_pose_scale(get_skeleton().find_bone("cabeca"), Vector3.ONE * 0.001)


## Os ossos do pacote nascem tortos. O giro é dado nos eixos do boneco (x para o lado, y para cima), como no kit.py.
func _girar(nome: String, giro: Vector3) -> void:
	var s := get_skeleton()
	var osso := s.find_bone(nome)
	var base := s.get_bone_global_rest(osso).basis.get_rotation_quaternion()
	s.set_bone_pose_rotation(osso, s.get_bone_pose_rotation(osso) * (base.inverse() * Quaternion.from_euler(giro) * base))


## Onde a mão fica no antebraço. A esquerda é o osso das cartas, e a direita é o espelho dela.
func punho(lado: String) -> Vector3:
	if not _punhos.has(lado):
		var s := get_skeleton()
		var p := s.get_bone_global_rest(s.find_bone("cartas")).origin
		if lado == "D":
			p.x = -p.x
		_punhos[lado] = s.get_bone_global_rest(s.find_bone("antebraco_" + lado)).affine_inverse() * p
	return _punhos[lado]


## Dobra o ombro e o cotovelo para a mão chegar no ponto, ou o mais perto que o braço alcança.
func _alcancar(lado: String, alvo: Vector3, forca: float, estica: bool) -> void:
	var s := get_skeleton()
	var braco_ := s.find_bone("braco_" + lado)
	var ante := s.find_bone("antebraco_" + lado)
	var tb := s.get_bone_global_pose(braco_)
	var ta := s.get_bone_global_pose(ante)
	var ombro := tb.origin
	var mao := ta * punho(lado)
	var a := ombro.distance_to(ta.origin)
	var b := ta.origin.distance_to(mao)
	var ate := mao.lerp(alvo, forca) - ombro
	var d := clampf(ate.length(), absf(a - b) + 0.02, (a + b) * 0.998)
	var dir := ate.normalized()
	var falta := dir * (ate.length() - d) if estica else Vector3.ZERO
	# O cotovelo abre para fora e para baixo.
	var polo := (ta.origin - ombro).lerp(Vector3(signf(ombro.x) * 0.6, -0.8, 0.0), forca)
	polo = (polo - dir * polo.dot(dir)).normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var cotovelo := ombro + dir * x + polo * sqrt(maxf(0.0, a * a - x * x))
	s.set_bone_global_pose(braco_, Transform3D(Basis(Quaternion((ta.origin - ombro).normalized(), (cotovelo - ombro).normalized())) * tb.basis, ombro + falta))
	ta = s.get_bone_global_pose(ante)
	s.set_bone_global_pose(ante, Transform3D(Basis(Quaternion((ta * punho(lado) - ta.origin).normalized(), (ombro + falta + dir * d - ta.origin).normalized())) * ta.basis, ta.origin))
