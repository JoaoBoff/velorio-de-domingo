import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { createHash, randomInt } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { WebSocketServer } from 'ws';
import { Sala, ErroDeJogo, limpar, limparPerguntas, limparRespostas } from './jogo.js';
import { Guardados } from './guardados.js';
import { Fama } from './fama.js';
import { BARALHOS } from './baralhos.js';
import qrcode from 'qrcode-generator';

const AQUI = path.dirname(fileURLToPath(import.meta.url));
const TIPOS = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.svg': 'image/svg+xml', '.webp': 'image/webp', '.woff2': 'font/woff2' };
const LETRAS = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
const MAX_SALAS = 300;
const MAX_IMAGEM = 150 * 1024;
const MAX_LADO = 1024;
const LUGARES = 200; // quantas pessoas da plateia aparecem na arquibancada 3D
const MAX_TELOES = 4; // telas de palco abertas por sala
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
      gzip: ['.png', '.scn', '.webp', '.woff2'].includes(ext) ? null : zlib.gzipSync(corpo, { level: 6 }),
      tipo: TIPOS[ext] ?? 'application/octet-stream',
      etag: `"${createHash('sha256').update(corpo).digest('hex').slice(0, 20)}"`,
    });
  }
  return mapa;
}

// O endereço da plateia, com o QR code em linhas de 0 e 1, para o jogo desenhar.
function convite(origem, codigo) {
  const url = `${origem}/p/${codigo}`;
  const qr = qrcode(0, 'M');
  qr.addData(url);
  qr.make();
  const n = qr.getModuleCount();
  return { url, qr: Array.from({ length: n }, (_, y) => Array.from({ length: n }, (_, x) => (qr.isDark(y, x) ? 1 : 0)).join('')) };
}

export function criarServidor({ tolerancia = 30_000, pausaResultado = 12_000, vidaSalaVazia = 300_000, tempoJogada, tempoRoleta, tempoRevelar, pausaRobo, folga = 1_000, toleranciaPlateia = 60_000, tempoSubir = 120_000, paginas = path.join(AQUI, 'plateia'), pasta = path.join(AQUI, 'public'), arquivoFama = null, pastaGuardados = null } = {}) {
  const guardados = new Guardados(pastaGuardados);
  const fama = new Fama(arquivoFama);
  const arquivos = carregarArquivos(pasta);
  const daPlateia = carregarArquivos(paginas);
  const salas = new Map();

  const memoriaImagens = () => {
    let total = 0;
    for (const s of salas.values()) for (const b of s.imagens.values()) total += b.length;
    return total;
  };

  // O cliente manda o JPEG já reduzido; o nome da imagem é o hash do conteúdo.
  // `dono` confere quem manda, antes e depois de o corpo chegar, e devolve como guardar (ou null).
  function receberImagem(req, res, dono) {
    const responder = (status, msg) => { if (!res.headersSent) res.writeHead(status, { 'content-type': 'text/plain; charset=utf-8' }).end(msg); };
    if (!dono()) { req.resume(); return responder(403, 'Essa imagem não pode entrar.'); }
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
      try {
        const guardar = dono();
        if (!guardar) return responder(403, 'Essa imagem não pode entrar.');
        guardar(corpo);
        responder(204);
      } catch (e) {
        if (!(e instanceof ErroDeJogo)) console.error(e);
        responder(e instanceof ErroDeJogo ? 409 : 500, e instanceof ErroDeJogo ? e.message : 'Deu ruim no servidor.');
      }
    });
  }

  const imagemDaSala = (req) => () => {
    const sala = salas.get(req.headers['x-sala']);
    const jogador = sala?.jogadores.find((j) => j.token === req.headers['x-token']);
    return jogador && ((corpo) => {
      if (memoriaImagens() + corpo.length > MAX_MEMORIA_IMAGENS) throw new ErroDeJogo('O servidor está cheio de imagens.');
      sala.guardarImagem(jogador.id, createHash('sha256').update(corpo).digest('hex'), corpo);
    });
  };

  const servidor = http.createServer((req, res) => {
    const rota = req.url.split('?')[0];
    if (rota === '/imagens' && req.method === 'POST') return receberImagem(req, res, imagemDaSala(req));
    const [, baralho, foto] = rota.match(/^\/guardados\/([A-Z]{8})(?:\/([0-9a-f]{64})\.jpg)?$/) ?? [];
    if (baralho && !foto && req.method === 'POST') return receberImagem(req, res, () => (corpo) => guardados.guardarImagem(baralho, req.headers['x-chave'], corpo));
    const [, codigo, hash] = rota.match(/^\/imagens\/([A-Z]{4})\/([0-9a-f]{64})\.jpg$/) ?? [];
    const imagem = foto ? guardados.imagem(baralho, foto) : salas.get(codigo)?.imagens.get(hash);
    if (imagem && req.method === 'GET') {
      return res.writeHead(200, { 'content-type': 'image/jpeg', 'content-length': imagem.length, 'cache-control': 'private, max-age=86400, immutable', 'x-content-type-options': 'nosniff' }).end(imagem);
    }
    if (rota === '/saude') return res.writeHead(200, { 'content-type': 'text/plain' }).end('ok');
    // Endereço curto da tela de palco, para digitar na TV.
    const [, tv] = rota.match(/^\/tv\/([A-Za-z]{4})\/?$/) ?? [];
    if (tv) return res.writeHead(302, { location: `/?palco=${tv.toUpperCase()}` }).end();
    // A página da plateia é leve e não carrega o jogo: /p/ABCD, com os arquivos em /plateia/.
    const a = /^\/p\/[A-Za-z]{4}\/?$/.test(rota) ? daPlateia.get('/index.html')
      : rota.startsWith('/plateia/') ? daPlateia.get(rota.slice('/plateia'.length))
      : arquivos.get(rota === '/' ? '/index.html' : rota);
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
    // Com a tela de palco aberta, o som sai dela e os celulares da mesa ficam quietos.
    const telao = sala.teloes.size > 0;
    for (const [id, ws] of sala.conexoes) if (sala.achar(id)) enviar(ws, { ...sala.estadoPara(id), telao });
    for (const ws of sala.teloes) enviar(ws, sala.estadoPara());
    mostrarPalco(sala);
    clearTimeout(sala.relogio);
    clearTimeout(sala.contagem);
    if (sala.fase !== 'resultado') sala.fimDaPausa = 0;
    if (sala.fase === 'resultado') {
      sala.fimDaPausa ||= Date.now() + Math.max(pausaResultado, sala.plateia.espera());
      // Quando a votação da plateia acaba, o botão da próxima rodada abre.
      if (sala.plateia.espera()) sala.contagem = setTimeout(() => difundir(sala), sala.plateia.espera() + 30).unref();
      sala.relogio = setTimeout(() => { sala.proxima(); difundir(sala); }, Math.max(0, sala.fimDaPausa - Date.now())).unref();
    } else if (sala.emRodada() && sala.conexoes.size) {
      // A folga deixa chegar a jogada que o cliente manda quando o relógio dele zera.
      sala.relogio = setTimeout(() => { sala.esgotar(); difundir(sala); }, Math.max(0, sala.prazo + (sala.fase === 'revelando' ? 0 : folga) - Date.now())).unref();
    }
    chamarRobo(sala);
    clearTimeout(sala.faxina);
    if (!sala.conexoes.size) sala.faxina = setTimeout(() => { clearTimeout(sala.relogio); clearTimeout(sala.robo); clearTimeout(sala.contagem); salas.delete(sala.codigo); fecharPlateia(sala); for (const ws of sala.teloes) { ws.telao = null; enviar(ws, { t: 'expirou' }); } }, vidaSalaVazia).unref();
  }

  // --- Plateia ---

  const paraPlateia = (sala, msg) => {
    if (!sala.assistindo.size) return;
    const texto = JSON.stringify(msg);
    for (const ws of sala.assistindo.values()) if (ws.readyState === 1) ws.send(texto);
  };
  const paraMesa = (sala, msg) => { for (const ws of [...sala.conexoes.values(), ...sala.teloes]) enviar(ws, msg); };
  const mostrarPalco = (sala) => { if (sala.assistindo.size) paraPlateia(sala, sala.estadoPlateia()); };

  const arquibancada = (sala) => ({
    t: 'plateia', total: sala.plateia.total,
    gente: [...sala.plateia.pessoas.values()].filter((p) => p.lugar < LUGARES).map((p) => [p.lugar, p.nome, p.vulto, p.roupa]),
    maos: sala.plateia.maos().slice(0, 50).map((p) => [p.id, p.nome]),
  });
  const urna = (sala) => ({ t: 'urna', votos: sala.plateia.contarUrna(), favoritas: sala.plateia.favoritas.size });

  // Com muita gente entrando, votando e vaiando, a mesa recebe um resumo de cada vez.
  function resumir(sala, oque, espera, fazer) {
    sala.resumos[oque] ??= setTimeout(() => { sala.resumos[oque] = null; if (salas.has(sala.codigo)) fazer(); }, espera).unref();
  }
  const contarGente = (sala) => resumir(sala, 'gente', 300, () => { paraMesa(sala, arquibancada(sala)); paraPlateia(sala, { t: 'total', total: sala.plateia.total }); });
  const contarVotos = (sala) => resumir(sala, 'votos', 250, () => { paraMesa(sala, urna(sala)); paraPlateia(sala, urna(sala)); });

  // Em quem o tomate e a flor caem: quem venceu, quem julga, ou alguém da mesa.
  function alvo(sala) {
    if (sala.vencedores.length) return sala.vencedores[randomInt(sala.vencedores.length)];
    if (['revelando', 'julgando'].includes(sala.fase)) return sala.juiz;
    return sala.jogadores[randomInt(sala.jogadores.length)]?.id ?? null;
  }

  function reagir(sala, pessoa, tipo) {
    if (!sala.plateia.reagir(pessoa.id, tipo)) return;
    sala.reacoes.push([pessoa.lugar, tipo, alvo(sala)]);
    resumir(sala, 'reacoes', 200, () => {
      // A mesa 3D não aguenta 500 tomates: passa uma amostra.
      const lista = sala.reacoes.splice(0);
      while (lista.length > 24) lista.splice(randomInt(lista.length), 1);
      paraMesa(sala, { t: 'reacoes', lista });
    });
  }

  function assistir(ws, m) {
    const sala = salas.get(String(m.codigo ?? '').trim().toUpperCase());
    if (!sala) return enviar(ws, { t: 'acabou' });
    const conhecida = [...sala.plateia.pessoas.values()].some((p) => p.token === m.token && m.token);
    if (!sala.config.plateia) throw new ErroDeJogo('Essa sala está com a plateia fechada.');
    if (!conhecida && !limpar(m.nome, 16)) return enviar(ws, { t: 'nome' });
    const p = sala.plateia.entrar(m.nome, m.token);
    const outra = sala.assistindo.get(p.id);
    ws.assiste = sala;
    ws.pessoa = p;
    sala.assistindo.set(p.id, ws);
    if (outra && outra !== ws) { outra.assiste = outra.pessoa = null; outra.close(4000, 'aberto em outra aba'); }
    enviar(ws, { t: 'sentou', codigo: sala.codigo, token: p.token, nome: p.nome, lugar: p.lugar, vulto: p.vulto, roupa: p.roupa });
    enviar(ws, { ...sala.estadoPlateia(), meuVoto: sala.ordem.indexOf(sala.plateia.favoritas.get(p.id)), minhaRegra: sala.plateia.urna?.votos.get(p.id) ?? null, levantada: !!p.quer });
    enviar(ws, urna(sala));
    contarGente(sala);
  }

  function levantar(ws, saiu) {
    const { assiste: sala, pessoa } = ws;
    if (!sala) return;
    ws.assiste = ws.pessoa = null;
    if (sala.assistindo.get(pessoa.id) !== ws) return;
    sala.assistindo.delete(pessoa.id);
    pessoa.online = false;
    if (pessoa.quer) contarGente(sala);
    const ir = () => { if (!sala.assistindo.has(pessoa.id)) { sala.plateia.sair(pessoa.id); if (salas.has(sala.codigo)) contarGente(sala); } };
    // A tela do celular apaga toda hora: o lugar fica guardado por um tempo.
    if (saiu) ir(); else setTimeout(ir, toleranciaPlateia).unref();
  }

  function fecharPlateia(sala) {
    for (const ws of sala.assistindo.values()) { ws.assiste = ws.pessoa = null; enviar(ws, { t: 'acabou' }); ws.close(1000); }
    sala.assistindo.clear();
    for (const id of [...sala.plateia.pessoas.keys()]) sala.plateia.sair(id);
  }

  // --- Tela de palco: a mesa 3D para a TV ou para a live. Só olha. ---

  function abrirTelao(ws, m) {
    const sala = salas.get(String(m.codigo ?? '').trim().toUpperCase());
    if (!sala) return enviar(ws, { t: 'expirou' });
    if (sala.teloes.size >= MAX_TELOES && !sala.teloes.has(ws)) throw new ErroDeJogo('Essa sala já tem telas de palco demais.');
    ws.telao = sala;
    sala.teloes.add(ws);
    enviar(ws, { t: 'telao', codigo: sala.codigo, plateia: convite(ws.origem, sala.codigo) });
    enviar(ws, arquibancada(sala));
    difundir(sala);
    enviar(ws, urna(sala));
  }

  // A pessoa deixa a arquibancada e abre o jogo com o lugar da mesa já garantido.
  function subirAoPalco(sala, dono, quem) {
    const j = sala.chamar(dono, sala.plateia.pessoas.get(quem));
    const ws = sala.assistindo.get(quem);
    enviar(ws, { t: 'subiu', codigo: sala.codigo, token: j.token });
    levantar(ws, true);
    setTimeout(() => {
      if (!j.subindo || !salas.has(sala.codigo) || !sala.achar(j.id)) return;
      sala.sair(j.id);
      difundir(sala);
    }, tempoSubir).unref();
  }

  function tratarPlateia(ws, m) {
    const { assiste: sala, pessoa } = ws;
    switch (m.t) {
      case 'reagir': return reagir(sala, pessoa, m.tipo);
      case 'favorita': sala.votarFavorita(pessoa.id, m.indice); return contarVotos(sala);
      case 'regra': {
        const esperando = sala.plateia.espera() > 0;
        sala.plateia.votarRegra(pessoa.id, m.id);
        contarVotos(sala);
        if (esperando && !sala.plateia.espera()) difundir(sala); // foi o último voto que faltava
        return;
      }
      case 'quero': sala.pedirParaJogar(pessoa, !!m.sim); return contarGente(sala);
      case 'sair': return levantar(ws, true);
      default:
    }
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
    sala.assistindo = new Map(); // id da pessoa da plateia -> conexão
    sala.teloes = new Set();
    sala.reacoes = [];
    sala.resumos = {};
    if (tempoJogada !== undefined) sala.tempoJogada = tempoJogada;
    if (tempoRoleta !== undefined) sala.tempoRoleta = tempoRoleta;
    if (tempoRevelar !== undefined) sala.tempoRevelar = tempoRevelar;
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
    enviar(ws, { t: 'entrou', codigo: sala.codigo, token: jogador.token, plateia: convite(ws.origem, sala.codigo) });
    if (sala.plateia.total) enviar(ws, arquibancada(sala));
  }

  function tratar(ws, m) {
    if (m.t === 'guardar') {
      if (Date.now() - (ws.guardou ?? 0) < 2_000) throw new ErroDeJogo('Calma. Espera um pouco para guardar de novo.');
      ws.guardou = Date.now();
      return enviar(ws, { t: 'guardado', ...guardados.guardar({ perguntas: limparPerguntas(m.perguntas), respostas: limparRespostas(m.respostas) }, String(m.codigo ?? ''), m.chave) });
    }
    if (m.t === 'abrir') return enviar(ws, { t: 'baralho', ...guardados.abrir(String(m.codigo ?? '').toUpperCase().replace(/[^A-Z]/g, '')) });
    if (m.t === 'assistir' && !ws.sala) return assistir(ws, m);
    if (ws.assiste) return tratarPlateia(ws, m);
    if (ws.telao) return;
    if (m.t === 'telao' && !ws.sala) return abrirTelao(ws, m);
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
      case 'config':
        sala.configurar(id, m);
        if (!sala.config.plateia && sala.plateia.total) { fecharPlateia(sala); contarGente(sala); }
        break;
      case 'figura': sala.trocarFigura(id); break;
      case 'robo': if (m.tirar) sala.tirarRobo(id); else sala.porRobo(id); break;
      case 'chamar': subirAoPalco(sala, id, m.id); break;
      case 'iniciar': sala.iniciar(id); contarGente(sala); break;
      case 'jogar': sala.jogar(id, m.ids); break;
      case 'trocar': sala.trocarMao(id, m.ids); break;
      case 'passar': sala.passar(id, m.id); break;
      case 'votar': sala.votar(id, m.indice); break;
      case 'mostrar': sala.mostrarProxima(id); break;
      case 'sino': {
        const para = sala.tocarSino(id);
        if (!para.length) return;
        paraMesa(sala, { t: 'sino', de: id, para });
        break;
      }
      case 'escolher': sala.escolher(id, m.indice); break;
      case 'proxima': sala.proxima(id); break;
      case 'denovo': sala.denovo(id); break;
      case 'sair': return soltar(ws, true);
      default: return;
    }
    difundir(sala);
  }

  wss.on('connection', (ws, req) => {
    // O navegador diz de que site a página veio: é o endereço que vai no QR code.
    const { origin, host } = req.headers;
    ws.origem = /^https?:\/\/[\w.\-[\]:]{1,120}$/.test(origin ?? '') ? origin : `http://${host}`;
    ws.vivo = true;
    ws.fichas = 30;
    ws.on('pong', () => { ws.vivo = true; });
    ws.on('error', () => {});
    ws.on('close', () => { soltar(ws, false); levantar(ws, false);
      if (ws.telao?.teloes.delete(ws) && salas.has(ws.telao.codigo)) difundir(ws.telao);
    });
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
    for (const s of salas.values()) { clearTimeout(s.relogio); clearTimeout(s.robo); clearTimeout(s.faxina); clearTimeout(s.contagem); }
  });
  servidor.encerrar = () => { for (const ws of wss.clients) ws.terminate(); wss.close(); servidor.close(); fama.gravar(); };
  return servidor;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const porta = Number(process.env.PORT) || 3000;
  const dados = process.env.DADOS || path.join(AQUI, 'dados');
  const s = criarServidor({ arquivoFama: path.join(dados, 'fama.json'), pastaGuardados: path.join(dados, 'baralhos') });
  s.listen(porta, () => console.log(`Velório de Domingo na porta ${porta}`));
  for (const sinal of ['SIGTERM', 'SIGINT']) process.on(sinal, () => { s.encerrar(); setTimeout(() => process.exit(0), 500).unref(); });
}
