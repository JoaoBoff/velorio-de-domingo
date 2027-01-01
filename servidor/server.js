import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { createHash, randomInt } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { WebSocketServer } from 'ws';
import { Sala, ErroDeJogo } from './jogo.js';
import { Fama } from './fama.js';
import { BARALHOS } from './baralhos.js';

const AQUI = path.dirname(fileURLToPath(import.meta.url));
const TIPOS = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.svg': 'image/svg+xml' };
const LETRAS = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
const MAX_SALAS = 300;
const MAX_IMAGEM = 150 * 1024;
const MAX_LADO = 1024;
const MAX_MEMORIA_IMAGENS = 256 * 1024 * 1024;

// Lê largura e altura do cabeçalho do JPEG. Devolve null se não for um JPEG.
function medirJpeg(b) {
  if (b.length < 4 || b[0] !== 0xff || b[1] !== 0xd8) return null;
  for (let i = 2; i + 9 <= b.length && b[i] === 0xff;) {
    const m = b[i + 1];
    if (m >= 0xc0 && m <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(m)) return { altura: b.readUInt16BE(i + 5), largura: b.readUInt16BE(i + 7) };
    i += 2 + b.readUInt16BE(i + 2);
  }
  return null;
}

// Os arquivos ficam em memória, já comprimidos: o wasm cai de ~32 MB para menos de 10.
function carregarArquivos(pasta) {
  const mapa = new Map();
  if (!fs.existsSync(pasta)) return mapa;
  for (const local of fs.readdirSync(pasta, { recursive: true })) {
    const nome = local.split(path.sep).join('/');
    const ext = path.extname(nome);
    if (nome.endsWith('.import') || !fs.statSync(path.join(pasta, nome)).isFile()) continue;
    const corpo = fs.readFileSync(path.join(pasta, nome));
    mapa.set('/' + nome, {
      corpo,
      gzip: ['.png', '.scn'].includes(ext) ? null : zlib.gzipSync(corpo, { level: 6 }),
      tipo: TIPOS[ext] ?? 'application/octet-stream',
      etag: `"${createHash('sha256').update(corpo).digest('hex').slice(0, 20)}"`,
    });
  }
  return mapa;
}

export function criarServidor({ tolerancia = 30_000, pausaResultado = 12_000, vidaSalaVazia = 300_000, tempoJogada, tempoRoleta, pausaRobo, folga = 1_000, pasta = path.join(AQUI, 'public'), arquivoFama = null } = {}) {
  const fama = new Fama(arquivoFama);
  const arquivos = carregarArquivos(pasta);
  const salas = new Map();

  const memoriaImagens = () => {
    let total = 0;
    for (const s of salas.values()) for (const b of s.imagens.values()) total += b.length;
    return total;
  };

  // O cliente manda o JPEG já reduzido; o nome da imagem é o hash do conteúdo.
  function receberImagem(req, res) {
    const responder = (status, msg) => { if (!res.headersSent) res.writeHead(status, { 'content-type': 'text/plain; charset=utf-8' }).end(msg); };
    const token = req.headers['x-token'];
    const sala = salas.get(req.headers['x-sala']);
    const jogador = sala?.jogadores.find((j) => j.token === token);
    if (!jogador) { req.resume(); return responder(403, 'Entra na sala primeiro.'); }
    const partes = [];
    let tamanho = 0;
    req.on('error', () => {});
    req.on('data', (d) => {
      tamanho += d.length;
      if (tamanho <= MAX_IMAGEM) partes.push(d);
      else { responder(413, 'Imagem grande demais.'); req.destroy(); }
    });
    req.on('end', () => {
      const corpo = Buffer.concat(partes);
      const m = medirJpeg(corpo);
      if (!m || !m.largura || !m.altura || m.largura > MAX_LADO || m.altura > MAX_LADO) return responder(415, 'Isso não é uma imagem que eu aceito.');
      if (memoriaImagens() + corpo.length > MAX_MEMORIA_IMAGENS) return responder(507, 'O servidor está cheio de imagens.');
      try {
        if (!sala.achar(jogador.id)) return responder(403, 'Entra na sala primeiro.');
        sala.guardarImagem(jogador.id, createHash('sha256').update(corpo).digest('hex'), corpo);
        responder(204);
      } catch (e) {
        if (!(e instanceof ErroDeJogo)) console.error(e);
        responder(e instanceof ErroDeJogo ? 409 : 500, e instanceof ErroDeJogo ? e.message : 'Deu ruim no servidor.');
      }
    });
  }

  const servidor = http.createServer((req, res) => {
    const rota = req.url.split('?')[0];
    if (rota === '/imagens' && req.method === 'POST') return receberImagem(req, res);
    const [, codigo, hash] = rota.match(/^\/imagens\/([A-Z]{4})\/([0-9a-f]{64})\.jpg$/) ?? [];
    const imagem = salas.get(codigo)?.imagens.get(hash);
    if (imagem && req.method === 'GET') {
      return res.writeHead(200, { 'content-type': 'image/jpeg', 'content-length': imagem.length, 'cache-control': 'private, max-age=86400, immutable', 'x-content-type-options': 'nosniff' }).end(imagem);
    }
    if (rota === '/saude') return res.writeHead(200, { 'content-type': 'text/plain' }).end('ok');
    const a = arquivos.get(rota === '/' ? '/index.html' : rota);
    if (!a || !['GET', 'HEAD'].includes(req.method)) return res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' }).end('Não achei.');
    const cab = { 'content-type': a.tipo, etag: a.etag, 'cache-control': 'no-cache', vary: 'accept-encoding', 'x-content-type-options': 'nosniff' };
    if (req.headers['if-none-match'] === a.etag) return res.writeHead(304, cab).end();
    let corpo = a.corpo;
    if (a.gzip && /\bgzip\b/.test(req.headers['accept-encoding'] ?? '')) { corpo = a.gzip; cab['content-encoding'] = 'gzip'; }
    cab['content-length'] = corpo.length;
    res.writeHead(200, cab).end(req.method === 'HEAD' ? undefined : corpo);
  });

  const wss = new WebSocketServer({ server: servidor, path: '/ws', maxPayload: 256 * 1024 });
  const enviar = (ws, msg) => { if (ws.readyState === 1) ws.send(JSON.stringify(msg)); };

  function difundir(sala) {
    for (const [id, ws] of sala.conexoes) if (sala.achar(id)) enviar(ws, sala.estadoPara(id));
    clearTimeout(sala.relogio);
    if (sala.fase === 'resultado') {
      sala.relogio = setTimeout(() => { sala.proxima(); difundir(sala); }, pausaResultado).unref();
    } else if (sala.emRodada() && sala.conexoes.size) {
      // A folga deixa chegar a jogada que o cliente manda quando o relógio dele zera.
      sala.relogio = setTimeout(() => { sala.esgotar(); difundir(sala); }, Math.max(0, sala.prazo + folga - Date.now())).unref();
    }
    chamarRobo(sala);
    clearTimeout(sala.faxina);
    if (!sala.conexoes.size) sala.faxina = setTimeout(() => { clearTimeout(sala.relogio); clearTimeout(sala.robo); salas.delete(sala.codigo); }, vidaSalaVazia).unref();
  }

  // Um robô age por vez. Quem mexe na sala no meio da espera não faz o robô recomeçar a contar.
  function chamarRobo(sala) {
    const vez = `${sala.rodada} ${sala.fase}`;
    if (sala.robo && sala.vezDoRobo === vez) return;
    clearTimeout(sala.robo);
    sala.robo = null;
    if (!sala.conexoes.size || !sala.roboDaVez()) return;
    sala.vezDoRobo = vez;
    sala.robo = setTimeout(() => {
      sala.robo = null;
      const j = sala.conexoes.size && sala.roboDaVez();
      if (!j) return;
      sala.escolherPor(j);
      difundir(sala);
    }, pausaRobo ?? sala.pausaDoRobo()).unref();
  }

  function novaSala() {
    if (salas.size >= MAX_SALAS) throw new ErroDeJogo('O servidor está lotado. Tenta daqui a pouco.');
    let codigo;
    do codigo = Array.from({ length: 4 }, () => LETRAS[randomInt(LETRAS.length)]).join(''); while (salas.has(codigo));
    const sala = new Sala(codigo, BARALHOS, fama);
    sala.conexoes = new Map();
    if (tempoJogada !== undefined) sala.tempoJogada = tempoJogada;
    if (tempoRoleta !== undefined) sala.tempoRoleta = tempoRoleta;
    salas.set(codigo, sala);
    return sala;
  }

  function soltar(ws, saiu) {
    const { sala, id } = ws;
    if (!sala) return;
    ws.sala = null;
    if (sala.conexoes.get(id) !== ws) return; // já reconectou por outra aba
    sala.conexoes.delete(id);
    if (saiu) sala.sair(id);
    else {
      sala.desconectar(id);
      setTimeout(() => { if (salas.has(sala.codigo) && !sala.conexoes.has(id)) { sala.desistirDeEsperar(id); difundir(sala); } }, tolerancia).unref();
    }
    difundir(sala);
  }

  function prender(ws, sala, jogador) {
    const antiga = sala.conexoes.get(jogador.id);
    ws.sala = sala;
    ws.id = jogador.id;
    sala.conexoes.set(jogador.id, ws);
    if (antiga && antiga !== ws) { antiga.sala = null; antiga.close(4000, 'aberto em outra aba'); }
    enviar(ws, { t: 'entrou', codigo: sala.codigo, token: jogador.token });
  }

  function tratar(ws, m) {
    if (m.t === 'criar' || m.t === 'entrar' || m.t === 'voltar') {
      if (ws.sala) soltar(ws, true);
      const codigo = String(m.codigo ?? '').trim().toUpperCase();
      let sala, jogador;
      if (m.t === 'criar') {
        sala = novaSala();
        try { jogador = sala.entrar(m.nome, m.figura); } catch (e) { salas.delete(sala.codigo); throw e; }
      } else {
        sala = salas.get(codigo);
        jogador = m.t === 'voltar' ? sala?.voltar(m.token) : sala?.entrar(m.nome, m.figura);
        if (!jogador) {
          if (m.t === 'voltar') return enviar(ws, { t: 'expirou' });
          throw new ErroDeJogo('Não achei essa sala. Confere o código.');
        }
      }
      prender(ws, sala, jogador);
      return difundir(sala);
    }
    const { sala, id } = ws;
    if (!sala) return;
    switch (m.t) {
      case 'cartas': {
        sala.definirCartas(id, m.perguntas, m.respostas);
        const ids = sala.imagensQueFaltam(sala.achar(id));
        if (ids.length) enviar(ws, { t: 'faltam', ids });
        break;
      }
      case 'config': sala.configurar(id, m); break;
      case 'figura': sala.trocarFigura(id); break;
      case 'robo': if (m.tirar) sala.tirarRobo(id); else sala.porRobo(id); break;
      case 'iniciar': sala.iniciar(id); break;
      case 'jogar': sala.jogar(id, m.ids); break;
      case 'passar': sala.passar(id, m.id); break;
      case 'votar': sala.votar(id, m.indice); break;
      case 'escolher': sala.escolher(id, m.indice); break;
      case 'proxima': sala.proxima(id); break;
      case 'denovo': sala.denovo(id); break;
      case 'sair': return soltar(ws, true);
      default: return;
    }
    difundir(sala);
  }

  wss.on('connection', (ws) => {
    ws.vivo = true;
    ws.fichas = 30;
    ws.on('pong', () => { ws.vivo = true; });
    ws.on('error', () => {});
    ws.on('close', () => soltar(ws, false));
    ws.on('message', (dados) => {
      if (--ws.fichas < 0) return ws.close(1008, 'devagar');
      let m;
      try { m = JSON.parse(dados); } catch { return; }
      if (!m || typeof m !== 'object') return;
      try { tratar(ws, m); } catch (e) {
        if (!(e instanceof ErroDeJogo)) console.error(e);
        enviar(ws, { t: 'erro', msg: e instanceof ErroDeJogo ? e.message : 'Deu ruim no servidor.' });
      }
    });
  });

  const fichas = setInterval(() => { for (const ws of wss.clients) ws.fichas = Math.min(30, ws.fichas + 10); }, 1000);
  const batida = setInterval(() => {
    for (const ws of wss.clients) {
      if (!ws.vivo) { ws.terminate(); continue; }
      ws.vivo = false;
      ws.ping();
    }
  }, 25_000);
  servidor.on('close', () => {
    clearInterval(fichas); clearInterval(batida);
    fama.gravar();
    for (const s of salas.values()) { clearTimeout(s.relogio); clearTimeout(s.robo); clearTimeout(s.faxina); }
  });
  servidor.encerrar = () => { for (const ws of wss.clients) ws.terminate(); wss.close(); servidor.close(); fama.gravar(); };
  return servidor;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const porta = Number(process.env.PORT) || 3000;
  const s = criarServidor({ arquivoFama: path.join(process.env.DADOS || path.join(AQUI, 'dados'), 'fama.json') });
  s.listen(porta, () => console.log(`Velório de Domingo na porta ${porta}`));
  for (const sinal of ['SIGTERM', 'SIGINT']) process.on(sinal, () => { s.encerrar(); setTimeout(() => process.exit(0), 500).unref(); });
}
