// A plateia de uma sala: gente que assiste pelo celular, vota e joga tomate. Como o jogo.js, não sabe nada de rede.
import { randomUUID, randomInt } from 'node:crypto';
import { ErroDeJogo, REGRAS, limpar } from './jogo.js';

export const MAX_PLATEIA = 500; // por sala
export const REACOES = ['vaia', 'aplauso', 'riso', 'tomate', 'flor']; // na ordem de jogo/mesa.gd
export const OPCOES = 3; // regras que a plateia recebe para escolher a próxima
export const TEMPO_URNA = 8_000; // quanto a próxima rodada espera por quem ainda não votou na regra
const ROUPAS = 6; // cores de jogo/mesa.gd
const VULTOS = 4; // moldes de jogo/mesa.gd
const ESPERA_REACAO = 600; // entre uma reação e outra da mesma pessoa

const falha = (msg) => { throw new ErroDeJogo(msg); };
const sortear = (lista) => lista[randomInt(lista.length)];

// Quem tem mais votos; no empate, um deles no sorteio. Sem voto nenhum, null.
export function maisVotado(votos) {
  const conta = new Map();
  for (const v of votos) conta.set(v, (conta.get(v) ?? 0) + 1);
  const maior = Math.max(0, ...conta.values());
  return maior ? sortear([...conta].filter(([, n]) => n === maior).map(([v]) => v)) : null;
}

export class Plateia {
  constructor() {
    this.pessoas = new Map(); // id -> pessoa
    this.proximoId = 1;
    this.vez = 0; // a ordem de quem levanta a mão
    this.urna = null; // a votação da próxima regra: { opcoes, votos, ate }
    this.favoritas = new Map(); // id -> autor da resposta que a pessoa mais gostou
  }

  get total() { return this.pessoas.size; }

  entrar(nome, token) {
    for (const p of this.pessoas.values()) if (token && p.token === token) { p.online = true; return p; }
    const final = limpar(nome, 16) || falha('Escreve teu nome primeiro.');
    if (this.pessoas.size >= MAX_PLATEIA) falha('A arquibancada está cheia.');
    // O menor lugar vago: quem chega primeiro senta mais perto do palco.
    const ocupados = new Set([...this.pessoas.values()].map((p) => p.lugar));
    let lugar = 0;
    while (ocupados.has(lugar)) lugar++;
    const p = { id: this.proximoId++, token: randomUUID(), nome: final, lugar, vulto: randomInt(VULTOS), roupa: randomInt(ROUPAS), online: true, reagiu: 0, quer: 0 };
    this.pessoas.set(p.id, p);
    return p;
  }

  sair(id) {
    this.pessoas.delete(id);
    this.favoritas.delete(id);
    this.urna?.votos.delete(id);
  }

  // Sem ninguém assistindo, ou com menos de duas regras, não há o que votar.
  abrirUrna(roleta, atual) {
    const livres = roleta.length > OPCOES ? roleta.filter((r) => r !== atual) : [...roleta];
    this.urna = null;
    if (![...this.pessoas.values()].some((p) => p.online) || livres.length < 2) return;
    const opcoes = [];
    while (opcoes.length < OPCOES && livres.length) opcoes.push(livres.splice(randomInt(livres.length), 1)[0]);
    this.urna = { opcoes, votos: new Map(), ate: Date.now() + TEMPO_URNA };
  }

  votarRegra(id, regra) {
    if (!this.urna?.opcoes.includes(regra)) falha('Essa votação já acabou.');
    this.urna.votos.set(id, regra);
  }

  // Quanto falta, em ms, para a próxima rodada poder começar. Com todos os votos dados, não espera.
  espera() {
    if (!this.urna) return 0;
    const falta = [...this.pessoas.values()].some((p) => p.online && !this.urna.votos.has(p.id));
    return falta ? Math.max(0, this.urna.ate - Date.now()) : 0;
  }

  fecharUrna() {
    const regra = this.urna && maisVotado(this.urna.votos.values());
    this.urna = null;
    return regra;
  }

  contarUrna() {
    return this.urna?.opcoes.map((r) => [...this.urna.votos.values()].filter((v) => v === r).length) ?? [];
  }

  // Quem levantou a mão para jogar a próxima partida, por ordem de chegada.
  maos() { return [...this.pessoas.values()].filter((p) => p.quer && p.online).sort((a, b) => a.quer - b.quer); }

  // Devolve false se a pessoa está reagindo depressa demais.
  reagir(id, tipo) {
    const p = this.pessoas.get(id);
    if (!p || !REACOES.includes(tipo) || Date.now() - p.reagiu < ESPERA_REACAO) return false;
    p.reagiu = Date.now();
    return true;
  }

  regrasDaUrna() { return this.urna?.opcoes.map((id) => REGRAS.find((r) => r.id === id)) ?? []; }
}
