// Baralhos que as pessoas guardam com um código, para não perder as cartas e passar aos amigos.
// Cada um é um arquivo com as cartas; as imagens ficam à parte, com o hash no nome, e só saem por um código que as usa.
import fs from 'node:fs';
import path from 'node:path';
import { createHash, randomBytes, randomInt } from 'node:crypto';
import { ErroDeJogo } from './jogo.js';

const LETRAS = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
export const TAMANHO = 8; // letras do código: difícil de adivinhar
export const MAX_GUARDADOS = 20_000;
export const MAX_BYTES = 2 * 1024 ** 3; // de imagens, somando todos os baralhos

const falha = (msg) => { throw new ErroDeJogo(msg); };
const resumo = (v) => createHash('sha256').update(v).digest('hex');

export class Guardados {
  // Sem pasta, não há onde guardar.
  constructor(pasta = null) {
    this.pasta = pasta;
    if (!pasta) return;
    this.imagens = path.join(pasta, 'imagens');
    this.total = 0;
    this.bytes = 0;
    try {
      for (const nome of fs.readdirSync(pasta)) if (/^[A-Z]{8}\.json$/.test(nome)) this.total++;
      for (const nome of fs.readdirSync(this.imagens)) this.bytes += fs.statSync(path.join(this.imagens, nome)).size;
    } catch (e) { if (e.code !== 'ENOENT') console.error('Não consegui ler os baralhos guardados:', e.message); }
  }

  ler(codigo) {
    if (!this.pasta || !/^[A-Z]{8}$/.test(codigo)) return null;
    try { return JSON.parse(fs.readFileSync(path.join(this.pasta, `${codigo}.json`), 'utf8')); } catch (e) {
      if (e.code !== 'ENOENT') console.error(`O baralho ${codigo} não abriu:`, e.message);
      return null;
    }
  }

  gravar(arquivo, dados) {
    fs.mkdirSync(path.dirname(arquivo), { recursive: true });
    fs.writeFileSync(`${arquivo}.novo`, dados);
    fs.renameSync(`${arquivo}.novo`, arquivo);
  }

  // Com o código e a chave de antes, atualiza o mesmo baralho. Só quem guardou tem a chave.
  guardar({ perguntas, respostas }, codigo = '', chave = '') {
    if (!this.pasta) falha('Este servidor não guarda baralhos.');
    if (!perguntas.length && !respostas.length) falha('Escreve alguma carta antes de guardar.');
    const meu = this.ler(codigo);
    if (!meu || typeof chave !== 'string' || meu.chave !== resumo(chave)) {
      if (this.total >= MAX_GUARDADOS) falha('O servidor já guarda baralhos demais.');
      do codigo = Array.from({ length: TAMANHO }, () => LETRAS[randomInt(LETRAS.length)]).join(''); while (this.ler(codigo));
      chave = randomBytes(18).toString('base64url');
      this.total++;
    }
    this.gravar(path.join(this.pasta, `${codigo}.json`), JSON.stringify({ chave: resumo(chave), perguntas, respostas }));
    return { codigo, chave, faltam: this.faltam(respostas) };
  }

  abrir(codigo) {
    const { perguntas, respostas } = this.ler(codigo) ?? falha('Não achei esse baralho. Confere o código.');
    return { codigo, perguntas, respostas };
  }

  arquivo(hash) { return path.join(this.imagens, `${hash}.jpg`); }
  faltam(respostas) { return [...new Set(respostas.map((c) => c.imagem).filter((h) => h && !fs.existsSync(this.arquivo(h))))]; }

  guardarImagem(codigo, chave, bytes) {
    const b = this.ler(codigo);
    const hash = resumo(bytes);
    if (!b || b.chave !== resumo(String(chave))) falha('Esse baralho não é teu.');
    if (!this.faltam(b.respostas).includes(hash)) falha('Essa imagem não é de nenhuma carta desse baralho.');
    if (this.bytes + bytes.length > MAX_BYTES) falha('O servidor está cheio de imagens.');
    this.gravar(this.arquivo(hash), bytes);
    this.bytes += bytes.length;
  }

  imagem(codigo, hash) {
    if (!this.ler(codigo)?.respostas.some((c) => c.imagem === hash)) return null;
    try { return fs.readFileSync(this.arquivo(hash)); } catch { return null; }
  }
}
