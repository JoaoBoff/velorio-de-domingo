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


func _process_modification() -> void:
	_girar("cabeca", Vector3(-alvo.y + 0.10 * embalo, alvo.x, 0))
	if embalo > 0.001:
		_girar("tronco", Vector3(0.10 * embalo - 0.08 * braco, 0, 0))
		_girar("braco_D", Vector3(-0.55 * braco, 0, 0))
		_girar("antebraco_D", Vector3(-0.95 * braco, 0, 0))
	for osso: String in gesto:
		_girar(osso, gesto[osso])


## Os ossos do pacote nascem tortos. O giro é dado nos eixos do boneco (x para o lado, y para cima), como no kit.py.
func _girar(nome: String, giro: Vector3) -> void:
	var s := get_skeleton()
	var osso := s.find_bone(nome)
	var base := s.get_bone_global_rest(osso).basis.get_rotation_quaternion()
	s.set_bone_pose_rotation(osso, s.get_bone_pose_rotation(osso) * (base.inverse() * Quaternion.from_euler(giro) * base))
