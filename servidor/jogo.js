// Regras do jogo. Não sabe nada de rede: o server.js chama e distribui o estado.
import { randomUUID, randomInt } from 'node:crypto';
import { Fama } from './fama.js';
import { Plateia, maisVotado } from './plateia.js';

export const MAO = 7;
export const MIN_JOGADORES = 3;
export const MAX_JOGADORES = 10;
export const CENARIOS = ['circo', 'boteco', 'capela']; // só muda o visual, na ordem de jogo/mesa.gd
export const FIGURAS = 13; // bonecos, na ordem de jogo/figuras.gd
export const MAX_CARTAS = 200;
export const MAX_OFICINA = { perguntas: 300, respostas: 700, imagens: 60 }; // de um baralho da oficina da Steam
export const MAX_TEXTO = 140;
export const MAX_IMAGENS = 60; // por pessoa
export const MAX_IMAGENS_SALA = MAX_IMAGENS * (MAX_JOGADORES + 1);
const ESPERA_IMAGENS = 15_000;
export const METAS = [3, 5, 7, 10];
export const RODADAS = [0, 5, 8, 12]; // partida rápida: acaba neste número de rodadas; 0 é jogar até os pontos
export const PESOS = ['leve', 'pesado']; // leve deixa de fora as cartas "pesadas" dos baralhos do jogo
export const TEMPOS = [15, 20, 30, 45]; // segundos para jogar, passar, votar ou julgar; quem cria a sala escolhe
export const TEMPO_LEITURA = 3_000; // a mais para julgar ou votar, por resposta além da quarta
export const TEMPO_REVELAR = 2_600; // cada resposta aparece sozinha por este tempo, mais o de ler o texto
const TEMPO_LETRA = 45;
const MAX_REVELAR = 7_000;
export const TEMPO_SINO = 1_000; // quanto cada batida do sino tira do relógio
const MIN_SINO = 5_000; // o sino nunca deixa menos que isso
const MAX_SINO = 5; // batidas por rodada
const ESPERA_SINO = 1_200;
export const TEMPO_ROLETA = 7_000; // a rodada abre com a roleta na frente das cartas

// Regras que a roleta sorteia, na ordem das fatias.
export const REGRAS = [
  { id: 'passar', nome: 'Passa pra esquerda', texto: 'Cada um passa uma carta da mão para quem está à esquerda.' },
  { id: 'mesa', nome: 'A mesa vota', texto: 'Ninguém é juiz. Todo mundo joga e a mesa vota na pior.' },
  { id: 'dobro', nome: 'Vale o dobro', texto: 'Quem ganhar esta rodada leva 2 pontos.' },
  { id: 'maos', nome: 'Troca de mãos', texto: 'Cada um entregou a mão inteira para quem está à esquerda.' },
  { id: 'assalto', nome: 'Assalto', texto: 'Quem ganhar ainda rouba 1 ponto de quem está na frente.' },
  { id: 'cegas', nome: 'Às cegas', texto: 'As cartas da mão estão viradas. Joga sem ver.' },
  { id: 'vizinho', nome: 'Ganha o vizinho', texto: 'O ponto vai para quem está à esquerda de quem vencer.' },
  { id: 'extra', nome: 'Carta a mais', texto: 'Todo mundo joga uma carta a mais do que a pergunta pede.' },
  { id: 'sorteio', nome: 'Deus decide', texto: 'Ninguém é juiz. Todo mundo joga e o vencedor sai no sorteio.' },
  { id: 'aberta', nome: 'Sem segredo', texto: 'O juiz vê quem jogou cada carta.' },
  { id: 'nova', nome: 'Mão nova', texto: 'Todo mundo jogou a mão fora e pegou outra.' },
  { id: 'virada', nome: 'Virada', texto: 'Se quem está em último ganhar, leva 3 pontos.' },
  { id: 'propina', nome: 'Propina', texto: 'O juiz também ganha 1 ponto nesta rodada.' },
];
const SEM_JUIZ = ['mesa', 'sorteio'];
const NOMES_ROBOS = ['Tia Neide', 'Robson', 'Dona Marlene', 'Juninho', 'Seu Osvaldo', 'Creuza', 'Cleiton', 'Vó Dirce', 'Genival'];
export const GESTOS = ['acenar', 'rir', 'bater', 'apontar', 'chorar', 'aplaudir', 'rezar', 'dancar']; // na ordem de jogo/gestos.gd
const ESPERA_GESTO = 900;
const ESPERA_APONTAR = 50; // ms entre uma direção e a próxima
const EM_RODADA = ['passando', 'jogando', 'revelando', 'julgando', 'votando'];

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

export const limpar = (v, max) =>
  typeof v === 'string' ? v.replace(/[\u0000-\u001f\u007f]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, max) : '';

export const limparPerguntas = (lista, max = MAX_CARTAS) => limparLista(lista, max).map(normalizarPergunta);
const limparLista = (lista, max) =>
  [...new Set((Array.isArray(lista) ? lista : []).slice(0, max).map((t) => limpar(t, MAX_TEXTO)).filter(Boolean))];

const chave = (c) => `${c.imagem ?? ''}|${c.texto}`;
const semRepetir = (cartas) => [...new Map(cartas.map((c) => [chave(c), c])).values()];

// Resposta: só texto, ou { texto, imagem }, onde imagem é o hash do arquivo. O texto pode faltar se houver imagem.
export const limparRespostas = (lista, max = MAX_CARTAS) => {
  let imagens = 0;
  return semRepetir((Array.isArray(lista) ? lista : []).slice(0, max).map((r) => {
    const texto = limpar(typeof r === 'string' ? r : r?.texto, MAX_TEXTO);
    const comImagem = typeof r?.imagem === 'string' && /^[0-9a-f]{64}$/.test(r.imagem) && ++imagens <= MAX_IMAGENS;
    return comImagem ? { texto, imagem: r.imagem } : { texto };
  }).filter((c) => c.texto || c.imagem));
};

export const normalizarPergunta = (t) => t.replace(/_{2,}/g, '____');
export const lacunas = (t) => Math.min(3, Math.max(1, (t.match(/____/g) || []).length));

const quantas = (n, nome) => `${n} ${nome}${n === 1 ? '' : 's'}`;

export class Sala {
  constructor(codigo, baralhos, fama = new Fama()) {
    this.codigo = codigo;
    // As cartas de quem está na sala entram em qualquer opção.
    const juntar = (campo) => baralhos.flatMap((b) => b[campo]);
    this.opcoes = [
      ...baralhos,
      { id: 'todos', nome: 'Tudo junto', texto: 'Todos os baralhos do jogo misturados.', perguntas: juntar('perguntas'), respostas: juntar('respostas'), pesadas: { perguntas: baralhos.flatMap((b) => b.pesadas.perguntas), respostas: baralhos.flatMap((b) => b.pesadas.respostas) } },
      { id: 'nossas', nome: 'Só as nossas', texto: 'Só as cartas que vocês escreveram.', perguntas: [], respostas: [], pesadas: { perguntas: [], respostas: [] } },
    ];
    this.oficina = null; // o baralho da oficina da Steam que quem criou a sala escolheu
    this.fama = fama;
    this.jogadores = [];
    this.dono = null;
    this.config = { cenario: CENARIOS[0], meta: 5, baralho: this.opcoes[0].id, peso: 'pesado', rodadas: 0, tempo: 20, roleta: REGRAS.map((r) => r.id), revelar: true };
    this.plateia = new Plateia();
    this.proximoId = 1;
    this.imagens = new Map(); // hash -> bytes do JPEG
    this.prazoImagens = 0;
    this.tempoJogada = null; // em ms, no lugar do tempo escolhido na sala (para os testes)
    this.tempoRoleta = TEMPO_ROLETA;
    this.zerar();
  }

  zerar() {
    this.fase = 'lobby';
    this.rodada = 0;
    this.feitas = 0; // rodadas que chegaram ao fim: a anulada não conta na partida rápida
    this.juiz = null;
    this.pergunta = null;
    this.jogadas = new Map();
    this.ordem = [];
    this.mostradas = 0; // quantas respostas já apareceram
    this.batidas = 0; // do sino, nesta rodada
    this.bateu = 0;
    this.vencedores = []; // autores das jogadas escolhidas
    this.ganhos = new Map(); // pontos que cada um ganhou ou perdeu na rodada
    this.subiram = []; // cartas que subiram de nível na rodada
    this.derrubadas = []; // lendárias que perderam na rodada
    this.noite = []; // as respostas que venceram cada rodada, para o pódio
    this.regra = null;
    this.regraDaPlateia = false; // se a regra da rodada saiu do voto
    this.favorita = null; // autor da resposta preferida da plateia
    this.plateia.urna = null;
    this.plateia.favoritas.clear();
    this.passadas = new Map(); // quem passa -> id da carta, que fica na mão até todos escolherem
    this.votos = new Map(); // quem vota -> autor da jogada
    this.automatica = false; // se o relógio escolheu no lugar do juiz ou de algum votante
    this.prazo = 0; // quando acaba o tempo da jogada atual
    this.duracao = 0; // o tempo da jogada atual inteiro, em ms
    this.abertura = 0; // até quando a roleta fica na frente das cartas
    for (const j of this.jogadores) { j.pontos = 0; j.mao = []; j.trocou = false; }
  }

  achar(id) { return this.jogadores.find((j) => j.id === id); }
  online() { return this.jogadores.filter((j) => j.online); }
  // Sem nenhuma pessoa, ou com uma só e nenhum robô, a partida fica parada.
  parada() { return this.online().length < 2 || !this.online().some((j) => !j.robo); }

  entrar(nome, figura) {
    const base = limpar(nome, 16) || falha('Escreve teu nome primeiro.');
    // Antes de começar, gente de verdade toma o lugar de um robô.
    const robo = this.fase === 'lobby' && this.jogadores.length >= MAX_JOGADORES && this.jogadores.findLast((j) => j.robo);
    if (robo) this.sair(robo.id);
    const j = this.sentar(base, figura);
    this.dono ??= j.id;
    if (this.fase !== 'lobby' && this.fase !== 'fim') this.completarMao(j);
    return j;
  }

  // A figura pedida, ou a próxima que ninguém da mesa está usando.
  figuraLivre(pedida) {
    const usadas = new Set(this.jogadores.map((j) => j.figura));
    for (let k = 0; k < FIGURAS; k++) if (!usadas.has((pedida + k) % FIGURAS)) return (pedida + k) % FIGURAS;
  }

  trocarFigura(id, qual) {
    const j = this.achar(id);
    if (this.fase !== 'lobby') falha('Dá pra trocar de boneco só antes de começar.');
    if (!Number.isInteger(qual) || qual < 0 || qual >= FIGURAS) falha('Esse boneco não existe.');
    const outro = this.jogadores.find((x) => x !== j && x.figura === qual);
    if (outro && !outro.robo) falha(`${outro.nome} já está com esse boneco.`);
    // Robô não escolhe: ele cede o lugar e fica com o boneco que a pessoa largou.
    if (outro) outro.figura = j.figura;
    j.figura = qual;
  }

  sentar(base, figura) {
    if (this.jogadores.length >= MAX_JOGADORES) falha('A sala está cheia.');
    let final = base;
    for (let n = 2; this.jogadores.some((j) => j.nome.toLowerCase() === final.toLowerCase()); n++) final = `${base} ${n}`;
    const j = { id: this.proximoId++, token: randomUUID(), nome: final, figura: this.figuraLivre(Number.isInteger(figura) && figura >= 0 ? figura % FIGURAS : randomInt(FIGURAS)), online: true, pontos: 0, mao: [], perguntas: [], respostas: [] };
    this.jogadores.push(j);
    return j;
  }

  porRobo(id) {
    if (id !== this.dono) falha('Só quem criou a sala chama robô.');
    if (this.fase !== 'lobby') falha('Robô só entra antes de começar.');
    const livre = NOMES_ROBOS.find((n) => !this.jogadores.some((j) => j.nome === n)) ?? 'Robô';
    this.sentar(livre).robo = true;
  }

  tirarRobo(id) {
    if (id !== this.dono) falha('Só quem criou a sala tira robô.');
    if (this.fase !== 'lobby') falha('Dá pra tirar robô só antes de começar.');
    const robo = this.jogadores.findLast((j) => j.robo);
    if (robo) this.sair(robo.id);
  }

  voltar(token) {
    const j = this.jogadores.find((x) => x.token === token);
    if (!j) return;
    // Se o jogo estava parado, quem volta ganha o tempo inteiro.
    if (!j.online && this.parada()) this.marcarPrazo();
    j.online = true;
    j.subindo = false;
    return j;
  }

  // Entre uma partida e outra, quem criou a sala chama alguém da live que está na fila.
  // O lugar fica guardado enquanto o jogo abre no aparelho da pessoa.
  chamar(id, pessoa) {
    if (id !== this.dono) falha('Só quem criou a sala chama alguém.');
    if (this.fase !== 'lobby') falha('Dá pra chamar alguém só antes de começar.');
    if (!pessoa?.quer) falha('Essa pessoa já saiu da fila.');
    const j = this.entrar(pessoa.nome);
    pessoa.quer = 0;
    j.online = false;
    j.subindo = true;
    return j;
  }

  pedirParaJogar(pessoa) { pessoa.quer ||= ++this.plateia.vez; }

  // Devolve false se a pessoa está fazendo um gesto em cima do outro.
  fazerGesto(id, n) {
    const j = this.achar(id);
    if (!GESTOS[n] || Date.now() - (j.gesticulou ?? 0) < ESPERA_GESTO) return false;
    j.gesticulou = Date.now();
    return true;
  }

  // Para onde alguém aponta: uma pessoa, ou um ponto a partir do banco de quem aponta. Devolve null se não vale.
  apontar(id, m) {
    const j = this.achar(id);
    if (m.fim) {
      if (!j.apontou) return null;
      j.apontou = 0;
      return { fim: true };
    }
    if (Date.now() - (j.apontou ?? 0) < ESPERA_APONTAR) return null;
    let onde;
    if (Number.isInteger(m.para)) {
      if (m.para === id || !this.achar(m.para)) return null;
      onde = { para: m.para };
    } else {
      const p = [m.x, m.y, m.z];
      if (!p.every((v) => Number.isFinite(v) && Math.abs(v) <= 12)) return null;
      const [x, y, z] = p.map((v) => Math.round(v * 100) / 100);
      onde = { x, y, z };
    }
    j.apontou = Date.now();
    return onde;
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
    if (this.juiz === id && EM_RODADA.includes(this.fase)) this.anular();
  }

  sair(id) {
    const j = this.achar(id);
    if (!j) return;
    const eraJuiz = this.juiz === id;
    const emJogo = EM_RODADA.includes(this.fase);
    const indice = this.jogadores.indexOf(j);
    this.jogadores.splice(indice, 1);
    this.descarte?.push(...j.mao);
    if (emJogo && this.jogadas.has(id)) {
      this.descarte.push(...this.jogadas.get(id));
      this.jogadas.delete(id);
      if (this.ordem.includes(id) && this.ordem.indexOf(id) < this.mostradas && this.mostradas > 1) this.mostradas--;
      this.ordem = this.ordem.filter((x) => x !== id);
    }
    this.passadas.delete(id);
    this.votos.delete(id);
    // Quem tinha votado em quem saiu vota de novo.
    if (this.fase === 'votando') for (const [quem, autor] of this.votos) if (autor === id) this.votos.delete(quem);
    this.limparImagens();
    if (this.dono === id) this.passarDono();
    if (eraJuiz) {
      // O próximo da fila herda a vez.
      this.indiceJuiz = indice - 1;
      this.juiz = null;
      if (emJogo) return this.anular();
    } else if (indice <= this.indiceJuiz) this.indiceJuiz--;
    if (['revelando', 'julgando', 'votando'].includes(this.fase) && this.ordem.length === 0) return this.anular();
    this.mostradas = Math.min(this.mostradas, this.ordem.length);
    this.verificar();
  }

  passarDono() {
    const gente = this.jogadores.filter((j) => !j.robo);
    this.dono = (gente.find((j) => j.online) ?? gente[0])?.id ?? null;
  }

  definirCartas(id, perguntas, respostas) {
    const j = this.achar(id);
    j.perguntas = limparPerguntas(perguntas);
    j.respostas = limparRespostas(respostas);
    this.limparImagens();
    if (this.imagensQueFaltam(j).length) this.prazoImagens = Date.now() + ESPERA_IMAGENS;
  }

  // O baralho da oficina vai do aparelho de quem criou a sala para o servidor, e os outros não precisam assinar.
  // Só um por vez: o novo entra no lugar do anterior.
  porOficina(id, { item, nome, perguntas, respostas }) {
    if (id !== this.dono) falha('Só quem criou a sala escolhe o baralho.');
    if (this.fase !== 'lobby') falha('Dá pra mudar só antes de começar.');
    const b = {
      id: 'oficina', item: /^\d{1,20}$/.test(item) ? item : '', nome: limpar(nome, 40) || 'Baralho da oficina', texto: 'Da oficina da Steam.',
      perguntas: limparPerguntas(perguntas, MAX_OFICINA.perguntas), respostas: [], comFoto: limparRespostas(respostas, MAX_OFICINA.respostas),
      pesadas: { perguntas: [], respostas: [] },
    };
    if (!b.perguntas.length && !b.comFoto.length) falha('Esse baralho está vazio.');
    b.texto = `Da oficina da Steam, com ${quantas(b.perguntas.length, 'pergunta')} e ${quantas(b.comFoto.length, 'resposta')}.`;
    this.oficina = b;
    this.opcoes = [...this.opcoes.filter((o) => o.id !== 'oficina'), b];
    this.config.baralho = b.id;
    this.limparImagens();
    if (this.imagensQueFaltam(this.achar(id)).length) this.prazoImagens = Date.now() + ESPERA_IMAGENS;
  }

  imagensQueFaltam(j) {
    const cartas = [...j.respostas, ...(j.id === this.dono ? this.oficina?.comFoto ?? [] : [])];
    return [...new Set(cartas.map((c) => c.imagem).filter((i) => i && !this.imagens.has(i)))];
  }

  guardarImagem(id, hash, bytes) {
    if (!this.imagensQueFaltam(this.achar(id)).includes(hash)) falha('Essa imagem não é de nenhuma carta tua.');
    if (this.imagens.size >= MAX_IMAGENS_SALA) falha('A sala já tem imagens demais.');
    this.imagens.set(hash, bytes);
  }

  // Durante a partida o baralho ainda pode usar a imagem de uma carta apagada ou de quem saiu.
  limparImagens() {
    if (this.fase !== 'lobby') return;
    const usadas = new Set([...this.jogadores.flatMap((j) => j.respostas), ...(this.oficina?.comFoto ?? [])].map((c) => c.imagem));
    for (const hash of this.imagens.keys()) if (!usadas.has(hash)) this.imagens.delete(hash);
  }

  configurar(id, { cenario, meta, rodadas, baralho, peso, tempo, roleta, revelar }) {
    if (id !== this.dono) falha('Só quem criou a sala muda isso.');
    if (this.fase !== 'lobby') falha('Dá pra mudar só antes de começar.');
    if (CENARIOS.includes(cenario)) this.config.cenario = cenario;
    if (METAS.includes(meta)) this.config.meta = meta;
    if (RODADAS.includes(rodadas)) this.config.rodadas = rodadas;
    if (PESOS.includes(peso)) this.config.peso = peso;
    if (this.opcoes.some((b) => b.id === baralho)) this.config.baralho = baralho;
    if (TEMPOS.includes(tempo)) this.config.tempo = tempo;
    if (typeof revelar === 'boolean') this.config.revelar = revelar;
    if (Array.isArray(roleta)) this.config.roleta = REGRAS.map((r) => r.id).filter((r) => roleta.includes(r));
  }

  iniciar(id) {
    if (id !== this.dono) falha('Só quem criou a sala pode começar.');
    if (this.fase !== 'lobby') falha('O jogo já começou.');
    const n = this.online().length;
    if (n < MIN_JOGADORES) falha(`Precisa de pelo menos ${MIN_JOGADORES} pessoas.`);
    const enviando = Date.now() < this.prazoImagens && this.online().find((j) => this.imagensQueFaltam(j).length);
    if (enviando) falha(`As imagens de ${enviando.nome} ainda estão chegando. Tenta de novo em alguns segundos.`);
    const base = this.opcoes.find((b) => b.id === this.config.baralho);
    const daCasa = (campo) => (this.config.peso === 'leve' ? base[campo] : [...base[campo], ...base.pesadas[campo]]);
    const perguntas = [...new Set([...daCasa('perguntas'), ...this.jogadores.flatMap((j) => j.perguntas)])];
    // Imagem que não chegou a tempo: a carta entra só com o texto, ou fica de fora se não tiver texto.
    const respostas = semRepetir([
      ...daCasa('respostas').map((texto) => ({ texto })),
      ...[...(base.comFoto ?? []), ...this.jogadores.flatMap((j) => j.respostas)].map((c) => (this.imagens.has(c.imagem) ? c : { texto: c.texto })).filter((c) => c.texto || c.imagem),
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

  // Nunca repete a regra da rodada anterior, a não ser que só haja uma. Sem nenhuma, a rodada é normal.
  sortearRegra() {
    const { roleta } = this.config;
    const opcoes = roleta.length > 1 ? roleta.filter((r) => r !== this.regra) : roleta;
    return opcoes.length ? opcoes[randomInt(opcoes.length)] : null;
  }

  novaRodada() {
    this.rodada++;
    this.automatica = false;
    const escolhida = this.plateia.fecharUrna();
    this.plateia.favoritas.clear();
    this.favorita = null;
    this.regra = escolhida ?? this.sortearRegra();
    this.regraDaPlateia = !!escolhida;
    this.plateia.abrirUrna(this.config.roleta, this.regra);
    this.fase = this.regra === 'passar' ? 'passando' : 'jogando';
    this.jogadas = new Map();
    this.passadas = new Map();
    this.votos = new Map();
    this.ordem = [];
    this.mostradas = 0;
    this.batidas = 0;
    this.vencedores = []; // autores das jogadas escolhidas
    this.ganhos = new Map(); // pontos que cada um ganhou ou perdeu na rodada
    this.subiram = [];
    this.derrubadas = [];
    const n = this.jogadores.length;
    const atual = this.jogadores.findIndex((j) => j.id === this.juiz);
    if (atual >= 0) this.indiceJuiz = atual;
    if (SEM_JUIZ.includes(this.regra)) this.juiz = null; // a vez de ser juiz fica guardada para a rodada seguinte
    else {
      for (let k = 1; k <= n; k++) {
        const i = (this.indiceJuiz + k + n) % n;
        if (this.jogadores[i].online || k === n) { this.indiceJuiz = i; break; }
      }
      this.juiz = this.jogadores[this.indiceJuiz]?.id ?? null;
    }
    if (!this.montePerguntas.length) this.montePerguntas = embaralhar(this.todasPerguntas);
    this.pergunta = this.montePerguntas.pop();
    if (this.regra === 'nova') for (const j of this.jogadores) this.descarte.push(...j.mao.splice(0));
    for (const j of this.jogadores) this.completarMao(j);
    if (this.regra === 'maos') {
      const maos = this.jogadores.map((j) => j.mao);
      this.jogadores.forEach((j, i) => { j.mao = maos.at(i - 1); });
    }
    if (this.regra === 'cegas') for (const j of this.jogadores) j.mao = embaralhar(j.mao);
    const extra = this.regra ? this.tempoRoleta : 0;
    this.marcarPrazo(extra);
    this.abertura = Date.now() + extra;
  }

  marcarPrazo(extra = 0) {
    this.duracao = this.fase === 'revelando' ? this.tempoDeLer() : this.tempoJogada ?? this.config.tempo * 1000;
    // Com a mesa cheia há mais o que ler antes de escolher.
    if (['julgando', 'votando'].includes(this.fase)) this.duracao += TEMPO_LEITURA * Math.max(0, this.ordem.length - 4);
    this.prazo = Date.now() + this.duracao + extra;
  }

  emRodada() { return EM_RODADA.includes(this.fase); }

  // Quantas cartas cada um joga nesta rodada.
  quantas() { return this.pergunta ? lacunas(this.pergunta) + (this.regra === 'extra' ? 1 : 0) : 0; }

  anular() {
    for (const [id, cartas] of this.jogadas) this.achar(id)?.mao.push(...cartas);
    this.jogadas = new Map();
    if (this.jogadores.length) this.novaRodada();
  }

  passar(id, carta) {
    if (this.fase !== 'passando') falha('Agora não dá pra passar carta.');
    if (this.passadas.has(id)) falha('Tu já escolheu a carta que vai passar.');
    if (!this.achar(id).mao.some((c) => c.id === carta)) falha('Essa carta não está na tua mão.');
    this.passadas.set(id, carta);
    this.verificar();
  }

  // A roda é só de quem escolheu: quem caiu não perde nem ganha carta. À esquerda está o próximo da lista.
  trocarCartas() {
    const roda = this.jogadores.filter((j) => this.passadas.has(j.id));
    const cartas = roda.map((j) => {
      const i = j.mao.findIndex((c) => c.id === this.passadas.get(j.id));
      return j.mao.splice(i, 1)[0];
    });
    cartas.forEach((c, i) => roda[(i + 1) % roda.length].mao.push(c));
    this.fase = 'jogando';
    this.marcarPrazo();
  }

  jogar(id, ids) {
    if (this.fase !== 'jogando') falha('Agora não dá pra jogar carta.');
    if (id === this.juiz) falha('Nesta rodada tu é o juiz.');
    if (this.jogadas.has(id)) falha('Tu já jogou nesta rodada.');
    const j = this.achar(id);
    const n = this.quantas();
    if (!Array.isArray(ids) || ids.length !== n || new Set(ids).size !== n) falha(`Escolhe ${n} carta(s).`);
    const cartas = ids.map((c) => j.mao.find((m) => m.id === c) ?? falha('Essa carta não está na tua mão.'));
    j.mao = j.mao.filter((m) => !ids.includes(m.id));
    this.jogadas.set(id, cartas);
    this.verificar();
  }

  // Uma vez por partida, cada um troca as cartas que não servem. As que saíram não voltam na mesma troca.
  trocarMao(id, ids) {
    if (this.fase !== 'jogando' || id === this.juiz || this.jogadas.has(id)) falha('Dá pra trocar só na hora de jogar.');
    if (this.regra === 'cegas') falha('Às cegas não dá pra trocar.');
    const j = this.achar(id);
    if (j.trocou) falha('Tu já trocou cartas nesta partida.');
    if (!Array.isArray(ids) || !ids.length || new Set(ids).size !== ids.length) falha('Escolhe as cartas que vão sair.');
    const saem = ids.map((c) => j.mao.find((m) => m.id === c) ?? falha('Essa carta não está na tua mão.'));
    j.mao = j.mao.filter((m) => !ids.includes(m.id));
    j.trocou = true;
    this.completarMao(j);
    this.descarte.push(...saem);
    this.completarMao(j);
  }

  // Segue o jogo quando ninguém que está na mesa falta fazer a sua parte.
  verificar() {
    if (!this.online().length || !this.online().every((j) => this.pronto(j))) return;
    if (this.fase === 'passando') this.trocarCartas();
    else if (this.fase === 'jogando' && this.jogadas.size) this.julgar();
    else if (this.fase === 'votando' && (this.votos.size || this.ordem.length === 1)) this.apurar();
  }

  pronto(j) {
    switch (this.fase) {
      case 'passando': return this.passadas.has(j.id) || !j.mao.length;
      case 'jogando': return j.id === this.juiz || this.jogadas.has(j.id);
      case 'votando': return this.votos.has(j.id) || !this.ordem.some((autor) => autor !== j.id);
      default: return false;
    }
  }

  julgar() {
    this.ordem = embaralhar([...this.jogadas.keys()]);
    this.mostradas = this.ordem.length;
    if (!this.config.revelar) return this.decidir();
    this.fase = 'revelando';
    this.mostradas = 1;
    this.marcarPrazo();
  }

  // Quanto a resposta que acabou de aparecer fica sozinha na mesa: dá para ler e rir.
  tempoDeLer() {
    const cartas = this.jogadas.get(this.ordem[this.mostradas - 1]) ?? [];
    const letras = cartas.reduce((n, c) => n + c.texto.length, 0);
    const foto = cartas.some((c) => c.imagem) ? 1_500 : 0;
    return this.tempoRevelar ?? Math.min(MAX_REVELAR, TEMPO_REVELAR + foto + letras * TEMPO_LETRA);
  }

  // Quem passa para a próxima: o juiz ou, sem juiz, quem criou a sala. Sem ninguém, o relógio passa.
  mostrarProxima(id) {
    if (this.fase !== 'revelando') return;
    if (id !== undefined && id !== (this.juiz ?? this.dono)) falha('Quem passa as respostas é o juiz.');
    if (this.mostradas >= this.ordem.length) return this.decidir();
    this.mostradas++;
    this.marcarPrazo();
  }

  // O juiz apressa quem falta. Devolve os ids de quem está sendo apressado.
  tocarSino(id) {
    if (id !== this.juiz || this.fase !== 'jogando') falha('O sino é do juiz, enquanto o pessoal escolhe.');
    if (Date.now() < this.abertura || Date.now() - this.bateu < ESPERA_SINO || this.batidas >= MAX_SINO) return [];
    const faltam = this.online().filter((j) => !this.pronto(j)).map((j) => j.id);
    if (!faltam.length) return [];
    this.batidas++;
    this.bateu = Date.now();
    this.prazo = Math.min(this.prazo, Math.max(Date.now() + MIN_SINO, this.prazo - TEMPO_SINO));
    return faltam;
  }

  decidir() {
    this.fase = this.regra === 'mesa' ? 'votando' : 'julgando';
    this.marcarPrazo();
    if (this.fase === 'votando' && this.ordem.length === 1) this.apurar();
    if (this.regra === 'sorteio') this.premiar([this.ordem[randomInt(this.ordem.length)]]);
  }

  escolher(id, indice) {
    if (this.fase !== 'julgando') falha('Ainda não é hora de escolher.');
    if (id !== this.juiz) falha('Só o juiz escolhe.');
    this.premiar([this.ordem[indice] ?? falha('Escolha inválida.')]);
  }

  votar(id, indice) {
    if (this.fase !== 'votando') falha('Agora não é hora de votar.');
    if (this.votos.has(id)) falha('Tu já votou.');
    const autor = this.ordem[indice] ?? falha('Voto inválido.');
    if (autor === id) falha('Não vale votar em ti.');
    this.votos.set(id, autor);
    this.verificar();
  }

  contarVotos(autor) { return [...this.votos.values()].filter((a) => a === autor).length; }

  // No empate, todos os mais votados pontuam.
  apurar() {
    const maior = Math.max(...this.ordem.map((a) => this.contarVotos(a)));
    this.premiar(this.ordem.filter((a) => this.contarVotos(a) === maior));
  }

  premiar(autores) {
    const pontos = this.jogadores.map((j) => j.pontos);
    const ultimo = Math.min(...pontos);
    const temUltimo = ultimo < Math.max(...pontos);
    this.vencedores = autores;
    for (const a of autores) {
      const i = this.jogadores.findIndex((j) => j.id === a);
      const j = this.jogadores[i];
      if (this.regra === 'vizinho') this.pontuar(this.jogadores[(i + 1) % this.jogadores.length], 1);
      else if (this.regra === 'dobro') this.pontuar(j, 2);
      else if (this.regra === 'virada' && temUltimo && j.pontos === ultimo) this.pontuar(j, 3);
      else this.pontuar(j, 1);
      if (this.regra === 'assalto') this.assaltar(j);
    }
    const juiz = this.regra === 'propina' && this.achar(this.juiz);
    if (juiz) this.pontuar(juiz, 1);
    // A preferida da plateia ganha 1 ponto, mesmo que o juiz tenha escolhido outra.
    this.favorita = maisVotado([...this.plateia.favoritas.values()].filter((a) => this.jogadas.has(a) && this.achar(a)));
    if (this.favorita !== null) this.pontuar(this.achar(this.favorita), 1);
    const disputada = this.regra !== 'sorteio' && !this.automatica;
    // Vencer uma lendária dos outros vale 1 ponto a mais.
    this.derrubadas = !disputada ? [] : [...this.jogadas].filter(([a]) => !autores.includes(a))
      .flatMap(([, cartas]) => cartas).filter((c) => this.fama.nivelResposta(c) === 3).map(({ texto, imagem }) => ({ texto, imagem, nivel: 3 }));
    if (this.derrubadas.length) for (const a of autores) this.pontuar(this.achar(a), 1);
    this.subiram = this.fama.registrar([...this.jogadas].map(([a, cartas]) => ({ cartas, venceu: autores.includes(a) })), disputada);
    for (const a of autores) {
      this.noite.push({
        pergunta: this.pergunta, cartas: this.jogadas.get(a).map(({ texto, imagem }) => ({ texto, imagem })), autor: this.achar(a)?.nome ?? 'Quem saiu',
        escolhida: disputada, votos: this.regra === 'mesa' ? this.contarVotos(a) : 0,
      });
    }
    for (const cartas of this.jogadas.values()) this.descarte.push(...cartas);
    this.feitas++;
    this.fase = this.campeoes().length ? 'fim' : 'resultado';
  }

  // Quem já venceu a partida: quem chegou aos pontos ou, na rápida, quem tem mais quando acabam as rodadas.
  campeoes() {
    const { rodadas, meta } = this.config;
    if (rodadas && this.feitas < rodadas) return [];
    const minimo = rodadas ? Math.max(...this.jogadores.map((j) => j.pontos)) : meta;
    return this.jogadores.filter((j) => j.pontos >= minimo).map((j) => j.id);
  }

  pontuar(j, n) {
    j.pontos += n;
    this.ganhos.set(j.id, (this.ganhos.get(j.id) ?? 0) + n);
  }

  // A vítima é quem tem mais pontos entre os outros; no empate, uma delas no sorteio.
  assaltar(ladrao) {
    const outros = this.jogadores.filter((j) => j !== ladrao && j.pontos > 0);
    if (!outros.length) return;
    const maior = Math.max(...outros.map((j) => j.pontos));
    const [vitima] = embaralhar(outros.filter((j) => j.pontos === maior));
    this.pontuar(vitima, -1);
    this.pontuar(ladrao, 1);
  }

  proxima(id) {
    if (this.fase !== 'resultado') return;
    if (id !== undefined && id !== this.dono && id !== this.juiz) falha('Espera o juiz ou quem criou a sala.');
    this.novaRodada();
  }

  // A plateia escolhe a resposta preferida enquanto a mesa decide. Dá para trocar de voto. Número que ainda
  // não apareceu na mesa não vale.
  votarFavorita(pessoa, indice) {
    const autor = ['revelando', 'julgando', 'votando'].includes(this.fase) && this.ordem.slice(0, this.mostradas)[indice];
    if (autor) this.plateia.favoritas.set(pessoa, autor);
    return !!autor;
  }

  // Acabou o tempo: o jogo escolhe no sorteio por quem está na mesa e ainda não agiu.
  esgotar() {
    if (!this.emRodada() || !this.online().length) return;
    const { fase } = this;
    if (fase === 'revelando') return this.mostrarProxima();
    if (fase === 'julgando') return this.escolherPor(this.achar(this.juiz));
    for (const j of this.online()) {
      if (this.fase !== fase) return; // a última escolha já fez o jogo seguir
      if (this.falta(j)) this.escolherPor(j);
    }
    if (this.fase !== fase) return;
    // Alguém ficou sem cartas para jogar, ou só o juiz está na mesa.
    if (fase === 'jogando' && this.jogadas.size) this.julgar();
    else this.marcarPrazo();
  }

  // Se a pessoa (ou o robô) ainda tem o que escolher nesta fase, e consegue.
  falta(j) {
    if (this.fase === 'revelando') return false;
    if (this.fase === 'julgando') return j.id === this.juiz;
    return this.emRodada() && !this.pronto(j) && (this.fase !== 'jogando' || j.mao.length >= this.quantas());
  }

  // Escolhe no sorteio: serve para quem deixou o tempo acabar e para os robôs.
  escolherPor(j) {
    if (this.fase === 'julgando' || this.fase === 'votando') this.automatica = true;
    if (this.fase === 'julgando') this.premiar([this.ordem[randomInt(this.ordem.length)]]);
    else if (this.fase === 'passando') this.passar(j.id, j.mao[randomInt(j.mao.length)].id);
    else if (this.fase === 'votando') this.votar(j.id, this.ordem.indexOf(embaralhar(this.ordem.filter((a) => a !== j.id))[0]));
    else this.jogar(j.id, embaralhar(j.mao).slice(0, this.quantas()).map((c) => c.id));
  }

  roboDaVez() {
    const robos = this.jogadores.filter((j) => j.robo && this.falta(j));
    return robos[randomInt(robos.length || 1)];
  }

  // Quanto o próximo robô espera para agir, em ms: a roleta termina e dá tempo de ler as respostas.
  pausaDoRobo() {
    if (this.fase === 'julgando') return this.config.revelar ? 4_000 : 3_000 + 1_000 * this.ordem.length;
    return Math.max(0, this.abertura - Date.now()) + 700 + randomInt(1_100);
  }

  denovo(id) {
    if (id !== this.dono) falha('Só quem criou a sala pode recomeçar.');
    if (this.fase !== 'fim') return;
    this.jogadores = this.jogadores.filter((j) => j.online);
    this.zerar();
    this.limparImagens();
  }

  // As três respostas que aparecem no pódio. Primeiro as que alguém escolheu de verdade, depois as de
  // nível mais alto, as mais votadas e as mais recentes.
  melhores() {
    const nota = (m) => [m.escolhida ? 1 : 0, Math.max(...m.cartas.map((c) => this.fama.nivelResposta(c))), m.votos, m.ordem];
    return this.noite
      .map((m, ordem) => ({ ...m, ordem }))
      .sort((a, b) => { const x = nota(a), y = nota(b); const i = x.findIndex((v, k) => v !== y[k]); return i < 0 ? 0 : y[i] - x[i]; })
      .slice(0, 3)
      .map(({ pergunta, cartas, autor }) => ({ pergunta, autor, cartas: cartas.map((c) => ({ ...c, nivel: this.fama.nivelResposta(c) })) }));
  }

  // Cada pessoa recebe só o que pode ver: ninguém recebe a mão dos outros,
  // e os autores das respostas só aparecem depois da escolha.
  // Sem id, é a tela de palco: vê a mesa toda e nenhuma mão.
  estadoPara(id = 0) {
    const eu = this.achar(id) ?? { mao: [] };
    const revelado = this.fase === 'resultado' || this.fase === 'fim';
    const soma = (campo) => this.jogadores.reduce((t, j) => t + j[campo].length, 0);
    const comNivel = (c) => ({ ...c, nivel: this.fama.nivelResposta(c) });
    return {
      t: 'estado', codigo: this.codigo, fase: this.fase, rodada: this.rodada,
      eu: id, dono: this.dono, juiz: this.juiz, config: this.config,
      minimo: MIN_JOGADORES,
      baralhos: this.opcoes.map(({ id, nome, texto, item }) => ({ id, nome, texto, ...(item !== undefined && { item }) })),
      nossas: { perguntas: soma('perguntas'), respostas: soma('respostas') },
      jogadores: this.jogadores.map((j) => ({ id: j.id, nome: j.nome, figura: j.figura, robo: !!j.robo, subindo: !!j.subindo, pontos: j.pontos, online: j.online, jogou: this.jogadas.has(j.id), pronto: this.pronto(j), ganhou: this.ganhos.get(j.id) ?? 0 })),
      regras: REGRAS, tempos: TEMPOS, metas: METAS, rodadas: RODADAS,
      feitas: this.feitas, campeoes: this.fase === 'fim' ? this.campeoes() : [],
      trocou: !!eu.trocou,
      roleta: REGRAS.filter((r) => this.config.roleta.includes(r.id)), regra: this.regra, regraDaPlateia: this.regraDaPlateia,
      respostas: this.ordem.length,
      urna: this.plateia.regrasDaUrna(), canal: this.plateia.canal,
      pergunta: this.pergunta,
      subiram: this.subiram,
      derrubadas: this.derrubadas,
      melhores: this.fase === 'fim' ? this.melhores() : [],
      lacunas: this.quantas(),
      mao: this.regra === 'cegas' && this.fase === 'jogando' ? eu.mao.map(({ id }) => ({ id, texto: '', oculta: true })) : eu.mao.map(comNivel),
      jogadas: ['revelando', 'julgando', 'votando'].includes(this.fase) || revelado
        ? this.ordem.filter((a) => this.jogadas.has(a)).slice(0, this.mostradas).map((a) => ({
            cartas: this.jogadas.get(a).map(({ texto, imagem }) => comNivel({ texto, imagem })),
            ...((revelado || (id && this.regra === 'aberta')) && { autor: this.achar(a)?.nome ?? 'Quem saiu' }),
            ...(revelado && { venceu: this.vencedores.includes(a), favorita: this.favorita === a }),
            ...(revelado && this.regra === 'mesa' && { votos: this.contarVotos(a) }),
          }))
        : [],
      resta: this.emRodada() ? Math.max(0, this.prazo - Date.now()) : 0, // ms até acabar o tempo
      duracao: this.duracao,
      sinos: MAX_SINO - this.batidas,
      minha: this.ordem.filter((a) => this.jogadas.has(a)).indexOf(id),
      vencedores: this.vencedores,
    };
  }
}
