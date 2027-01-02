class_name CampoWeb
extends Node
## Põe um <input> do navegador exatamente sobre um LineEdit. O canvas não recebe
## acentos compostos nem abre o teclado do celular; o <input> faz as duas coisas.
## Com `ao_escolher`, põe um seletor de arquivo invisível sobre um botão: o navegador
## só abre a galeria quando o toque cai direto num <input>. Ele recebe a imagem em
## base64 ou, com `json`, o texto do arquivo; "" se não deu para ler.

const JS := """
window.velorio = {
  campos: {},
  criar(id, valor, dica, max, foco, envia, aoMudar, aoEnviar) {
    const c = document.createElement('input');
    Object.assign(c, { type: 'text', value: valor, placeholder: dica, maxLength: max, autocomplete: 'off', enterKeyHint: envia ? 'send' : 'done' });
    c.setAttribute('aria-label', dica);
    c.style.cssText = 'position:fixed;box-sizing:border-box;margin:0;border:3px solid transparent;outline:none;background:transparent;color:#231a1c;font-family:Zilla,Georgia,serif;font-weight:700;z-index:5';
    c.onfocus = () => c.style.borderColor = '#efb62c';
    c.onblur = () => c.style.borderColor = 'transparent';
    c.oninput = () => aoMudar(c.value);
    c.onkeydown = (e) => { e.stopPropagation(); if (e.key === 'Enter' && !e.isComposing) aoEnviar(c.value); };
    document.body.appendChild(c);
    this.campos[id] = c;
    if (foco && !matchMedia('(pointer: coarse)').matches) c.focus();
  },
  definir(id, valor) { this.campos[id].value = valor; },
  focar(id) { if (!matchMedia('(pointer: coarse)').matches) this.campos[id].focus(); },
  // Insere na posição do cursor, com espaço em volta. Devolve false se não couber.
  inserir(id, texto) {
    const c = this.campos[id], a = c.value.slice(0, c.selectionStart), b = c.value.slice(c.selectionEnd);
    const novo = (a && !a.endsWith(' ') ? ' ' : '') + texto + (/^[\\s.,;:!?]/.test(b) ? '' : ' ');
    if (a.length + novo.length + b.length > c.maxLength) return false;
    c.setRangeText(novo, a.length, a.length + (c.selectionEnd - c.selectionStart), 'end');
    c.oninput();
    return true;
  },
  criarArquivo(id, dica, json, aoEscolher) {
    const c = document.createElement('input');
    Object.assign(c, { type: 'file', accept: json ? '.json,application/json,text/plain' : 'image/*', title: dica });
    c.setAttribute('aria-label', dica);
    c.style.cssText = 'position:fixed;box-sizing:border-box;margin:0;opacity:0;cursor:pointer;z-index:5';
    c.onchange = async () => {
      const arquivo = c.files[0];
      c.value = '';
      if (arquivo) aoEscolher(await (json ? this.ler(arquivo) : this.reduzir(arquivo)).catch(() => ''));
    };
    document.body.appendChild(c);
    this.campos[id] = c;
  },
  async ler(arquivo) { return arquivo.size > 1e6 ? '' : arquivo.text(); },
  // Qualquer foto vira um JPEG de até 512 px, em base64. O fundo claro cobre a transparência.
  async reduzir(arquivo) {
    const url = URL.createObjectURL(arquivo), img = new Image();
    try {
      img.src = url;
      await img.decode();
      const e = Math.min(1, 512 / Math.max(img.naturalWidth, img.naturalHeight)), k = document.createElement('canvas');
      k.width = Math.max(1, Math.round(img.naturalWidth * e)); k.height = Math.max(1, Math.round(img.naturalHeight * e));
      const x = k.getContext('2d');
      x.fillStyle = '#fbfaf6'; x.fillRect(0, 0, k.width, k.height);
      x.imageSmoothingQuality = 'high'; x.drawImage(img, 0, 0, k.width, k.height);
      let q = 0.85, dados;
      do { dados = k.toDataURL('image/jpeg', q).split(',')[1]; q -= 0.15; } while (dados.length > 190000 && q > 0.2);
      return dados;
    } finally { URL.revokeObjectURL(url); }
  },
  mover(id, x, y, w, h, fonte) {
    const s = this.campos[id].style, k = document.querySelector('canvas');
    const r = k.getBoundingClientRect(), e = r.width / k.width;
    s.left = r.left + x * e + 'px'; s.top = r.top + y * e + 'px';
    s.width = w * e + 'px'; s.height = h * e + 'px';
    s.fontSize = Math.max(16, fonte * e) + 'px'; s.padding = '0 ' + 0.75 * fonte * e + 'px'; s.borderRadius = 12 * e + 'px';
  },
  esconder(id, sim) { this.campos[id].style.display = sim ? 'none' : ''; },
  tirar(id) { this.campos[id]?.remove(); delete this.campos[id]; },
  digitando() { return document.activeElement?.type === 'text'; }
};
"""

static var _ponte: JavaScriptObject
static var _contador := 0

var campo: Control
var ao_escolher := Callable()
var json := false
var foco := false
var _id := ""
var _ultimo := Rect2()
var _escondido := false
var _ao_mudar: JavaScriptObject
var _ao_enviar: JavaScriptObject


static func ponte() -> JavaScriptObject:
	if _ponte == null:
		JavaScriptBridge.eval(JS, true)
		# A mesma letra do jogo dentro do <input>.
		var letra: FontFile = load("res://fontes/zilla-slab.woff2")
		JavaScriptBridge.eval("new FontFace('Zilla', 'url(data:font/woff2;base64,%s)').load().then(f => document.fonts.add(f)).catch(() => {})" % Marshalls.raw_to_base64(letra.data), true)
		_ponte = JavaScriptBridge.get_interface("velorio")
	return _ponte


func _ready() -> void:
	campo = get_parent()
	_contador += 1
	_id = "c%d" % _contador
	if ao_escolher.is_valid():
		_ao_mudar = JavaScriptBridge.create_callback(func(a: Array) -> void: ao_escolher.call(str(a[0])))
		ponte().criarArquivo(_id, "Escolher baralho" if json else "Escolher imagem", json, _ao_mudar)
		return
	_ao_mudar = JavaScriptBridge.create_callback(func(a: Array) -> void:
		campo.text = str(a[0])
		campo.text_changed.emit(campo.text))
	_ao_enviar = JavaScriptBridge.create_callback(func(a: Array) -> void:
		campo.text_submitted.emit(str(a[0])))
	ponte().criar(_id, campo.text, campo.placeholder_text, campo.max_length, foco, campo.text_submitted.has_connections(), _ao_mudar, _ao_enviar)


func definir(valor: String) -> void:
	ponte().definir(_id, valor)


func focar() -> void:
	ponte().focar(_id)


func inserir(texto: String) -> bool:
	return ponte().inserir(_id, texto)


## O <input> fica por cima de tudo no navegador: some quando há um painel na frente ou quando a rolagem o esconde.
func _coberto() -> bool:
	if is_instance_valid(Janela.aberta) and not Janela.aberta.is_queued_for_deletion() and not Janela.aberta.is_ancestor_of(campo):
		return true
	var pai := campo.get_parent()
	while pai is Control:
		if pai is ScrollContainer and not pai.get_global_rect().grow(4).encloses(campo.get_global_rect()):
			return true
		pai = pai.get_parent()
	return not campo.is_visible_in_tree()


func _process(_d: float) -> void:
	var some := _coberto()
	if some != _escondido:
		_escondido = some
		ponte().esconder(_id, some)
	# Coordenadas lógicas do Godot -> pixels do canvas.
	var escala := Vector2(get_window().size) / get_viewport().get_visible_rect().size
	var g := campo.get_global_rect()
	var r := Rect2(g.position * escala, g.size * escala)
	if r != _ultimo:
		_ultimo = r
		ponte().mover(_id, r.position.x, r.position.y, r.size.x, r.size.y, 18.0 * escala.x)


func _exit_tree() -> void:
	ponte().tirar(_id)
