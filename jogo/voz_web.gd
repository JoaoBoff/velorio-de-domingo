class_name VozWeb
## A voz da mesa no navegador. O som não passa pelo Godot: vai direto do microfone para o servidor e do servidor para
## as caixas, em WebCodecs, com um controle de volume para cada pessoa. Nada roda junto com o desenho.

const JS := """
window.velorioVoz = {
  ctx: null, operario: null, peca: null, fluxo: null, abrindo: null, pedido: 0, qual: '', gente: new Map(),
  volumes: {}, geral: 1, ganho: 1, aOuvir: false, nivel: 0, falando: [], erro: '', aparelhos: [],

  // Na linha de som do navegador: a boca junta 20 ms em 48 kHz; o ouvido guarda 60 ms antes de tocar, para a internet
  // poder tropeçar, e pula para o presente se ficar atrasado.
  SOM: `
    registerProcessor('boca', class extends AudioWorkletProcessor {
      constructor() {
        super(); this.q = new Float32Array(960); this.n = 0; this.pos = 0; this.ant = 0; this.passo = sampleRate / 48000;
        this.port.onmessage = (m) => { this.saida = m.data; };
      }
      process([e]) {
        const x = e[0]; if (!x) return true;
        while (this.pos < x.length) {
          const i = Math.floor(this.pos), f = this.pos - i, a = i ? x[i - 1] : this.ant;
          this.q[this.n++] = a * (1 - f) + x[i] * f; this.pos += this.passo;
          if (this.n === 960) { const s = this.q.slice(); this.saida?.postMessage(s, [s.buffer]); this.n = 0; }
        }
        this.pos -= x.length; this.ant = x[x.length - 1]; return true;
      }
    });
    registerProcessor('ouvido', class extends AudioWorkletProcessor {
      constructor() {
        super(); this.fila = []; this.tem = 0; this.pos = 0; this.toca = false; this.passo = 48000 / sampleRate;
        this.port.onmessage = (m) => { m.data.onmessage = (s) => this.chegou(s.data); this.vem = m.data; };
      }
      chegou(s) {
        this.fila.push(s); this.tem += s.length;
        if (this.tem > 16800) while (this.tem > 5760) { this.tem -= this.fila.shift().length; this.pos = 0; }
      }
      process(_, [[y]]) {
        if (!this.toca && this.tem >= 2880) this.toca = true;
        if (!this.toca) return true;
        for (let i = 0; i < y.length; i++) {
          let s = this.fila[0];
          while (s && this.pos >= s.length) { this.pos -= s.length; this.tem -= s.length; this.fila.shift(); s = this.fila[0]; }
          if (!s) { this.toca = false; this.pos = 0; break; }
          const k = Math.floor(this.pos), f = this.pos - k;
          y[i] = s[k] * (1 - f) + (k + 1 < s.length ? s[k + 1] : this.fila[1]?.[0] ?? s[k]) * f;
          this.pos += this.passo;
        }
        return true;
      }
    });`,

  // Num operário à parte: a conexão e o Opus. Assim um quadro demorado do jogo não corta a fala de ninguém.
  TRABALHO: `
    let ws, quem, url, pronto = false, aberto = false, noAr = false, porVoz = false, nivel = 0, ate = 0, t = 0, cod, bocaAtual;
    const gente = new Map();
    const abrir = (sim) => { if (pronto && sim !== aberto) { aberto = sim; ws.send(JSON.stringify({ aberto: sim })); } };
    function codificador() {
      if (cod && cod.state !== 'closed') return cod;
      cod = new AudioEncoder({
        output: (p) => { const b = new ArrayBuffer(p.byteLength); p.copyTo(b); if (pronto && aberto && b.byteLength <= 400 && ws.bufferedAmount < 24000) ws.send(b); },
        error: () => { cod = null; },
      });
      cod.configure({ codec: 'opus', sampleRate: 48000, numberOfChannels: 1, bitrate: 32000, opus: { frameDuration: 20000, application: 'voip' } });
      return cod;
    }
    function falou(som) {
      let s = 0; for (const x of som) s += x * x;
      const n = Math.sqrt(s / som.length);
      nivel += (n - nivel) * 0.4;
      if (!noAr || !pronto) return;
      if (porVoz) { if (n > 0.012) ate = performance.now() + 350; if (performance.now() > ate) return; }
      abrir(true);
      const d = new AudioData({ format: 'f32', sampleRate: 48000, numberOfFrames: 960, numberOfChannels: 1, timestamp: t, data: som });
      t += 20000;
      codificador().encode(d); d.close();
    }
    function ouvir(id, pacote) {
      let g = gente.get(id);
      if (!g) { gente.set(id, g = { ate: 0, nivel: 0, ts: 0 }); postMessage({ chegou: id }); }
      if (!g.dec || g.dec.state === 'closed') {
        g.dec = new AudioDecoder({ error: () => { g.dec = null; }, output: (d) => {
          const x = new Float32Array(d.numberOfFrames); d.copyTo(x, { planeIndex: 0, format: 'f32-planar' }); d.close();
          let s = 0; for (let i = 0; i < x.length; i += 8) s += x[i] * x[i];
          g.nivel = Math.min(1, Math.sqrt(s * 8 / x.length) * 5); g.ate = performance.now() + 260;
          g.porta?.postMessage(x, [x.buffer]);
        } });
        g.dec.configure({ codec: 'opus', sampleRate: 48000, numberOfChannels: 1 });
      }
      g.ts += 20000;
      g.dec.decode(new EncodedAudioChunk({ type: 'key', timestamp: g.ts, data: pacote }));
    }
    function conectar() {
      if (!quem) return;
      const este = ws = new WebSocket(url);
      ws.binaryType = 'arraybuffer';
      ws.onopen = () => este.send(JSON.stringify(quem));
      ws.onmessage = (m) => {
        if (ws !== este) return;
        if (typeof m.data === 'string') { pronto = true; aberto = false; return; }
        ouvir(new DataView(m.data).getUint16(0), new Uint8Array(m.data, 2));
      };
      ws.onclose = (e) => {
        if (ws !== este) return;
        pronto = aberto = false;
        if (e.code === 4000 || e.code === 4001) quem = null;
        else setTimeout(() => { if (ws === este) conectar(); }, 3000);
      };
    }
    function largar() { const v = ws; ws = null; v?.close(); pronto = aberto = false; }
    onmessage = ({ data: m }) => {
      if (m.entrar) { largar(); ({ url, quem } = m.entrar); conectar(); }
      if (m.sair) { quem = null; largar(); for (const g of gente.values()) if (g.dec?.state === 'configured') g.dec.close(); gente.clear(); }
      if (m.boca) { if (bocaAtual) bocaAtual.onmessage = null; bocaAtual = m.boca; m.boca.onmessage = (s) => falou(s.data); }
      if (m.calou) nivel = 0;
      if (m.ouvido) { const g = gente.get(m.ouvido); if (g) g.porta = m.porta; }
      if (m.falar) {
        ({ noAr, porVoz } = m.falar);
        // O fim da última palavra ainda está no codificador: fecha só depois que ele sai.
        if (!noAr && aberto) (cod?.state === 'configured' ? cod.flush() : Promise.resolve()).catch(() => {}).then(() => { if (!noAr) abrir(false); });
      }
    };
    setInterval(() => {
      const agora = performance.now();
      postMessage({ nivel, falando: [...gente].filter(([, g]) => g.ate > agora).map(([id, g]) => [id, g.nivel]) });
    }, 90);`,

  arquivo(codigo) { return URL.createObjectURL(new Blob([codigo], { type: 'text/javascript' })); },

  preparar() {
    if (this.operario) return;
    this.operario = new Worker(this.arquivo(this.TRABALHO));
    this.operario.onmessage = ({ data: m }) => {
      if (m.chegou !== undefined) this.receber(m.chegou);
      else { this.nivel = m.nivel; this.falando = m.falando; }
    };
  },

  // O contexto de som já com as peças carregadas.
  contexto() {
    if (!this.ctx) {
      this.ctx = new AudioContext({ latencyHint: 'interactive' });
      this.saida = this.ctx.createDynamicsCompressor();
      this.saida.connect(this.ctx.destination);
      this.peca = this.ctx.audioWorklet.addModule(this.arquivo(this.SOM));
    }
    if (this.ctx.state === 'suspended') this.ctx.resume();
    return this.peca.then(() => this.ctx);
  },

  podeOuvir() { return !!(window.AudioDecoder && window.AudioWorkletNode && window.isSecureContext); },

  entrar(url, quem) {
    this.erro = '';
    if (!this.podeOuvir()) { this.erro = window.isSecureContext ? 'Este navegador não tem a voz da mesa. Usa o Chrome, o Edge, o Firefox ou o Safari atualizado.' : ''; return; }
    this.preparar();
    this.operario.postMessage({ entrar: { url, quem: JSON.parse(quem) } });
  },
  sair() {
    this.operario?.postMessage({ sair: true });
    for (const g of this.gente.values()) { g.no.disconnect(); g.ganho.disconnect(); }
    this.gente.clear(); this.falando = []; this.desligar();
  },

  async receber(id) {
    const ctx = await this.contexto(), { port1, port2 } = new MessageChannel();
    const g = { no: new AudioWorkletNode(ctx, 'ouvido', { numberOfInputs: 0, outputChannelCount: [1] }), ganho: ctx.createGain() };
    g.no.connect(g.ganho); g.ganho.connect(this.saida);
    this.gente.set(id, g); this.acertar(id);
    g.no.port.postMessage(port1, [port1]);
    this.operario.postMessage({ ouvido: id, porta: port2 }, [port2]);
  },

  async listar() {
    try {
      const todos = (await navigator.mediaDevices.enumerateDevices()).filter((d) => d.kind === 'audioinput');
      this.aparelhos = [['', 'O padrão do aparelho'], ...todos.filter((d) => d.deviceId && d.deviceId !== 'default' && d.deviceId !== 'communications').map((d, i) => [d.deviceId, d.label || 'Microfone ' + (i + 1)])];
    } catch { this.aparelhos = []; }
  },

  async ligar(qual) {
    if (this.fluxo && this.qual === qual || this.abrindo === qual) return;
    if (!navigator.mediaDevices?.getUserMedia) { this.erro = 'O navegador só libera o microfone em endereço seguro (https).'; return; }
    if (!window.AudioEncoder || !window.AudioWorkletNode) { this.erro = 'Este navegador não consegue mandar voz. Usa o Chrome, o Edge, o Firefox ou o Safari atualizado.'; return; }
    this.soltar(); this.preparar();
    this.abrindo = qual;
    const pedido = ++this.pedido;
    try {
      const sons = { echoCancellation: true, noiseSuppression: true, autoGainControl: true, channelCount: 1 };
      let fluxo;
      try { fluxo = await navigator.mediaDevices.getUserMedia({ audio: qual ? { ...sons, deviceId: { exact: qual } } : sons }); }
      catch (e) { if (!qual || e.name !== 'OverconstrainedError' && e.name !== 'NotFoundError') throw e; fluxo = await navigator.mediaDevices.getUserMedia({ audio: sons }); }
      const ctx = await this.contexto();
      if (pedido !== this.pedido) return fluxo.getTracks().forEach((t) => t.stop());
      this.fluxo = fluxo; this.qual = qual; this.erro = '';
      this.fonte = ctx.createMediaStreamSource(fluxo);
      this.volume = ctx.createGain(); this.volume.gain.value = this.ganho;
      this.boca = new AudioWorkletNode(ctx, 'boca', { numberOfOutputs: 0 });
      this.retorno = ctx.createGain(); this.retorno.gain.value = this.aOuvir ? 1 : 0;
      this.fonte.connect(this.volume); this.volume.connect(this.boca); this.volume.connect(this.retorno); this.retorno.connect(this.saida);
      const { port1, port2 } = new MessageChannel();
      this.boca.port.postMessage(port1, [port1]);
      this.operario.postMessage({ boca: port2 }, [port2]);
      fluxo.getAudioTracks()[0].onended = () => { if (this.fluxo === fluxo) { this.soltar(); this.erro = 'O microfone foi desconectado.'; } };
      this.listar();
    } catch (e) {
      if (pedido !== this.pedido) return;
      this.soltar();
      this.erro = e.name === 'NotAllowedError' ? 'O navegador bloqueou o microfone. Libera no cadeado, ao lado do endereço.' : e.name === 'NotFoundError' ? 'Não achei nenhum microfone.' : 'Não consegui abrir o microfone.';
    } finally { if (pedido === this.pedido) this.abrindo = null; }
  },

  soltar() {
    this.fluxo?.getTracks().forEach((t) => { t.onended = null; t.stop(); });
    for (const no of [this.fonte, this.volume, this.boca, this.retorno]) no?.disconnect();
    this.fluxo = this.fonte = this.volume = this.boca = this.retorno = null; this.nivel = 0;
    this.operario?.postMessage({ calou: true });
  },
  desligar() { this.pedido++; this.abrindo = null; this.soltar(); },

  falar(noAr, porVoz, ganho, aOuvir) {
    this.ganho = ganho; this.aOuvir = aOuvir;
    if (this.volume) this.volume.gain.value = ganho;
    if (this.retorno) this.retorno.gain.value = aOuvir ? 1 : 0;
    this.operario?.postMessage({ falar: { noAr, porVoz } });
  },

  acertar(id) { const v = this.volumes[id] ?? 1, g = this.gente.get(id); if (g) g.ganho.gain.value = v * v * this.geral; },
  regular(volumes, geral) { this.volumes = JSON.parse(volumes); this.geral = geral; for (const id of this.gente.keys()) this.acertar(id); },

  estado() { return JSON.stringify({ nivel: this.fluxo ? this.nivel : 0, ligado: !!this.fluxo, erro: this.erro, aparelhos: this.aparelhos, falando: this.falando }); },
};
// O navegador só solta o som depois de um toque.
for (const e of ['pointerdown', 'keydown']) addEventListener(e, () => { if (velorioVoz.ctx?.state === 'suspended') velorioVoz.ctx.resume(); }, true);
navigator.mediaDevices?.addEventListener?.('devicechange', () => velorioVoz.listar());
velorioVoz.listar();
"""

var nivel := 0.0
var ligado := false
var erro := ""
var aparelhos: Array = []
var falando := {}
var _js: JavaScriptObject
var _proxima := 0


func _init() -> void:
	JavaScriptBridge.eval(JS, true)
	_js = JavaScriptBridge.get_interface("velorioVoz")


func entrar(url: String, quem: Dictionary) -> void:
	_js.entrar(url, JSON.stringify(quem))


func sair() -> void:
	_js.sair()


func ligar(aparelho: String) -> void:
	_js.ligar(aparelho)


func desligar() -> void:
	_js.desligar()


func falar(no_ar: bool, por_voz: bool, ganho: float, ouvir: bool) -> void:
	_js.falar(no_ar, por_voz, ganho, ouvir)


func regular(volumes: Dictionary, geral: float) -> void:
	_js.regular(JSON.stringify(volumes), geral)


## Dez vezes por segundo basta para as luzinhas de quem fala.
func olhar() -> void:
	if Time.get_ticks_msec() < _proxima:
		return
	_proxima = Time.get_ticks_msec() + 90
	var e: Dictionary = JSON.parse_string(_js.estado())
	nivel = e.nivel
	ligado = e.ligado
	erro = e.erro
	aparelhos = e.aparelhos
	falando = {}
	for f: Array in e.falando:
		falando[int(f[0])] = float(f[1])
