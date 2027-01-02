// A plateia de uma sala: quem assiste à live na Twitch e joga pelo chat. Como o jogo.js, não sabe nada de rede.
// Cada pessoa é identificada pelo número da conta dela na Twitch.
import { randomInt } from 'node:crypto';
import { REGRAS, limpar } from './jogo.js';

export const REACOES = ['vaia', 'aplauso', 'riso', 'tomate', 'flor']; // na ordem de jogo/mesa.gd
export const OPCOES = 3; // regras que a plateia recebe para escolher a próxima
export const LUGARES = 200; // quantas pessoas aparecem na arquibancada 3D
export const MAX_PESSOAS = 20_000; // quem passou disso e está quieto há mais tempo dá a vez
const ROUPAS = 6; // cores de jogo/mesa.gd
const VULTOS = 8; // moldes de jogo/mesa.gd
const ESPERA_REACAO = 1_500; // entre uma reação e outra da mesma pessoa
const SUMIU = 20 * 60_000; // quem não escreve há tanto tempo dá o lugar a outro

const sortear = (lista) => lista[randomInt(lista.length)];

// Quem tem mais votos; no empate, um deles no sorteio. Sem voto nenhum, null.
export function maisVotado(votos) {
  const conta = new Map();
  for (const v of votos) conta.set(v, (conta.get(v) ?? 0) + 1);
  return maiorDe(conta);
}

const maiorDe = (conta) => {
  const maior = Math.max(0, ...conta.values());
  return maior ? sortear([...conta].filter(([, n]) => n === maior).map(([v]) => v)) : null;
};

const PALAVRAS = [
  ['vaia', /^(!vaia|!boo|b?u{3,}h*!*|b+u{2,}h*!*)$/],
  ['aplauso', /^(!aplauso|!palmas|!bravo|(👏\s*)+)$/u],
  ['riso', /^(!riso|!risada|!kkk|k{4,}|(rs){3,}|(ha){3,}h?|(lul|kekw|lulw|omegalul|(😂\s*)+|(🤣\s*)+))$/u],
  ['tomate', /^(!tomate|(🍅\s*)+)$/u],
  ['flor', /^(!flor|!rosa|(🌹\s*)+|(💐\s*)+)$/u],
];

// O que uma mensagem do chat quer dizer. Conversa normal devolve null.
// Letra vota na próxima regra e número vota na resposta: como a live atrasa uns segundos, os dois nunca se confundem.
export function entender(texto) {
  const t = String(texto ?? '').replace(/[\u{e0000}\u034f\u200b-\u200d\ufe0f]/gu, '').trim().toLowerCase();
  if (!t || t.length > 40) return null;
  const regra = t.match(/^!?([a-c])$/);
  if (regra) return { oque: 'regra', n: regra[1].charCodeAt(0) - 97 };
  const resposta = t.match(/^!?([1-9]|10)$/);
  if (resposta) return { oque: 'favorita', n: Number(resposta[1]) - 1 };
  const jogar = t.match(/^!jogar(?:\s+(\d{4}))?$/);
  if (jogar) return { oque: 'jogar', senha: jogar[1] ?? null };
  const reacao = PALAVRAS.find(([, r]) => r.test(t));
  return reacao ? { oque: 'reagir', tipo: reacao[0] } : null;
}

export class Plateia {
  constructor() {
    this.canal = null; // o canal da Twitch ligado à sala
    this.pessoas = new Map(); // número na Twitch -> pessoa
    this.sentadas = new Map(); // lugar -> pessoa
    this.assistindo = 0; // quantos a Twitch diz que estão na live
    this.vez = 0; // a ordem da fila para jogar
    this.urna = null; // a votação da próxima regra: { opcoes, votos, enquete }
    this.favoritas = new Map(); // número -> autor da resposta que a pessoa mais gostou
  }

  get total() { return Math.max(this.pessoas.size, this.assistindo); }

  ligar(canal) { this.desligar(); this.canal = canal; }

  desligar() {
    this.canal = this.urna = null;
    this.assistindo = 0;
    for (const m of [this.pessoas, this.sentadas, this.favoritas]) m.clear();
  }

  // Quem escreve no chat pela primeira vez ganha um boneco na arquibancada, sempre o mesmo.
  chegar(id, nome, agora = Date.now()) {
    const conhecida = this.pessoas.get(id);
    if (conhecida) {
      conhecida.visto = agora;
      if (conhecida.lugar === null) this.sentar(conhecida, agora);
      return conhecida;
    }
    if (this.pessoas.size >= MAX_PESSOAS) this.sair([...this.pessoas.values()].reduce((a, b) => (a.visto < b.visto ? a : b)).id);
    let n = 0;
    for (const c of String(id)) n = (n * 31 + c.charCodeAt(0)) >>> 0;
    const p = { id, nome: limpar(nome, 25) || 'Alguém', lugar: null, vulto: n % VULTOS, roupa: (n >>> 8) % ROUPAS, visto: agora, reagiu: 0, quer: 0 };
    this.pessoas.set(id, p);
    this.sentar(p, agora);
    return p;
  }

  // O menor lugar vago: quem chega primeiro senta mais perto do palco. Lotou, entra no lugar de quem sumiu.
  sentar(p, agora) {
    let lugar = 0;
    if (this.sentadas.size >= LUGARES) {
      const quieta = [...this.sentadas.values()].reduce((a, b) => (a.visto < b.visto ? a : b));
      if (agora - quieta.visto < SUMIU) return;
      lugar = quieta.lugar;
      quieta.lugar = null;
    } else while (this.sentadas.has(lugar)) lugar++;
    p.lugar = lugar;
    this.sentadas.set(lugar, p);
  }

  sair(id) {
    const p = this.pessoas.get(id);
    if (p?.lugar != null) this.sentadas.delete(p.lugar);
    this.pessoas.delete(id);
    this.favoritas.delete(id);
    this.urna?.votos.delete(id);
  }

  // A votação abre quando a rodada começa e vale para a rodada seguinte: a live tem a rodada inteira para votar.
  // Com menos de duas regras, não há o que votar.
  abrirUrna(roleta, atual) {
    const livres = roleta.length > OPCOES ? roleta.filter((r) => r !== atual) : [...roleta];
    this.urna = null;
    if (!this.canal || livres.length < 2) return;
    const opcoes = [];
    while (opcoes.length < OPCOES && livres.length) opcoes.push(livres.splice(randomInt(livres.length), 1)[0]);
    this.urna = { opcoes, votos: new Map(), enquete: [] };
  }

  votarRegra(id, n) {
    const regra = this.urna?.opcoes[n];
    if (regra) this.urna.votos.set(id, regra);
    return !!regra;
  }

  // Os votos do chat mais os da enquete da Twitch, se houver.
  contarUrna() {
    return this.urna?.opcoes.map((r, i) => [...this.urna.votos.values()].filter((v) => v === r).length + (this.urna.enquete[i] ?? 0)) ?? [];
  }

  fecharUrna() {
    const conta = this.contarUrna();
    const regra = this.urna && maiorDe(new Map(this.urna.opcoes.map((r, i) => [r, conta[i]])));
    this.urna = null;
    return regra;
  }

  // Quem pediu para jogar a próxima partida, por ordem de chegada.
  fila() { return [...this.pessoas.values()].filter((p) => p.quer).sort((a, b) => a.quer - b.quer); }

  // Devolve false se a pessoa está reagindo depressa demais.
  reagir(id, tipo, agora = Date.now()) {
    const p = this.pessoas.get(id);
    if (!p || !REACOES.includes(tipo) || agora - p.reagiu < ESPERA_REACAO) return false;
    p.reagiu = agora;
    return true;
  }

  regrasDaUrna() { return this.urna?.opcoes.map((id) => REGRAS.find((r) => r.id === id)) ?? []; }
}
