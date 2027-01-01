// A fama das cartas: o nível de cada uma sai do que aconteceu com ela nas partidas.
// Guarda só um resumo do conteúdo (hash) e a contagem, nunca o texto das cartas de ninguém.
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';

export const NIVEIS = ['comum', 'rara', 'epica', 'lendaria'];

// Do mais alto para o mais baixo. Para calibrar, basta mudar aqui.
// Resposta: vitórias mínimas e aproveitamento. O aproveitamento desconta a sorte:
// 0 é ganhar tanto quanto um sorteio entre as jogadas da mesa, 1 é ganhar sempre.
const RESPOSTA = [
  { nivel: 3, vitorias: 3, aproveitamento: 0.75 },
  { nivel: 2, vitorias: 3, aproveitamento: 0.5 },
  { nivel: 1, vitorias: 2, aproveitamento: 0.25 },
];
const MAX_REGISTROS = 50_000;
const ESPERA_GRAVAR = 2000;

// O "r" na frente separa das contagens antigas de perguntas, que não têm mais nível.
const chave = (texto, imagem) => 'r' + createHash('sha256').update(`${imagem ?? ''}|${texto}`).digest('base64url').slice(0, 22);
const numero = (n) => Number.isFinite(n) && n >= 0;

export class Fama {
  // Sem arquivo, a fama vale só enquanto o servidor estiver no ar.
  constructor(arquivo = null) {
    this.arquivo = arquivo;
    // resposta -> [jogadas, vitórias, vitórias que a sorte daria]
    this.registros = new Map();
    if (arquivo) this.carregar();
  }

  carregar() {
    let texto;
    try { texto = fs.readFileSync(this.arquivo, 'utf8'); } catch (e) {
      if (e.code !== 'ENOENT') console.error('Não consegui ler a fama das cartas:', e.message);
      return;
    }
    try {
      for (const [k, v] of Object.entries(JSON.parse(texto))) {
        if (Array.isArray(v) && k[0] === 'r' && v.length === 3 && v.every(numero)) this.registros.set(k, v);
      }
    } catch {
      console.error('O arquivo da fama está estragado. Guardei uma cópia e comecei de novo.');
      try { fs.renameSync(this.arquivo, `${this.arquivo}.estragado`); } catch (e) { console.error(e.message); }
    }
  }

  gravar() {
    clearTimeout(this.relogio);
    this.relogio = null;
    if (!this.arquivo || !this.mudou) return;
    try {
      fs.mkdirSync(path.dirname(this.arquivo), { recursive: true });
      fs.writeFileSync(`${this.arquivo}.novo`, JSON.stringify(Object.fromEntries(this.registros)));
      fs.renameSync(`${this.arquivo}.novo`, this.arquivo);
      this.mudou = false;
    } catch (e) { console.error('Não consegui gravar a fama das cartas:', e.message); }
  }

  anotar(k, valores) {
    // Volta para o fim da fila: quando enche, sai quem não aparece há mais tempo.
    this.registros.delete(k);
    this.registros.set(k, valores);
    if (this.registros.size > MAX_REGISTROS) this.registros.delete(this.registros.keys().next().value);
    this.mudou = true;
    if (this.arquivo) this.relogio ??= setTimeout(() => this.gravar(), ESPERA_GRAVAR).unref();
  }

  nivelResposta({ texto, imagem }) {
    const [jogadas, vitorias, sorte] = this.registros.get(chave(texto, imagem)) ?? [0, 0, 0];
    const aproveitamento = jogadas > sorte ? (vitorias - sorte) / (jogadas - sorte) : 0;
    return RESPOSTA.find((r) => vitorias >= r.vitorias && aproveitamento >= r.aproveitamento)?.nivel ?? 0;
  }

  // jogadas: [{ cartas, venceu }]. Só conta quando alguém escolheu (disputada).
  // Devolve as cartas que subiram de nível.
  registrar(jogadas, disputada) {
    const subiram = [];
    if (disputada && jogadas.length > 1) {
      const sorte = jogadas.filter((j) => j.venceu).length / jogadas.length;
      for (const { cartas, venceu } of jogadas) for (const { texto, imagem } of cartas) {
        const antes = this.nivelResposta({ texto, imagem });
        const k = chave(texto, imagem);
        const [j, v, s] = this.registros.get(k) ?? [0, 0, 0];
        this.anotar(k, [j + 1, v + (venceu ? 1 : 0), s + sorte]);
        const nivel = this.nivelResposta({ texto, imagem });
        if (nivel > antes) subiram.push({ texto, imagem, antes, nivel });
      }
    }
    return subiram.sort((a, b) => b.nivel - a.nivel);
  }
}
