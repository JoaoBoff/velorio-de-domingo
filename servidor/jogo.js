// Regras do jogo. Não sabe nada de rede: o server.js chama e distribui o estado.
import { randomUUID, randomInt } from 'node:crypto';

export const MAO = 7;
export const MIN_JOGADORES = 3;
export const MAX_JOGADORES = 10;
export const MAX_CARTAS = 200;
export const MAX_TEXTO = 140;
export const MAX_IMAGENS = 60; // por pessoa
export const MAX_IMAGENS_SALA = MAX_IMAGENS * MAX_JOGADORES;
const ESPERA_IMAGENS = 15_000;

export class ErroDeJogo extends Error {}
const falha = (msg) => { throw new ErroDeJogo(msg); };

const embaralhar = (lista) => {
  const a = [...lista];
  for (let i = a.length - 1; i > 0; i--) {
    const j = randomInt(i + 1);
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
};

const limpar = (v, max) =>
  typeof v === 'string' ? v.replace(/[\u0000-\u001f\u007f]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, max) : '';

const limparLista = (lista) =>
  [...new Set((Array.isArray(lista) ? lista : []).slice(0, MAX_CARTAS).map((t) => limpar(t, MAX_TEXTO)).filter(Boolean))];

const chave = (c) => `${c.imagem ?? ''}|${c.texto}`;
const semRepetir = (cartas) => [...new Map(cartas.map((c) => [chave(c), c])).values()];

// Resposta: só texto, ou { texto, imagem }, onde imagem é o hash do arquivo. O texto pode faltar se houver imagem.
const limparRespostas = (lista) => {
  let imagens = 0;
  return semRepetir((Array.isArray(lista) ? lista : []).slice(0, MAX_CARTAS).map((r) => {
    const texto = limpar(typeof r === 'string' ? r : r?.texto, MAX_TEXTO);
    const comImagem = typeof r?.imagem === 'string' && /^[0-9a-f]{64}$/.test(r.imagem) && ++imagens <= MAX_IMAGENS;
    return comImagem ? { texto, imagem: r.imagem } : { texto };
  }).filter((c) => c.texto || c.imagem));
};

export const normalizarPergunta = (t) => t.replace(/_{2,}/g, '____');
export const lacunas = (t) => Math.min(3, Math.max(1, (t.match(/____/g) || []).length));

export class Sala {
  constructor(codigo, baralho) {
    this.codigo = codigo;
    this.base = baralho;
    this.jogadores = [];
    this.dono = null;
    this.config = { meta: 5, baralho: 'misturado' };
    this.proximoId = 1;
    this.imagens = new Map(); // hash -> bytes do JPEG
    this.prazoImagens = 0;
    this.zerar();
  }

  zerar() {
    this.fase = 'lobby';
    this.rodada = 0;
    this.juiz = null;
    this.pergunta = null;
    this.jogadas = new Map();
    this.ordem = [];
    this.vencedor = null;
    for (const j of this.jogadores) { j.pontos = 0; j.mao = []; }
  }

  achar(id) { return this.jogadores.find((j) => j.id === id); }
  online() { return this.jogadores.filter((j) => j.online); }

  entrar(nome) {
    if (this.jogadores.length >= MAX_JOGADORES) falha('A sala está cheia.');
    const base = limpar(nome, 16) || falha('Escreve teu nome primeiro.');
    let final = base;
    for (let n = 2; this.jogadores.some((j) => j.nome.toLowerCase() === final.toLowerCase()); n++) final = `${base} ${n}`;
    const j = { id: this.proximoId++, token: randomUUID(), nome: final, online: true, pontos: 0, mao: [], perguntas: [], respostas: [] };
    this.jogadores.push(j);
    this.dono ??= j.id;
    if (this.fase !== 'lobby' && this.fase !== 'fim') this.completarMao(j);
    return j;
  }

  voltar(token) {
    const j = this.jogadores.find((x) => x.token === token);
    if (j) j.online = true;
    return j;
  }

  desconectar(id) {
    const j = this.achar(id);
    if (!j) return;
    j.online = false;
    this.verificar();
  }

  // Passado o tempo de tolerância, quem caiu deixa de travar a mesa.
  desistirDeEsperar(id) {
    const j = this.achar(id);
    if (!j || j.online) return;
    if (this.fase === 'lobby') return this.sair(id);
    if (this.dono === id) this.passarDono();
    if (this.juiz === id && ['jogando', 'julgando'].includes(this.fase)) this.anular();
  }

  sair(id) {
    const j = this.achar(id);
    if (!j) return;
    const eraJuiz = this.juiz === id;
    const emJogo = ['jogando', 'julgando'].includes(this.fase);
    const indice = this.jogadores.indexOf(j);
    this.jogadores.splice(indice, 1);
    this.descarte?.push(...j.mao);
    if (emJogo && this.jogadas.has(id)) {
      this.descarte.push(...this.jogadas.get(id));
      this.jogadas.delete(id);
      this.ordem = this.ordem.filter((x) => x !== id);
    }
    this.limparImagens();
    if (this.dono === id) this.passarDono();
    if (eraJuiz) {
      // O próximo da fila herda a vez.
      this.indiceJuiz = indice - 1;
      this.juiz = null;
      if (emJogo) return this.anular();
    }
    if (this.fase === 'julgando' && this.ordem.length === 0) return this.anular();
    this.verificar();
  }

  passarDono() {
    this.dono = (this.online()[0] ?? this.jogadores[0])?.id ?? null;
  }

  definirCartas(id, perguntas, respostas) {
    const j = this.achar(id);
    j.perguntas = limparLista(perguntas).map(normalizarPergunta);
    j.respostas = limparRespostas(respostas);
    this.limparImagens();
    if (this.imagensQueFaltam(j).length) this.prazoImagens = Date.now() + ESPERA_IMAGENS;
  }

  imagensQueFaltam(j) {
    return [...new Set(j.respostas.map((c) => c.imagem).filter((i) => i && !this.imagens.has(i)))];
  }

  guardarImagem(id, hash, bytes) {
    if (!this.imagensQueFaltam(this.achar(id)).includes(hash)) falha('Essa imagem não é de nenhuma carta tua.');
    if (this.imagens.size >= MAX_IMAGENS_SALA) falha('A sala já tem imagens demais.');
    this.imagens.set(hash, bytes);
  }

  // Durante a partida o baralho ainda pode usar a imagem de uma carta apagada ou de quem saiu.
  limparImagens() {
    if (this.fase !== 'lobby') return;
    const usadas = new Set(this.jogadores.flatMap((j) => j.respostas.map((c) => c.imagem)));
    for (const hash of this.imagens.keys()) if (!usadas.has(hash)) this.imagens.delete(hash);
  }

  configurar(id, { meta, baralho }) {
    if (id !== this.dono) falha('Só quem criou a sala muda isso.');
    if (this.fase !== 'lobby') falha('Dá pra mudar só antes de começar.');
    if ([3, 5, 7, 10].includes(meta)) this.config.meta = meta;
    if (['misturado', 'nossas'].includes(baralho)) this.config.baralho = baralho;
  }

  iniciar(id) {
    if (id !== this.dono) falha('Só quem criou a sala pode começar.');
    if (this.fase !== 'lobby') falha('O jogo já começou.');
    const n = this.online().length;
    if (n < MIN_JOGADORES) falha(`Precisa de pelo menos ${MIN_JOGADORES} pessoas.`);
    const enviando = Date.now() < this.prazoImagens && this.online().find((j) => this.imagensQueFaltam(j).length);
    if (enviando) falha(`As imagens de ${enviando.nome} ainda estão chegando. Tenta de novo em alguns segundos.`);
    const nossas = this.config.baralho === 'nossas';
    const perguntas = [...new Set([...(nossas ? [] : this.base.perguntas), ...this.jogadores.flatMap((j) => j.perguntas)])];
    // Imagem que não chegou a tempo: a carta entra só com o texto, ou fica de fora se não tiver texto.
    const respostas = semRepetir([
      ...(nossas ? [] : this.base.respostas.map((texto) => ({ texto }))),
      ...this.jogadores.flatMap((j) => j.respostas).map((c) => (this.imagens.has(c.imagem) ? c : { texto: c.texto })).filter((c) => c.texto || c.imagem),
    ]);
    const minimo = n * (MAO + 3);
    if (perguntas.length < 5 || respostas.length < minimo) {
      falha(`Faltam cartas de vocês: precisa de 5 perguntas e ${minimo} respostas (tem ${perguntas.length} e ${respostas.length}).`);
    }
    this.zerar();
    this.monte = embaralhar(respostas.map((c, i) => ({ id: i + 1, ...c })));
    this.descarte = [];
    this.todasPerguntas = perguntas;
    this.montePerguntas = embaralhar(perguntas);
    this.indiceJuiz = randomInt(this.jogadores.length);
    this.novaRodada();
  }

  completarMao(j) {
    while (j.mao.length < MAO) {
      if (!this.monte.length) {
        if (!this.descarte.length) return;
        this.monte = embaralhar(this.descarte);
        this.descarte = [];
      }
      j.mao.push(this.monte.pop());
    }
  }

  novaRodada() {
    this.rodada++;
    this.fase = 'jogando';
    this.jogadas = new Map();
    this.ordem = [];
    this.vencedor = null;
    const n = this.jogadores.length;
    const atual = this.jogadores.findIndex((j) => j.id === this.juiz);
    if (atual >= 0) this.indiceJuiz = atual;
    for (let k = 1; k <= n; k++) {
      const i = (this.indiceJuiz + k + n) % n;
      if (this.jogadores[i].online || k === n) { this.indiceJuiz = i; break; }
    }
    this.juiz = this.jogadores[this.indiceJuiz]?.id ?? null;
    if (!this.montePerguntas.length) this.montePerguntas = embaralhar(this.todasPerguntas);
    this.pergunta = this.montePerguntas.pop();
    for (const j of this.jogadores) this.completarMao(j);
  }

  anular() {
    for (const [id, cartas] of this.jogadas) this.achar(id)?.mao.push(...cartas);
    this.jogadas = new Map();
    if (this.jogadores.length) this.novaRodada();
  }

  jogar(id, ids) {
    if (this.fase !== 'jogando') falha('Agora não dá pra jogar carta.');
    if (id === this.juiz) falha('Nesta rodada tu é o juiz.');
    if (this.jogadas.has(id)) falha('Tu já jogou nesta rodada.');
    const j = this.achar(id);
    const n = lacunas(this.pergunta);
    if (!Array.isArray(ids) || ids.length !== n || new Set(ids).size !== n) falha(`Escolhe ${n} carta(s).`);
    const cartas = ids.map((c) => j.mao.find((m) => m.id === c) ?? falha('Essa carta não está na tua mão.'));
    j.mao = j.mao.filter((m) => !ids.includes(m.id));
    this.jogadas.set(id, cartas);
    this.verificar();
  }

  verificar() {
    if (this.fase !== 'jogando' || !this.jogadas.size) return;
    if (this.online().every((j) => j.id === this.juiz || this.jogadas.has(j.id))) this.julgar();
  }

  julgar() {
    this.fase = 'julgando';
    this.ordem = embaralhar([...this.jogadas.keys()]);
  }

  escolher(id, indice) {
    if (this.fase !== 'julgando') falha('Ainda não é hora de escolher.');
    if (id !== this.juiz) falha('Só o juiz escolhe.');
    const autor = this.ordem[indice] ?? falha('Escolha inválida.');
    this.vencedor = autor;
    const j = this.achar(autor);
    j.pontos++;
    for (const cartas of this.jogadas.values()) this.descarte.push(...cartas);
    this.fase = j.pontos >= this.config.meta ? 'fim' : 'resultado';
  }

  proxima(id) {
    if (this.fase !== 'resultado') return;
    if (id !== undefined && id !== this.dono && id !== this.juiz) falha('Espera o juiz ou quem criou a sala.');
    this.novaRodada();
  }

  // O dono destrava a mesa quando alguém sumiu sem fechar o jogo.
  pular(id) {
    if (id !== this.dono) falha('Só quem criou a sala pode pular.');
    if (this.fase === 'jogando' && this.jogadas.size) this.julgar();
    else if (['jogando', 'julgando'].includes(this.fase)) this.anular();
  }

  denovo(id) {
    if (id !== this.dono) falha('Só quem criou a sala pode recomeçar.');
    if (this.fase !== 'fim') return;
    this.jogadores = this.jogadores.filter((j) => j.online);
    this.zerar();
    this.limparImagens();
  }

  // Cada pessoa recebe só o que pode ver: ninguém recebe a mão dos outros,
  // e os autores das respostas só aparecem depois da escolha.
  estadoPara(id) {
    const eu = this.achar(id);
    const revelado = this.fase === 'resultado' || this.fase === 'fim';
    const soma = (campo) => this.jogadores.reduce((t, j) => t + j[campo].length, 0);
    return {
      t: 'estado', codigo: this.codigo, fase: this.fase, rodada: this.rodada,
      eu: id, dono: this.dono, juiz: this.juiz, config: this.config,
      minimo: MIN_JOGADORES,
      nossas: { perguntas: soma('perguntas'), respostas: soma('respostas') },
      jogadores: this.jogadores.map((j) => ({ id: j.id, nome: j.nome, pontos: j.pontos, online: j.online, jogou: this.jogadas.has(j.id) })),
      pergunta: this.pergunta,
      lacunas: this.pergunta ? lacunas(this.pergunta) : 0,
      mao: eu.mao,
      jogadas: this.fase === 'julgando' || revelado
        ? this.ordem.filter((a) => this.jogadas.has(a)).map((a) => ({
            cartas: this.jogadas.get(a).map(({ texto, imagem }) => ({ texto, imagem })),
            ...(revelado && { autor: this.achar(a)?.nome ?? 'Quem saiu', venceu: a === this.vencedor }),
          }))
        : [],
      vencedor: this.vencedor,
    };
  }
}
