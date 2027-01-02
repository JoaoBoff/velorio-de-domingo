class_name Gestos
## O que o boneco faz quando a pessoa aperta uma tecla. A ordem é a mesma de GESTOS no servidor.
## Os braços e a cabeça giram por cima da animação do pacote (olhar.gd), sem mexer no modelo.

const TODOS := [
	{"id": "acenar", "nome": "Acenar", "feito": "Tu acenou.", "tempo": 2.0},
	{"id": "rir", "nome": "Rir", "feito": "Tu riu alto.", "tempo": 2.0},
	{"id": "bater", "nome": "Bater na mesa", "feito": "Tu bateu na mesa.", "tempo": 1.6},
	{"id": "apontar", "nome": "Apontar", "feito": "Tu apontou para a mesa.", "tempo": 1.8},
	{"id": "chorar", "nome": "Chorar", "feito": "Tu chorou pelo finado.", "tempo": 2.8},
	{"id": "aplaudir", "nome": "Aplaudir", "feito": "Tu aplaudiu.", "tempo": 2.2},
	{"id": "rezar", "nome": "Rezar", "feito": "Tu rezou pelo finado.", "tempo": 2.8},
	{"id": "dancar", "nome": "Dançar", "feito": "Tu dançou no velório.", "tempo": 3.2},
]
const SONS := {"rir": "riso", "aplaudir": "aplauso"}


## Os giros de cada osso, em radianos, `s` segundos depois do começo. x para a frente, y para o lado, z inclina.
static func pose(qual: String, s: float) -> Dictionary:
	match qual:
		"acenar":
			return {"braco_D": Vector3(-1.15, 0, -0.75), "antebraco_D": Vector3(-0.55, 0, -0.30 + 0.45 * sin(s * 11.0)), "cabeca": Vector3(-0.08, 0, 0.10 * sin(s * 5.5)), "tronco": Vector3(-0.05, 0, -0.06)}
		"apontar":
			var cutuca := 0.14 * maxf(0.0, sin(s * 9.0))
			return {"braco_D": Vector3(-0.75 - cutuca, 0, 0), "antebraco_D": Vector3(0.40, 0, 0), "tronco": Vector3(0.16 + cutuca * 0.5, 0, 0), "cabeca": Vector3(-0.10, 0, 0)}
		"chorar":
			var soluco := 0.07 * absf(sin(s * 8.0))
			return {"braco_D": Vector3(-0.55, 0, 0), "antebraco_D": Vector3(-1.15, 0, -0.1), "cabeca": Vector3(0.34 + soluco, 0.08 * sin(s * 3.0), 0), "tronco": Vector3(0.16 + soluco, 0, 0)}
		"aplaudir":
			var palma := 0.5 + 0.5 * sin(s * 19.0)
			return {"braco_D": Vector3(-0.35, -0.16 * palma, 0), "antebraco_D": Vector3(-0.35, 0.50 * palma, 0), "braco_E": Vector3(-0.35, 0.16 * palma, 0), "antebraco_E": Vector3(-0.35, -0.50 * palma, 0), "cabeca": Vector3(-0.06, 0, 0.05 * sin(s * 6.0))}
		"rezar":
			return {"braco_D": Vector3(-0.30, 0.10, 0), "antebraco_D": Vector3(-0.60, 0.42, 0), "braco_E": Vector3(-0.30, -0.10, 0), "antebraco_E": Vector3(-0.60, -0.42, 0), "cabeca": Vector3(0.30, 0, 0), "tronco": Vector3(0.10 + 0.05 * sin(s * 3.4), 0, 0)}
		"dancar":
			var b := sin(s * 7.5)
			return {"tronco": Vector3(0, 0.22 * b, 0.20 * b), "cabeca": Vector3(0, -0.15 * b, -0.24 * b), "braco_D": Vector3(-0.9 - 0.5 * b, 0, -0.7), "antebraco_D": Vector3(-0.5, 0, -0.2), "braco_E": Vector3(-0.9 + 0.5 * b, 0, 0.7), "antebraco_E": Vector3(-0.4, 0, 0.2)}
	return {}
