class_name Rede
extends Node
## Conexão com o servidor de salas. Reconecta sozinha quando a internet cai.

signal recebeu(msg: Dictionary)
signal mudou(conectado: bool)

var _ws: WebSocketPeer
var _aberto := false
var _fila: Array[String] = []
var _espera := 0.0
## Mensagem que recoloca o jogador na sala depois de uma queda.
var retomada := {}


func _ready() -> void:
	_conectar()


func url() -> String:
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("(location.protocol==='https:'?'wss://':'ws://')+location.host+'/ws'")
	var u := OS.get_environment("VELORIO_URL")
	return u if u != "" else str(ProjectSettings.get_setting("velorio/servidor", "ws://127.0.0.1:3000/ws"))


## Endereço HTTP do mesmo servidor, por onde passam as imagens.
func url_http() -> String:
	return "http" + url().trim_prefix("ws").trim_suffix("/ws")


func _conectar() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 18
	# Um baralho da oficina vai inteiro numa mensagem.
	_ws.outbound_buffer_size = 1 << 20
	if _ws.connect_to_url(url()) != OK:
		_ws = null
		_espera = 2.0


func enviar(msg: Dictionary) -> void:
	var texto := JSON.stringify(msg)
	if _aberto:
		_ws.send_text(texto)
	elif msg.t in ["criar", "entrar", "fila"]:
		_fila = [texto]


func _process(delta: float) -> void:
	if _ws == null:
		_espera -= delta
		if _espera <= 0.0:
			_conectar()
		return
	_ws.poll()
	var estado := _ws.get_ready_state()
	if estado == WebSocketPeer.STATE_OPEN:
		if not _aberto:
			_aberto = true
			if not retomada.is_empty():
				_ws.send_text(JSON.stringify(retomada))
			for t in _fila:
				_ws.send_text(t)
			_fila.clear()
			mudou.emit(true)
		while _ws != null and _ws.get_available_packet_count() > 0:
			var m: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
			if m is Dictionary:
				recebeu.emit(m)
	elif estado == WebSocketPeer.STATE_CLOSED:
		var codigo := _ws.get_close_code()
		_ws = null
		_aberto = false
		_espera = 1.5
		if codigo == 4000:
			_espera = INF
			recebeu.emit({"t": "outra_aba"})
		else:
			mudou.emit(false)
