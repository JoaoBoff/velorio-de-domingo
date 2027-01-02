class_name Gestos
## O que o boneco faz quando a pessoa aperta uma tecla. A ordem é a mesma de GESTOS no servidor.
## Os braços e a cabeça giram por cima da animação do pacote (olhar.gd), sem mexer no modelo.

const TODOS := [
	{"id": "acenar", "nome": "Acenar", "tempo": 2.0},
	{"id": "rir", "nome": "Rir", "tempo": 2.0},
	{"id": "bater", "nome": "Bater na mesa", "tempo": 1.6},
	{"id": "apontar", "nome": "Apontar", "tempo": 1.8},
	{"id": "chorar", "nome": "Chorar", "tempo": 2.8},
	{"id": "aplaudir", "nome": "Aplaudir", "tempo": 2.2},
	{"id": "rezar", "nome": "Rezar", "tempo": 2.8},
	{"id": "dancar", "nome": "Dançar", "tempo": 3.2},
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


## O mesmo gesto visto por quem faz: onde a mão direita fica na tela (direita, cima e frente, em metros) e
## quanto a cabeça balança (x para baixo ou cima, y para o lado, z inclina). `pancada` é a altura da mão que bate.
static func dos_olhos(qual: String, s: float, pancada := 0.0) -> Dictionary:
	match qual:
		"acenar":
			return {"D": Vector3(0.20 + 0.07 * sin(s * 11.0), 0.06, 0.46), "cabeca": Vector3(0, 0, 0.02 * sin(s * 5.5))}
		"rir":
			return {"D": Vector3(0.10, -0.20, 0.38), "cabeca": Vector3(0.10 + 0.035 * sin(s * 22.0), 0, 0.03 * sin(s * 7.0))}
		"bater":
			return {"D": Vector3(0.24, -0.15 + 0.24 * pancada, 0.50), "cabeca": Vector3(0.05 * minf(0.0, pancada), 0, 0)}
		"chorar":
			return {"D": Vector3(0.11 + 0.02 * sin(s * 9.0), -0.04, 0.27), "cabeca": Vector3(-0.22 - 0.04 * absf(sin(s * 8.0)), 0.03 * sin(s * 3.0), 0)}
		"aplaudir":
			return {"D": Vector3(0.10 + 0.07 * sin(s * 19.0), -0.13, 0.42), "cabeca": Vector3(0.01 * sin(s * 19.0), 0, 0.02 * sin(s * 6.0))}
		"rezar":
			return {"D": Vector3(0.02, -0.12, 0.38), "cabeca": Vector3(-0.20 - 0.05 * sin(s * 3.4), 0, 0)}
		"dancar":
			return {"D": Vector3(0.24 + 0.05 * sin(s * 7.5), 0.02 + 0.10 * sin(s * 7.5), 0.44), "cabeca": Vector3(0.02 * sin(s * 15.0), 0.10 * sin(s * 7.5), 0.09 * sin(s * 7.5))}
	return {}
