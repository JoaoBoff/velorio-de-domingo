class_name OlharDoBoneco
extends SkeletonModifier3D
## Vira a cabeça por cima da animação, sem trocar os quadros dela.

var alvo := Vector2.ZERO


func _process_modification() -> void:
	var s := get_skeleton()
	var osso := s.find_bone("cabeca")
	s.set_bone_pose_rotation(osso, s.get_bone_pose_rotation(osso) * Quaternion.from_euler(Vector3(-alvo.y, alvo.x, 0)))
